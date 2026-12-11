#!/usr/bin/env bash
# Hook PreToolUse (Bash) : refuse les commandes destructrices. Sortie 2 = commande bloquée.
# Filet de sécurité par motifs, contournable : les règles permissions.deny de settings.json le complètent.
set -uo pipefail

INPUT="$(cat)"

PATTERNS=(
  'rm[[:space:]]+(-[[:alnum:]]+[[:space:]]+)*-[[:alnum:]]*[rR]'
  'rm[[:space:]]+(-[[:alnum:]-]+[[:space:]]+)*--recursive'
  'git[[:space:]]+push'
  'git[[:space:]]+reset[[:space:]]+--hard'
  'git[[:space:]]+clean[[:space:]]+-[[:alnum:]]*f'
  'git[[:space:]]+checkout[[:space:]]+(--[[:space:]]+)?\.'
  'migrate:(fresh|reset|refresh)'
  'db:wipe'
  'doctrine:(database|schema):drop'
  'DROP[[:space:]]+(DATABASE|TABLE|SCHEMA)'
  'TRUNCATE[[:space:]]+'
  'composer[[:space:]]+update'
)

for p in "${PATTERNS[@]}"; do
  if printf '%s' "$INPUT" | grep -Eiq -- "$p"; then
    echo "Commande bloquée par .opencode/hooks/block-dangerous.sh (motif : $p). Demander à l'utilisateur de la lancer lui-même." >&2
    exit 2
  fi
done
exit 0
