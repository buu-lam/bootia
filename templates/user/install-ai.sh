#!/usr/bin/env bash
# Installe les règles et skills agnostiques dans un projet.
# Usage : install-ai.sh [projet] [--stack laravel|symfony|phalcon] [claude agents vibe cursor ...]
#   Projet par défaut : le dossier courant. Outils par défaut : claude agents vibe. --stack peut être répété.
set -euo pipefail
SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TEMPLATES="$(dirname "$SRC")"
# Premier argument = projet s'il désigne un dossier ; sinon, dossier courant.
if [[ $# -gt 0 && "$1" != --* && -d "$1" ]]; then
  DEST="$1"; shift
else
  DEST="$PWD"
fi
DEST="$(cd "$DEST" && pwd)"
echo "Projet : $DEST"

# shellcheck source=../lib/detect.sh
source "$TEMPLATES/lib/detect.sh"

TOOLS=(); STACKS=(); YES=0; NO_STACK=0
while [[ $# -gt 0 ]]; do
  case "$1" in
    --stack) STACKS+=("${2:?--stack attend un nom}"); shift 2 ;;
    --no-stack) NO_STACK=1; shift ;;
    -y|--yes) YES=1; shift ;;
    *) TOOLS+=("$1"); shift ;;
  esac
done
[[ ${#TOOLS[@]} -eq 0 ]] && TOOLS=(claude agents vibe)

# Sans --stack : détection depuis composer.json / composer.lock, puis confirmation.
if [[ ${#STACKS[@]} -eq 0 && $NO_STACK -eq 0 ]]; then
  detected="$(detect_stack "$DEST")"
  if [[ -n "$detected" ]]; then
    echo "Détecté : $(describe_stack "$DEST" "$detected")"
    answer=o
    if [[ $YES -eq 0 && -t 0 ]]; then
      read -r -p "Installer la stack $detected ? [O/n] " answer
    fi
    [[ "$answer" =~ ^[nN] ]] || STACKS=("$detected")
  else
    echo "Aucune stack reconnue (Laravel, Symfony, Phalcon) : règles de base seulement. Forcer avec --stack <nom>."
  fi
fi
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
