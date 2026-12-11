#!/usr/bin/env bash
# Généré par gen-harness.py. Adapte block-dangerous.sh (sortie 2 + message) au format de refus de Vibe.
set -uo pipefail
INPUT="$(cat)"
ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
MSG="$(printf '%s' "$INPUT" | bash "$ROOT/.vibe/hooks/block-dangerous.sh" 2>&1 >/dev/null)"; code=$?
if [[ $code -eq 2 ]]; then
  ESC="$(printf '%s' "$MSG" | awk 'BEGIN{ORS=""} {gsub(/\\/,"\\\\"); gsub(/"/,"\\\""); if (NR>1) print " "; print}')"
  printf '{"decision":"deny","reason":"%s"}\n' "$ESC"
fi
exit 0
