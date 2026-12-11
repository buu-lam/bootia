#!/usr/bin/env bash
# Hook PostToolUse (Edit|Write) : formate le fichier .php modifié puis vérifie sa syntaxe,
# avec FORMAT_CMD et SYNTAX_CMD de .claude/stack.md. Sortie 2 = erreur renvoyée à l'agent.
set -uo pipefail

INPUT="$(cat)"
ROOT="${CLAUDE_PROJECT_DIR:-$(pwd)}"
STACK="$ROOT/.claude/stack.md"
[[ -f "$STACK" ]] || exit 0

# Chemin du fichier dans le JSON du hook ; sous Windows, les antislashs deviennent des /.
FILE="$(printf '%s' "$INPUT" | sed -n 's/.*"file_path"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -n 1 | sed 's#\\\{1,\}#/#g')"
[[ "$FILE" == *.php ]] || exit 0

# Chemin relatif à la racine : valable aussi dans un conteneur.
ROOT_N="$(printf '%s' "$ROOT" | sed 's#\\#/#g')"
shopt -s nocasematch
[[ "$FILE" == "$ROOT_N"/* ]] && FILE="${FILE:$(( ${#ROOT_N} + 1 ))}"
shopt -u nocasematch

stack_value() {
  sed -n "s/^$1:[[:space:]]*//p" "$STACK" | head -n 1 | tr -d '\r'
}

cd "$ROOT" || exit 0
[[ -f "$FILE" ]] || exit 0

for key in FORMAT_CMD SYNTAX_CMD; do
  cmd="$(stack_value "$key")"
  [[ -z "$cmd" || "$cmd" == "À REMPLIR" ]] && continue
  # La commande vient de stack.md, fichier du projet : découpage sur les espaces voulu.
  # shellcheck disable=SC2086
  out="$($cmd "$FILE" 2>&1)"; code=$?
  # phpcbf 3.x sort en 1 quand il a corrigé le fichier : c'est un succès.
  [[ $code -eq 1 && "$cmd" == *phpcbf* ]] && code=0
  if (( code != 0 )); then
    printf '%s a échoué sur %s :\n%s\n' "$key" "$FILE" "$out" >&2
    exit 2
  fi
done
exit 0
