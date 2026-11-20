#!/usr/bin/env bash
# Hook PreToolUse (Write|Edit), déclaré dans l'en-tête des agents planner, tester et dev : contrôle le chemin écrit.
# Sortie 2 = écriture refusée, le message est renvoyé à l'agent.
# Usage : guard-path.sh <chemin>...          écriture autorisée seulement dans ces chemins (planner, tester)
#         guard-path.sh --deny <chemin>...   écriture interdite dans ces chemins (dev)
# Un chemin est un dossier ou un fichier, relatif à la racine. Le mot TEST_DIR est remplacé par sa valeur dans .claude/stack.md.
# Ne voit pas les écritures faites par Bash : tests-guard.sh reste le contrôle de référence.
set -uo pipefail

INPUT="$(cat)"
ROOT="${CLAUDE_PROJECT_DIR:-$(pwd)}"
STACK="$ROOT/.claude/stack.md"

MODE=allow
[[ "${1:-}" == "--deny" ]] && { MODE=deny; shift; }
(( $# > 0 )) || exit 0

# Antislashs en /, et /c/... (Git Bash) en c:/... pour comparer la racine et le fichier.
norm() { printf '%s' "$1" | sed -e 's#\\\{1,\}#/#g' -e 's#^/\([a-zA-Z]\)/#\1:/#'; }

FILE="$(printf '%s' "$INPUT" | sed -n 's/.*"file_path"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -n 1)"
[[ -n "$FILE" ]] || exit 0
FILE="$(norm "$FILE")"
ROOT_N="$(norm "$ROOT")"

shopt -s nocasematch
[[ "$FILE" == "$ROOT_N"/* ]] && FILE="${FILE:$(( ${#ROOT_N} + 1 ))}"
FILE="${FILE#./}"

if [[ "/$FILE/" == */../* ]]; then
  echo "Écriture refusée par .claude/hooks/guard-path.sh : chemin avec « .. » ($FILE). Donner le chemin direct." >&2
  exit 2
fi

PATHS=()
for p in "$@"; do
  if [[ "$p" == "TEST_DIR" ]]; then
    p="$(sed -n 's/^TEST_DIR:[[:space:]]*//p' "$STACK" 2>/dev/null | head -n 1 | tr -d '\r')"
    [[ -z "$p" || "$p" == "À REMPLIR" ]] && continue
  fi
  p="${p#./}"
  PATHS+=("${p%/}")
done

if (( ${#PATHS[@]} == 0 )); then
  [[ "$MODE" == deny ]] && exit 0
  echo "Écriture refusée par .claude/hooks/guard-path.sh : TEST_DIR absent de .claude/stack.md, lancer /stack-init." >&2
  exit 2
fi

MATCH=0
for p in "${PATHS[@]}"; do
  [[ "$FILE" == "$p" || "$FILE" == "$p"/* ]] && MATCH=1
done

if [[ "$MODE" == allow && $MATCH == 0 ]]; then
  echo "Écriture refusée par .claude/hooks/guard-path.sh : $FILE est hors de ${PATHS[*]}. Tu n'écris que dans ces chemins ; pour le reste, réponds par QUESTIONS:." >&2
  exit 2
fi
if [[ "$MODE" == deny && $MATCH == 1 ]]; then
  echo "Écriture refusée par .claude/hooks/guard-path.sh : $FILE est protégé (${PATHS[*]}). Signale le problème par QUESTIONS: au lieu de le contourner." >&2
  exit 2
fi
exit 0
