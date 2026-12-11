#!/usr/bin/env bash
# Hook beforeShellExecution : refuse les commandes destructrices.
# Répond toujours un JSON de permission (un JSON invalide bloquerait la commande).
set -uo pipefail

INPUT="$(cat)"
allow() { printf '%s\n' '{"permission":"allow"}'; exit 0; }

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
    printf '%s\n' '{"permission":"deny","user_message":"Commande bloquée par .cursor/hooks/block-dangerous.sh. Demander à l'\''utilisateur de la lancer lui-même.","agent_message":"Commande bloquée par .cursor/hooks/block-dangerous.sh. Demander à l'\''utilisateur de la lancer lui-même."}'
    exit 0
  fi
done
allow
