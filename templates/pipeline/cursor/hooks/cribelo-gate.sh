#!/usr/bin/env bash
# Hook beforeShellExecution : bloque un git merge vers main, un gh pr create ou un glab mr create
# quand le temps de relecture calculé par Cribelo dépasse la limite.
# Limite : FAIL_OVER dans .cursor/cribelo-gate.conf (défaut 30m).
# Cribelo absent ou en erreur : avertissement, pas de blocage.
set -uo pipefail

INPUT="$(cat)"
ROOT="${CURSOR_PROJECT_DIR:-$(pwd)}"
allow() { printf '%s\n' '{"permission":"allow"}'; exit 0; }
deny() {
  printf '{"permission":"deny","user_message":"%s","agent_message":"%s"}\n' "$1" "$1"
  exit 0
}

CMD="$(printf '%s' "$INPUT" | sed -n 's/.*"command"[[:space:]]*:[[:space:]]*"\(\([^"\\]\|\\.\)*\)".*/\1/p' | head -n 1)"
[[ -n "$CMD" ]] || allow

IS_PR=0; MERGE_REF=""
if printf '%s' "$CMD" | grep -Eq '(gh[[:space:]]+pr|glab[[:space:]]+mr)[[:space:]]+create'; then
  IS_PR=1
elif printf '%s' "$CMD" | grep -Eq 'git[[:space:]]+merge([[:space:]]|$)'; then
  MERGE_REF="$(printf '%s' "$CMD" | sed -E 's/.*git[[:space:]]+merge//' | tr ' ' '\n' \
    | grep -Ev '^(-|$)' | head -n 1 | sed -E 's/[;&|)].*$//')"
  [[ -n "$MERGE_REF" ]] || allow
else
  allow
fi

cd "$ROOT" || allow
command -v cribelo >/dev/null 2>&1 || { echo "cribelo-gate : cribelo introuvable, contrôle sauté." >&2; allow; }

LIMIT=30m
CONF="$ROOT/.cursor/cribelo-gate.conf"
if [[ -f "$CONF" ]]; then
  v="$(sed -n 's/^FAIL_OVER=//p' "$CONF" | head -n 1 | tr -d '\r[:space:]')"
  [[ -n "$v" ]] && LIMIT="$v"
fi

MAIN="$(git symbolic-ref --quiet --short refs/remotes/origin/HEAD 2>/dev/null | sed 's#^origin/##')"
if [[ -z "$MAIN" ]]; then
  for b in main master; do git rev-parse --verify --quiet "$b" >/dev/null && { MAIN="$b"; break; }; done
fi
[[ -n "$MAIN" ]] || allow
CURRENT="$(git branch --show-current 2>/dev/null)"

DIR="."; WT=""
if [[ -n "$MERGE_REF" ]]; then
  if [[ "$CURRENT" == "$MAIN" ]]; then
    git rev-parse --verify --quiet "$MERGE_REF^{commit}" >/dev/null || allow
    WT="$(mktemp -d)/wt"
    git worktree add --detach --quiet "$WT" "$MERGE_REF" >/dev/null 2>&1 || allow
    DIR="$WT"
  elif [[ "$CURRENT" != "$MERGE_REF" ]]; then
    allow
  fi
fi

OUT="$(cribelo -C "$DIR" --base "$MAIN" --no-color --fail-over "$LIMIT" 2>&1)"; RC=$?
[[ -n "$WT" ]] && git worktree remove --force "$WT" >/dev/null 2>&1

if (( RC != 0 )) && printf '%s' "$OUT" | grep -qi 'over the'; then
  echo "cribelo-gate : temps de relecture au-dessus de $LIMIT." >&2
  deny "Limite Cribelo dépassée ($LIMIT, .cursor/cribelo-gate.conf). Découpe le travail en morceaux plus petits avant de fusionner."
elif (( RC != 0 )); then
  echo "cribelo-gate : cribelo a échoué (code $RC), contrôle sauté." >&2
fi
allow
