#!/usr/bin/env bash
# Installe les règles et skills agnostiques dans un projet.
# Usage : install-ai.sh <projet> [claude agents vibe cursor ...]   (défaut : claude agents vibe)
set -euo pipefail
SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEST="${1:?Usage: install-ai.sh <projet> [outils...]}"; shift || true
[[ -d "$DEST" ]] || { echo "Répertoire introuvable: $DEST" >&2; exit 1; }
TOOLS=("$@"); [[ ${#TOOLS[@]} -eq 0 ]] && TOOLS=(claude agents vibe)

copy_if_missing() {
  if [[ -e "$2" ]]; then echo "skip  $2 (déjà présent)"; else cp "$1" "$2"; echo "write $2"; fi
}

copy_if_missing "$SRC/AGENTS.md" "$DEST/AGENTS.md"
for t in "${TOOLS[@]}"; do
  case "$t" in
    claude) copy_if_missing "$SRC/CLAUDE.md" "$DEST/CLAUDE.md"; dir=".claude/skills" ;;
    agents) dir=".agents/skills" ;;
    vibe)   dir=".vibe/skills" ;;
    cursor) dir=".cursor/skills" ;;
    *) echo "Outil inconnu: $t" >&2; exit 1 ;;
  esac
  mkdir -p "$DEST/$dir"
  for s in "$SRC"/skills/*/; do
    name="$(basename "$s")"
    mkdir -p "$DEST/$dir/$name"
    cp "$s/SKILL.md" "$DEST/$dir/$name/SKILL.md"
    echo "write $dir/$name/SKILL.md"
  done
done
