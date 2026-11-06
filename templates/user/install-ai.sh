#!/usr/bin/env bash
# Installe les règles et skills agnostiques dans un projet.
# Usage : install-ai.sh <projet> [--stack laravel|symfony] [claude agents vibe cursor ...]
#   Outils par défaut : claude agents vibe. --stack peut être répété.
set -euo pipefail
SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TEMPLATES="$(dirname "$SRC")"
DEST="${1:?Usage: install-ai.sh <projet> [--stack laravel|symfony] [outils...]}"; shift || true
[[ -d "$DEST" ]] || { echo "Répertoire introuvable: $DEST" >&2; exit 1; }

TOOLS=(); STACKS=()
while [[ $# -gt 0 ]]; do
  case "$1" in
    --stack) STACKS+=("${2:?--stack attend un nom}"); shift 2 ;;
    *) TOOLS+=("$1"); shift ;;
  esac
done
[[ ${#TOOLS[@]} -eq 0 ]] && TOOLS=(claude agents vibe)
for st in "${STACKS[@]}"; do
  [[ -f "$TEMPLATES/$st/AGENTS.md" ]] || { echo "Stack inconnue: $st" >&2; exit 1; }
done

copy_if_missing() {
  if [[ -e "$2" ]]; then echo "skip  $2 (déjà présent)"; else cp "$1" "$2"; echo "write $2"; fi
}

# Ajoute la section de stack à AGENTS.md une seule fois, entre marqueurs.
append_stack() {
  local st="$1" f="$DEST/AGENTS.md"
  if grep -q "<!-- bootia:$st -->" "$f"; then
    echo "skip  section $st dans AGENTS.md (déjà présente)"
    return
  fi
  { printf '\n<!-- bootia:%s -->\n' "$st"; cat "$TEMPLATES/$st/AGENTS.md"; printf '<!-- /bootia:%s -->\n' "$st"; } >> "$f"
  echo "write section $st dans AGENTS.md"
}

copy_skills() {
  local from="$1" dir="$2" s name
  for s in "$from"/*/; do
    name="$(basename "$s")"
    rm -rf "${DEST:?}/$dir/$name"
    cp -r "$s" "$DEST/$dir/$name"
    echo "write $dir/$name/"
  done
}

copy_if_missing "$SRC/AGENTS.md" "$DEST/AGENTS.md"
for st in "${STACKS[@]}"; do append_stack "$st"; done

for t in "${TOOLS[@]}"; do
  case "$t" in
    claude) copy_if_missing "$SRC/CLAUDE.md" "$DEST/CLAUDE.md"; dir=".claude/skills" ;;
    agents) dir=".agents/skills" ;;
    vibe)   dir=".vibe/skills" ;;
    cursor) dir=".cursor/skills" ;;
    *) echo "Outil inconnu: $t" >&2; exit 1 ;;
  esac
  mkdir -p "$DEST/$dir"
  copy_skills "$SRC/skills" "$dir"
  for st in "${STACKS[@]}"; do
    [[ -d "$TEMPLATES/$st/skills" ]] && copy_skills "$TEMPLATES/$st/skills" "$dir"
  done
done

for st in "${STACKS[@]}"; do
  [[ -x "$TEMPLATES/$st/install-quality.sh" ]] && echo "Outils qualité $st : $TEMPLATES/$st/install-quality.sh $DEST"
done
