#!/usr/bin/env bash
# sessionStart : efface le rôle. subagentStart : mémorise le sous-agent du pipeline.
# subagentStop : retire ce rôle. guard-path.sh s'en sert pour limiter les écritures.
# Sous-agents reconnus : planner, tester, dev, senior-dev, reviewer, backlog, knowledge.
set -uo pipefail

INPUT="$(cat)"
ROOT="$(pwd)"
mkdir -p "$ROOT/.cursor/work"
ROLE="$ROOT/.cursor/work/role"

field() {
  printf '%s' "$INPUT" | sed -n "s/.*\"$1\"[[:space:]]*:[[:space:]]*\"\\([^\"]*\\)\".*/\\1/p" | head -n 1
}

event="$(field hook_event_name)"
type="$(field subagent_type)"

known=0
case "$type" in
  planner|tester|dev|senior-dev|reviewer|backlog|knowledge) known=1 ;;
esac

if [[ "$event" == "sessionStart" ]]; then
  rm -f "$ROLE"
  exit 0
fi

if [[ "$event" == "subagentStart" ]]; then
  if (( known )); then
    printf '%s\n' "$type" > "$ROLE"
  fi
  printf '%s\n' '{"permission":"allow"}'
  exit 0
fi

if [[ "$event" == "subagentStop" ]] && (( known )); then
  current="$(tr -d '\r' < "$ROLE" 2>/dev/null || true)"
  [[ "$current" == "$type" ]] && rm -f "$ROLE"
fi
exit 0
