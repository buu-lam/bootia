#!/usr/bin/env bash
# Point d'entrée unique de bootia : appelle les installeurs existants, sans logique d'installation propre.
# Usage : install.sh <commande> [projet] [--harness=<liste>] [--dry-run] [-- options du script]
#   -h, --help          affiche cette aide
#   <commande>          ai | quality | pipeline | all (sans commande : cette aide)
#     ai        templates/user/install-ai.sh         règles et skills (AGENTS.md, skills/)
#     quality   templates/quality/install-quality.sh outils qualité PHP (PHPStan, tests, Psalm…)
#     pipeline  templates/pipeline/install-pipeline.sh pipeline TDD (/story, /stack-init…)
#     all       ai, puis quality, puis pipeline ; arrêt au premier échec
#   [projet]            dossier du projet, défaut : dossier courant ; transmis en chemin absolu
#   --harness=<liste>   transmis à ai et pipeline seulement, jamais à quality (claude,cursor,codex,vibe,opencode)
#                       avec all sans --harness : dans un terminal, la question est posée une seule fois
#                       et la réponse est transmise aux deux scripts ; sans terminal : claude
#   --dry-run           affiche les commandes qui seraient lancées, une par ligne, sans rien lancer
#   -- <options>        tout ce qui suit est transmis tel quel au script appelé (refusé avec all)
# Exemples :
#   install.sh all ~/projets/mon-app
#   install.sh ai --harness=claude,cursor ~/projets/mon-app
#   install.sh quality ~/projets/mon-app -- --check
#   install.sh pipeline --dry-run -- --no-cribelo
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TEMPLATES="$ROOT/templates"

die() { echo "install.sh : $*" >&2; exit 1; }

show_help() { awk 'NR == 1 { next } /^#/ { sub(/^# ?/, ""); print; next } { exit }' "${BASH_SOURCE[0]}"; }

CMD=""; PROJECT=""; HARNESS=""; HAS_HARNESS=0; DRY=0; HAS_DD=0; EXTRA=()
while [[ $# -gt 0 ]]; do
  case "$1" in
    -h|--help) show_help; exit 0 ;;
    --harness=*)
      HARNESS="${1#--harness=}"; HAS_HARNESS=1
      [[ -n "$HARNESS" ]] || die "--harness attend une liste (claude,cursor,codex,vibe,opencode)" ;;
    --dry-run) DRY=1 ;;
    --) HAS_DD=1; shift; EXTRA=("$@"); break ;;
    -*) die "option inconnue : $1 (aide : install.sh -h)" ;;
    *)
      if [[ -z "$CMD" ]]; then CMD="$1"
      elif [[ -z "$PROJECT" ]]; then PROJECT="$1"
      else die "trop d'arguments : $1 (aide : install.sh -h)"; fi ;;
  esac
  shift
done

[[ -n "$CMD" ]] || { show_help; exit 0; }
case "$CMD" in
  ai|quality|pipeline|all) ;;
  *) die "commande inconnue : $CMD (ai, quality, pipeline, all ; aide : install.sh -h)" ;;
esac

[[ -n "$PROJECT" ]] || PROJECT="$PWD"
[[ -d "$PROJECT" ]] || die "projet introuvable : $PROJECT"
PROJECT="$(cd "$PROJECT" && pwd)"

if [[ "$CMD" == quality && $HAS_HARNESS -eq 1 ]]; then
  die "--harness ne s'applique pas à quality (il ne connaît que ai et pipeline)"
fi
if [[ "$CMD" == all && $HAS_DD -eq 1 ]]; then
  die "all ne prend pas d'options après « -- » : elles diffèrent d'un script à l'autre, lance le script concerné directement"
fi

# Question unique pour all (copie de install-pipeline.sh) : cases à cocher, Claude Code coché par défaut.
choose_harness() {
  local W_CLAUDE=1 W_CURSOR=0 W_CODEX=0 W_VIBE=0 W_OPENCODE=0 r out=()
  box() { [[ $1 == 1 ]] && echo x || echo ' '; }
  while :; do
    echo "Harness à installer (tape un numéro pour cocher/décocher, Entrée pour valider) :"
    echo "  1) [$(box $W_CLAUDE)] Claude Code   (.claude/)"
    echo "  2) [$(box $W_CURSOR)] Cursor        (.cursor/)"
    echo "  3) [$(box $W_CODEX)] Codex         (.codex/, .agents/skills/)"
    echo "  4) [$(box $W_VIBE)] Mistral Vibe  (.vibe/)"
    echo "  5) [$(box $W_OPENCODE)] OpenCode      (.opencode/)"
    read -r -p "> " r || r=""
    case "$r" in
      1) W_CLAUDE=$((1 - W_CLAUDE)) ;;
      2) W_CURSOR=$((1 - W_CURSOR)) ;;
      3) W_CODEX=$((1 - W_CODEX)) ;;
      4) W_VIBE=$((1 - W_VIBE)) ;;
      5) W_OPENCODE=$((1 - W_OPENCODE)) ;;
      "") if (( W_CLAUDE + W_CURSOR + W_CODEX + W_VIBE + W_OPENCODE == 0 )); then echo "Coche au moins une case."; else break; fi ;;
      *) echo "Réponds 1 à 5, ou Entrée." ;;
    esac
  done
  (( W_CLAUDE ))   && out+=(claude)
  (( W_CURSOR ))   && out+=(cursor)
  (( W_CODEX ))    && out+=(codex)
  (( W_VIBE ))     && out+=(vibe)
  (( W_OPENCODE )) && out+=(opencode)
  local IFS=,
  HARNESS="${out[*]}"
}

# build_args <oui|non> : --harness (si oui et connu), options après « -- », puis le projet.
build_args() {
  ARGS=()
  [[ "$1" == oui && -n "$HARNESS" ]] && ARGS+=("--harness=$HARNESS")
  if (( ${#EXTRA[@]} )); then ARGS+=("${EXTRA[@]}"); fi
  ARGS+=("$PROJECT")
}

# run_step <script> <args...> : lance (ou, avec --dry-run, affiche) bash <script> <args...>.
run_step() {
  local script="$1"; shift
  local cmd=(bash "$script" "$@") line
  if (( DRY )); then
    # Affichage copiable : un argument n'est quoté que s'il contient des caractères spéciaux.
    line=""
    local a
    for a in "${cmd[@]}"; do
      if [[ "$a" =~ ^[A-Za-z0-9_./=,:+@%-]+$ ]]; then line+="$a "; else printf -v a '%q' "$a"; line+="$a "; fi
    done
    echo "${line% }"
    return 0
  fi
  "${cmd[@]}" || return $?
}

run_command() {
  case "$1" in
    ai)       build_args oui; run_step "$TEMPLATES/user/install-ai.sh" "${ARGS[@]}" ;;
    quality)  build_args non; run_step "$TEMPLATES/quality/install-quality.sh" "${ARGS[@]}" ;;
    pipeline) build_args oui; run_step "$TEMPLATES/pipeline/install-pipeline.sh" "${ARGS[@]}" ;;
  esac
}

if [[ "$CMD" == all ]]; then
  if (( ! HAS_HARNESS )); then
    if [[ -t 0 ]]; then choose_harness; else HARNESS=claude; fi
  fi
  for step in ai quality pipeline; do
    rc=0; run_command "$step" || rc=$?
    if (( rc )); then
      echo "install.sh : échec à l'étape « $step » (code $rc) ; les étapes suivantes ne sont pas lancées." >&2
      exit "$rc"
    fi
  done
else
  run_command "$CMD"
fi
