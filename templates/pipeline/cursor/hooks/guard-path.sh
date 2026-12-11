#!/usr/bin/env bash
# Hook preToolUse : limite les écritures selon .cursor/work/role (posé par record-role.sh).
# Sans rôle (orchestrateur), les écritures passent. Les écritures par Bash lui échappent :
# tests-guard.sh reste le contrôle de référence.
#   planner    : .cursor/work
#   tester     : TEST_DIR (stack.md)
#   dev, senior-dev : tout sauf TEST_DIR, composer.json, composer.lock, .cursor
#   backlog    : .cursor/backlog.md, .cursor/work
#   knowledge  : .cursor/knowledge.md, .cursor/backlog.md, .cursor/work
#   reviewer   : rien
set -uo pipefail

INPUT="$(cat)"
allow() { printf '%s\n' '{"permission":"allow"}'; exit 0; }
deny() {
  printf '{"permission":"deny","user_message":"%s","agent_message":"%s"}\n' "$1" "$1"
  exit 0
}

TOOL="$(printf '%s' "$INPUT" | sed -n 's/.*"tool_name"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -n 1)"
case "$TOOL" in
  Write|StrReplace|Delete|ApplyPatch|EditNotebook) ;;
  *) allow ;;
esac

ROOT="$(pwd)"
if [[ ! -d "$ROOT/.cursor" ]]; then
  alt="$(printf '%s' "$INPUT" | sed -n 's/.*"workspace_roots"[[:space:]]*:[[:space:]]*\[[[:space:]]*"\([^"]*\)".*/\1/p' | head -n 1)"
  [[ -n "$alt" ]] && ROOT="$alt"
fi

norm() { printf '%s' "$1" | sed -e 's#\\\{1,\}#/#g' -e 's#^/\([a-zA-Z]\)/#\1:/#'; }

FILE="$(printf '%s' "$INPUT" | sed -n 's/.*"file_path"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -n 1)"
[[ -n "$FILE" ]] || FILE="$(printf '%s' "$INPUT" | sed -n 's/.*"path"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -n 1)"
[[ -n "$FILE" ]] || allow
FILE="$(norm "$FILE")"
ROOT_N="$(norm "$ROOT")"

shopt -s nocasematch
[[ "$FILE" == "$ROOT_N"/* ]] && FILE="${FILE:$(( ${#ROOT_N} + 1 ))}"
FILE="${FILE#./}"

if [[ "/$FILE/" == */../* ]]; then
  deny "Écriture refusée par .cursor/hooks/guard-path.sh : chemin avec .. ($FILE)."
fi

ROLE="$(tr -d '\r' < "$ROOT/.cursor/work/role" 2>/dev/null || true)"
[[ -n "$ROLE" ]] || allow

STACK="$ROOT/.cursor/stack.md"
test_dir() {
  sed -n 's/^TEST_DIR:[[:space:]]*//p' "$STACK" 2>/dev/null | head -n 1 | tr -d '\r'
}

under() {
  local p="${1%/}"
  [[ "$FILE" == "$p" || "$FILE" == "$p"/* ]]
}

match_any() {
  local p
  for p in "$@"; do
    under "$p" && return 0
  done
  return 1
}

case "$ROLE" in
  planner)
    match_any ".cursor/work" || deny "Écriture refusée : le planner n'écrit que dans .cursor/work ($FILE)."
    ;;
  tester)
    td="$(test_dir)"
    [[ -z "$td" || "$td" == "À REMPLIR" ]] && deny "Écriture refusée : TEST_DIR absent de .cursor/stack.md, lancer /stack-init."
    match_any "$td" || deny "Écriture refusée : le tester n'écrit que dans $td ($FILE)."
    ;;
  dev|senior-dev)
    td="$(test_dir)"
    [[ -z "$td" || "$td" == "À REMPLIR" ]] && td=""
    if match_any ${td:+"$td"} "composer.json" "composer.lock" ".cursor"; then
      deny "Écriture refusée : $FILE est protégé (tests, composer, .cursor). Signale le problème par QUESTIONS:."
    fi
    ;;
  backlog)
    match_any ".cursor/backlog.md" ".cursor/work" || deny "Écriture refusée : le backlog n'écrit que .cursor/backlog.md et .cursor/work ($FILE)."
    ;;
  knowledge)
    match_any ".cursor/knowledge.md" ".cursor/backlog.md" ".cursor/work" || deny "Écriture refusée : knowledge n'écrit que knowledge.md, backlog.md et .cursor/work ($FILE)."
    ;;
  reviewer)
    deny "Écriture refusée : le reviewer ne modifie aucun fichier ($FILE)."
    ;;
esac
allow
