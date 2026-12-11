#!/usr/bin/env bash
# Généré par gen-harness.py. Injecte au démarrage d'un sous-agent du pipeline ses connaissances du projet,
# extraites par knowledge.sh. Ne bloque jamais : sans injection, l'agent lance le script lui-même.
set -uo pipefail
INPUT="$(cat)"
ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
AGENT="$(printf '%s' "$INPUT" | sed -n 's/.*"agent_type"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -n 1)"
AGENT="${AGENT##*:}"
case "$AGENT" in planner|tester|dev|senior-dev|reviewer) ;; *) exit 0 ;; esac
TEXT="$(bash "$ROOT/.codex/scripts/knowledge.sh" pour "$AGENT" 2>/dev/null)" || exit 0
TEXT="Connaissances du projet, injectées au démarrage (inutile de relancer knowledge.sh) :

$TEXT"
# Codex ajoute la sortie texte au contexte du sous-agent.
printf '%s\n' "$TEXT"
exit 0
