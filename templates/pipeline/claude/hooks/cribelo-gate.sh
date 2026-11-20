#!/usr/bin/env bash
# Hook PreToolUse (Bash) : bloque un `git merge` vers main, un `gh pr create` ou un `glab mr create`
# quand le temps de relecture calculé par Cribelo dépasse la limite. Sortie 2 = commande bloquée.
# Limite : FAIL_OVER dans .claude/cribelo-gate.conf (défaut 30m).
# Cribelo absent ou en erreur : avertissement, pas de blocage.
set -uo pipefail

INPUT="$(cat)"
ROOT="${CLAUDE_PROJECT_DIR:-$(pwd)}"

# Commande Bash dans le JSON du hook (assez fidèle pour repérer les motifs).
CMD="$(printf '%s' "$INPUT" | sed -n 's/.*"command"[[:space:]]*:[[:space:]]*"\(\([^"\\]\|\\.\)*\)".*/\1/p' | head -n 1)"
[[ -n "$CMD" ]] || exit 0

IS_PR=0; MERGE_REF=""
if printf '%s' "$CMD" | grep -Eq '(gh[[:space:]]+pr|glab[[:space:]]+mr)[[:space:]]+create'; then
  IS_PR=1
elif printf '%s' "$CMD" | grep -Eq 'git[[:space:]]+merge([[:space:]]|$)'; then
  # Premier argument qui n'est pas une option après `git merge`.
  MERGE_REF="$(printf '%s' "$CMD" | sed -E 's/.*git[[:space:]]+merge//' | tr ' ' '\n' \
    | grep -Ev '^(-|$)' | head -n 1 | sed -E 's/[;&|)].*$//')"
  [[ -n "$MERGE_REF" ]] || exit 0
else
  exit 0
fi

cd "$ROOT" || exit 0
command -v cribelo >/dev/null 2>&1 || { echo "cribelo-gate : cribelo introuvable, contrôle sauté." >&2; exit 0; }

LIMIT=30m
CONF="$ROOT/.claude/cribelo-gate.conf"
if [[ -f "$CONF" ]]; then
  v="$(sed -n 's/^FAIL_OVER=//p' "$CONF" | head -n 1 | tr -d '\r[:space:]')"
  [[ -n "$v" ]] && LIMIT="$v"
fi

MAIN="$(git symbolic-ref --quiet --short refs/remotes/origin/HEAD 2>/dev/null | sed 's#^origin/##')"
if [[ -z "$MAIN" ]]; then
  for b in main master; do git rev-parse --verify --quiet "$b" >/dev/null && { MAIN="$b"; break; }; done
fi
[[ -n "$MAIN" ]] || exit 0
CURRENT="$(git branch --show-current 2>/dev/null)"

DIR="."; WT=""
if [[ -n "$MERGE_REF" ]]; then
  if [[ "$CURRENT" == "$MAIN" ]]; then
    # Sur main : mesurer la branche fusionnée dans un worktree temporaire.
    git rev-parse --verify --quiet "$MERGE_REF^{commit}" >/dev/null || exit 0
    WT="$(mktemp -d)/wt"
    git worktree add --detach --quiet "$WT" "$MERGE_REF" >/dev/null 2>&1 || exit 0
    DIR="$WT"
  elif [[ "$CURRENT" != "$MERGE_REF" ]]; then
    exit 0   # fusion vers une autre branche que main
  fi
fi

OUT="$(cribelo -C "$DIR" --base "$MAIN" --no-color --fail-over "$LIMIT" 2>&1)"; RC=$?
[[ -n "$WT" ]] && git worktree remove --force "$WT" >/dev/null 2>&1

if (( RC != 0 )) && printf '%s' "$OUT" | grep -qi 'over the'; then
  {
    printf '%s\n' "$OUT" | grep -i 'reading time' | head -n 3
    echo "Limite Cribelo : $LIMIT (.claude/cribelo-gate.conf)."
    echo "Découpe ton travail en morceaux plus petits avant de fusionner."
  } >&2
  exit 2
elif (( RC != 0 )); then
  echo "cribelo-gate : cribelo a échoué (code $RC), contrôle sauté." >&2
fi
exit 0
