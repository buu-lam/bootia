#!/usr/bin/env bash
# Hook SubagentStart : injecte au démarrage d'un sous-agent ses connaissances du projet,
# générées par knowledge.sh pour son nom (planner, tester, dev, senior-dev, reviewer).
# Les autres agents ne reçoivent rien. Ne bloque jamais : en cas de souci, l'agent lance le script lui-même.
set -uo pipefail

INPUT="$(cat)"
ROOT="${CLAUDE_PROJECT_DIR:-$(pwd)}"
AGENT="$(printf '%s' "$INPUT" | sed -n 's/.*"agent_type"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -n 1)"
AGENT="${AGENT##*:}"   # nom de plugin éventuel : « plugin:dev » → « dev »
case "$AGENT" in planner|tester|dev|senior-dev|reviewer) ;; *) exit 0 ;; esac
command -v php >/dev/null 2>&1 || exit 0

TEXT="$(bash "$ROOT/.claude/scripts/knowledge.sh" pour "$AGENT" 2>/dev/null)" || exit 0
printf '%s' "$TEXT" | php -r '
  $t = stream_get_contents(STDIN);
  echo json_encode(["hookSpecificOutput" => ["hookEventName" => "SubagentStart",
    "additionalContext" => "Connaissances du projet, injectées au démarrage (inutile de relancer knowledge.sh) :\n\n" . $t]],
    JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES);'
exit 0
