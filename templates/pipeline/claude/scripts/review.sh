#!/usr/bin/env bash
# Review du diff courant par un modèle d'un autre éditeur, via OpenRouter.
# Usage : review.sh          envoie le diff, stack.md, plan.md et les sections du reviewer de knowledge.md, affiche la review
#         review.sh --diff   affiche seulement le diff (fichiers non suivis inclus)
#         review.sh --task T2  limite les critères attendus à la tâche T2 du plan
# Variables : OPENROUTER_API_KEY (obligatoire), REVIEW_MODEL, REVIEW_MAX_BYTES.
set -euo pipefail

MODEL="${REVIEW_MODEL:-openai/gpt-5.3-codex}"   # alternative : mistralai/devstral-2512
MAX_BYTES="${REVIEW_MAX_BYTES:-200000}"
STACK=".claude/stack.md"
PLAN=".claude/work/plan.md"

die() { printf 'review.sh : %s\n' "$*" >&2; exit 1; }

DIFF_ONLY=0
TASK=""
while (( $# )); do
  case "$1" in
    --diff) DIFF_ONLY=1 ;;
    --task) [[ -n "${2:-}" ]] || die "--task attend un identifiant de tâche (T1, T2…)"; TASK="$2"; shift ;;
    *) die "argument inconnu : $1" ;;
  esac
  shift
done

command -v git >/dev/null 2>&1 || die "git n'est pas installé"
cd "$(git rev-parse --show-toplevel)"

# Fichiers jamais envoyés : secrets, verrous de dépendances, configuration du pipeline.
EXCLUDES=(
  ':(exclude,glob)**/.env' ':(exclude,glob)**/.env.*' ':(exclude,glob)**/*.pem' ':(exclude,glob)**/*.key'
  ':(exclude,glob)**/auth.json' ':(exclude,glob)**/*.lock' ':(exclude).claude'
)

build_diff() {
  git diff HEAD -- . "${EXCLUDES[@]}"
  # git diff HEAD ignore les fichiers non suivis : les nouveaux tests et classes y sont.
  local f
  while IFS= read -r -d '' f; do
    git diff --no-index -- /dev/null "$f" || true
  done < <(git ls-files --others --exclude-standard -z -- . "${EXCLUDES[@]}")
}

DIFF="$(build_diff)"

if (( DIFF_ONLY )); then
  printf '%s\n' "$DIFF"
  exit 0
fi

if [[ -z "$DIFF" ]]; then
  echo "APPROVED (aucun changement)"
  exit 0
fi

command -v jq >/dev/null 2>&1 || die "jq n'est pas installé"
command -v curl >/dev/null 2>&1 || die "curl n'est pas installé"
[[ -n "${OPENROUTER_API_KEY:-}" ]] || die "OPENROUTER_API_KEY n'est pas définie"
[[ -f "$STACK" ]] || die "$STACK introuvable, lancer /stack-init"
(( ${#DIFF} <= MAX_BYTES )) || die "diff trop gros (${#DIFF} caractères, limite $MAX_BYTES) : découper la story ou augmenter REVIEW_MAX_BYTES"

PLAN_TEXT="(aucun plan)"
[[ -f "$PLAN" ]] && PLAN_TEXT="$(cat "$PLAN")"

read -r -d '' SYSTEM <<'EOF' || true
Tu es un reviewer PHP senior et exigeant. Tu relis un diff au regard de la stack du projet (version de PHP, framework, conventions) et du plan de la user story.

Bloquant (déclenche un refus) :
- les bugs et les cas limites (null, types, comparaisons laxistes ==) ;
- les failles de sécurité : injection SQL, XSS, mass assignment, CSRF, contrôle d'accès, désérialisation, secrets en dur ;
- les requêtes N+1 ;
- les critères d'acceptation de la tâche courante non couverts par le code ou par un test (sans tâche courante indiquée : ceux de tout le plan) ;
- les tests qui ne vérifient rien : assertions absentes ou triviales, mutants survivants du rapport de mutation sur le code de la tâche ;
- tout changement non justifié par le plan (hors périmètre) ;
- toute violation d'une règle ou d'une décision métier des connaissances du projet.

Non bloquant (signalé, ne change pas le verdict) :
- le code mort ;
- la lisibilité et le nommage ;
- les suggestions de refactoring.

À ignorer : le style et le formatage, le linter s'en charge.

Réponds en français.
- Si rien n'est bloquant : APPROVED seul sur la première ligne, puis éventuellement une section « Remarques : » avec les points non bloquants.
- Sinon : une liste numérotée des points bloquants, avec pour chaque point le fichier, la ligne et la correction proposée, puis éventuellement la section « Remarques : ».
Ne signale que ce qui mérite une correction.
EOF

TASK_TEXT="Aucune tâche courante indiquée : relis au regard de tout le plan."
[[ -n "$TASK" ]] && TASK_TEXT="Tâche courante : $TASK. Les tâches précédentes sont faites, approuvées et commitées (absentes du diff). Les critères des tâches suivantes ne sont pas encore attendus : ne les signale pas comme manquants."

# Seulement les sections du reviewer, jamais le fichier entier ; repli si knowledge.sh est absent (ancien projet).
KNOWLEDGE_SH="${CLAUDE_PROJECT_DIR:-$(pwd)}/.claude/scripts/knowledge.sh"
KNOWLEDGE_TEXT="(aucune)"
[[ -f "$KNOWLEDGE_SH" ]] && KNOWLEDGE_TEXT="$(bash "$KNOWLEDGE_SH" "Règles issues des reviews" "Patterns à réutiliser" "Décisions métier" "Pièges:test" 2>/dev/null || echo "(aucune)")"

MUTATION=".claude/work/mutation.txt"
MUTATION_TEXT="(pas de test de mutation)"
[[ -f "$MUTATION" ]] && MUTATION_TEXT="$(cat "$MUTATION")"

USER_MSG="$(printf '# Tâche\n\n%s\n\n# Stack\n\n%s\n\n# Connaissances du projet\n\n%s\n\n# Plan\n\n%s\n\n# Rapport de mutation (Infection, fichiers modifiés)\n\n%s\n\n# Diff\n\n%s\n' "$TASK_TEXT" "$(cat "$STACK")" "$KNOWLEDGE_TEXT" "$PLAN_TEXT" "$MUTATION_TEXT" "$DIFF")"

PAYLOAD="$(jq -n --arg model "$MODEL" --arg system "$SYSTEM" --arg user "$USER_MSG" \
  '{model: $model, temperature: 0.2, messages: [{role: "system", content: $system}, {role: "user", content: $user}]}')"

RESPONSE="$(printf '%s' "$PAYLOAD" | curl -sS --max-time 300 https://openrouter.ai/api/v1/chat/completions \
  -H "Authorization: Bearer $OPENROUTER_API_KEY" -H "Content-Type: application/json" --data-binary @-)" \
  || die "appel OpenRouter impossible (réseau ?)"

CONTENT="$(printf '%s' "$RESPONSE" | jq -r '.choices[0].message.content // empty' 2>/dev/null || true)"
if [[ -z "$CONTENT" ]]; then
  ERR="$(printf '%s' "$RESPONSE" | jq -r '.error.message // empty' 2>/dev/null || true)"
  die "réponse OpenRouter inexploitable (modèle $MODEL) : ${ERR:-$RESPONSE}"
fi
printf '%s\n' "$CONTENT"
