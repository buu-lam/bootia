#!/usr/bin/env bash
# Installe les règles et skills agnostiques (AGENTS.md + skills/) dans un projet.
# Usage : install-ai.sh [--harness=claude,cursor,codex,vibe,opencode] [--stack <nom> | --no-stack] [-y] [projet]
#   -h, --help          affiche cette aide
#   --harness=<liste>   un ou plusieurs harness séparés par des virgules (ordre indifférent) :
#                       claude (.claude/skills/ + CLAUDE.md), cursor (.cursor/skills/), codex (.agents/skills/),
#                       vibe (.vibe/skills/), opencode (.opencode/skills/)
#   Sans --harness : cases à cocher (Claude Code coché par défaut) ; sans terminal interactif, Claude seulement.
#   Ancienne forme encore comprise : noms en arguments simples (claude agents vibe cursor codex opencode) ;
#   « agents » = ancien nom de la cible .agents/skills/ (comme codex).
#   Dossier partagé = copie unique : .agents/skills/ est lu aussi par Vibe et OpenCode (et OpenCode lit .claude/skills/),
#   donc vibe et opencode ne créent pas leur propre dossier si un de ces dossiers est déjà installé.
#   --stack <nom>       ajoute la section de la stack (laravel, symfony, phalcon) ; peut être répété
#   --no-stack          désactive la détection de stack (sans --stack, elle est détectée puis confirmée)
#   -y, --yes           ne pose aucune question (stack détectée acceptée)
#   Projet par défaut : le dossier courant.
# AGENTS.md est toujours posé (jamais écrasé s'il existe) ; CLAUDE.md (« @AGENTS.md ») seulement pour claude, jamais écrasé.
# .bootia/local/ (commun à tous les harness) : README créé s'il manque, le reste du dossier n'est jamais touché ;
# AGENTS.md et les skills renvoient vers .bootia/local/AGENTS.md et .bootia/local/skills/<nom>.md.
# Cursor, Codex, Vibe et OpenCode lisent AGENTS.md seuls, sans fichier de renvoi. Les skills sont recopiées à chaque lancement.
set -euo pipefail
SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TEMPLATES="$(dirname "$SRC")"

HARNESS=""; STACKS=(); YES=0; NO_STACK=0; POS=()
while [[ $# -gt 0 ]]; do
  case "$1" in
    -h|--help) awk 'NR == 1 { next } /^#/ { sub(/^# ?/, ""); print; next } { exit }' "${BASH_SOURCE[0]}"; exit 0 ;;
    --harness=*) HARNESS="${HARNESS:+$HARNESS,}${1#--harness=}"; shift ;;
    --stack) STACKS+=("${2:?--stack attend un nom}"); shift 2 ;;
    --stack=*) STACKS+=("${1#--stack=}"); shift ;;
    --no-stack) NO_STACK=1; shift ;;
    -y|--yes) YES=1; shift ;;
    -*) echo "Option inconnue: $1" >&2; exit 1 ;;
    *) POS+=("$1"); shift ;;
  esac
done

# Arguments simples : noms de harness (ancienne forme) ou chemin du projet.
DEST=""
for a in "${POS[@]+"${POS[@]}"}"; do
  case "$a" in
    claude|cursor|codex|vibe|opencode|agents) HARNESS="${HARNESS:+$HARNESS,}$a" ;;
    *)
      if [[ -z "$DEST" && -d "$a" ]]; then DEST="$a"
      else echo "Outil inconnu ou répertoire introuvable: $a (claude, cursor, codex, vibe, opencode)" >&2; exit 1; fi ;;
  esac
done
DEST="$(cd "${DEST:-$PWD}" && pwd)"

W_CLAUDE=0; W_CURSOR=0; W_CODEX=0; W_VIBE=0; W_OPENCODE=0
if [[ -n "$HARNESS" ]]; then
  IFS=',' read -r -a hs <<< "${HARNESS// /}"
  for h in "${hs[@]}"; do
    case "$h" in
      claude) W_CLAUDE=1 ;; cursor) W_CURSOR=1 ;; codex|agents) W_CODEX=1 ;; vibe) W_VIBE=1 ;; opencode) W_OPENCODE=1 ;;
      "") ;;
      *) echo "Option inconnue: --harness=$h (claude, cursor, codex, vibe, opencode, séparés par des virgules)" >&2; exit 1 ;;
    esac
  done
  (( W_CLAUDE + W_CURSOR + W_CODEX + W_VIBE + W_OPENCODE > 0 )) || { echo "Option inconnue: --harness=$HARNESS (claude, cursor, codex, vibe, opencode)" >&2; exit 1; }
elif [[ $YES -eq 0 && -t 0 ]]; then
  # Pas de --harness : cases à cocher, Claude Code coché par défaut.
  W_CLAUDE=1
  box() { [[ $1 == 1 ]] && echo x || echo ' '; }
  while :; do
    echo "Harness à installer (tape un numéro pour cocher/décocher, Entrée pour valider) :"
    echo "  1) [$(box $W_CLAUDE)] Claude Code   (.claude/skills/, CLAUDE.md)"
    echo "  2) [$(box $W_CURSOR)] Cursor        (.cursor/skills/)"
    echo "  3) [$(box $W_CODEX)] Codex         (.agents/skills/)"
    echo "  4) [$(box $W_VIBE)] Mistral Vibe  (.vibe/skills/)"
    echo "  5) [$(box $W_OPENCODE)] OpenCode      (.opencode/skills/)"
    read -r -p "> " r || r=""
    case "$r" in
      1) W_CLAUDE=$((1 - W_CLAUDE)) ;;
      2) W_CURSOR=$((1 - W_CURSOR)) ;;
      3) W_CODEX=$((1 - W_CODEX)) ;;
      4) W_VIBE=$((1 - W_VIBE)) ;;
      5) W_OPENCODE=$((1 - W_OPENCODE)) ;;
      "") if (( W_CLAUDE + W_CURSOR + W_CODEX + W_VIBE + W_OPENCODE == 0 )); then echo "Coche au moins une case."; else break; fi ;;
      *) echo "Réponds 1 à 5, ou Entrée." ;;
    esac
  done
else
  W_CLAUDE=1
fi
echo "Projet : $DEST"

# shellcheck source=../lib/detect.sh
source "$TEMPLATES/lib/detect.sh"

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
for st in "${STACKS[@]+"${STACKS[@]}"}"; do
  [[ -f "$TEMPLATES/$st/AGENTS.md" ]] || { echo "Stack inconnue: $st" >&2; exit 1; }
done

copy_if_missing() {
  if [[ -e "$2" ]]; then echo "skip  ${2#"$DEST"/} (déjà présent)"; else cp "$1" "$2"; echo "write ${2#"$DEST"/}"; fi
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

# Consigne « .bootia/local/ » dans un AGENTS.md déjà présent (jamais écrasé) : ajoutée une seule fois, entre marqueurs.
append_local() {
  local f="$DEST/AGENTS.md"
  if grep -q "<!-- bootia:local -->" "$f"; then
    echo "skip  consigne locale dans AGENTS.md (déjà présente)"
    return
  fi
  { printf '\n<!-- bootia:local -->\n'; printf '# Consignes locales\n\nSi le fichier `.bootia/local/AGENTS.md` existe, lis-le avant de commencer : il complète ce fichier et prime sur lui en cas de conflit.\n'; printf '<!-- /bootia:local -->\n'; } >> "$f"
  echo "write consigne locale dans AGENTS.md"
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

# Dossiers de skills, sans doublon : .agents/skills/ est lu par Codex, Vibe, OpenCode (et Cursor) ;
# OpenCode lit aussi .claude/skills/. Vibe et OpenCode n'ont donc leur dossier propre que s'il n'y a pas déjà un dossier qu'ils lisent.
DIRS=()
(( W_CLAUDE )) && DIRS+=(.claude/skills)
(( W_CURSOR )) && DIRS+=(.cursor/skills)
(( W_CODEX ))  && DIRS+=(.agents/skills)
has_dir() { local d; for d in "${DIRS[@]+"${DIRS[@]}"}"; do [[ "$d" == "$1" ]] && return 0; done; return 1; }
if (( W_VIBE )); then
  if has_dir .agents/skills; then echo "skip  .vibe/skills (Vibe lit .agents/skills)"; else DIRS+=(.vibe/skills); fi
fi
if (( W_OPENCODE )); then
  if has_dir .agents/skills || has_dir .claude/skills; then echo "skip  .opencode/skills (OpenCode lit déjà .agents/skills ou .claude/skills)"
  else DIRS+=(.opencode/skills); fi
fi

copy_if_missing "$SRC/AGENTS.md" "$DEST/AGENTS.md"
for st in "${STACKS[@]+"${STACKS[@]}"}"; do append_stack "$st"; done
append_local
# .bootia/local/ : ajouts du projet, jamais écrasés. Seul le README est créé, et seulement s'il manque.
mkdir -p "$DEST/.bootia/local"
copy_if_missing "$SRC/local-README.md" "$DEST/.bootia/local/README.md"
# Claude Code lit AGENTS.md seul s'il n'y a pas de CLAUDE.md ; le renvoi garde le comportement explicite et reste valable si un CLAUDE.md est ajouté plus tard.
(( W_CLAUDE )) && copy_if_missing "$SRC/CLAUDE.md" "$DEST/CLAUDE.md"

for dir in "${DIRS[@]}"; do
  mkdir -p "$DEST/$dir"
  copy_skills "$SRC/skills" "$dir"
  for st in "${STACKS[@]+"${STACKS[@]}"}"; do
    [[ -d "$TEMPLATES/$st/skills" ]] && copy_skills "$TEMPLATES/$st/skills" "$dir"
  done
done

for st in "${STACKS[@]+"${STACKS[@]}"}"; do
  [[ -x "$TEMPLATES/$st/install-quality.sh" ]] && echo "Outils qualité $st : $TEMPLATES/$st/install-quality.sh $DEST"
done
exit 0
