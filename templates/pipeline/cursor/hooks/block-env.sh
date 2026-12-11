#!/usr/bin/env bash
# Hook beforeReadFile : refuse la lecture des fichiers .env.
set -uo pipefail

INPUT="$(cat)"
FILE="$(printf '%s' "$INPUT" | sed -n 's/.*"file_path"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -n 1 | sed 's#\\\{1,\}#/#g')"
base="$(basename "$FILE")"
if [[ "$base" == .env || "$base" == .env.* ]]; then
  printf '%s\n' '{"permission":"deny","user_message":"Lecture de .env refusée par .cursor/hooks/block-env.sh."}'
  exit 0
fi
printf '%s\n' '{"permission":"allow"}'
exit 0
