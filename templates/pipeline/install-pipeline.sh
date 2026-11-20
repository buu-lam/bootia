#!/usr/bin/env bash
# Installe le pipeline agentique (/stack-init, /story, agents planner, tester, dev, reviewer, hooks) dans un projet PHP.
# Usage : install-pipeline.sh [--cribelo[=30m] | --no-cribelo] [projet]   (défaut : dossier courant)
#   --cribelo[=LIMITE]  installe le garde-fou Cribelo sans question (limite par défaut 30m)
#   --no-cribelo        saute l'étape Cribelo ; sans option, la question est posée
# Relançable : tout est recopié, sauf .claude/stack.md (jamais écrasé) et .claude/settings.json (fusionné).
set -euo pipefail
SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CRIBELO=ask; CRIBELO_LIMIT=""
POS=()
for a in "$@"; do
  case "$a" in
    --cribelo) CRIBELO=yes ;;
    --cribelo=*) CRIBELO=yes; CRIBELO_LIMIT="${a#--cribelo=}" ;;
    --no-cribelo) CRIBELO=no ;;
    -*) echo "Option inconnue: $a" >&2; exit 1 ;;
    *) POS+=("$a") ;;
  esac
done
DEST="${POS[0]:-$PWD}"
[[ -d "$DEST" ]] || { echo "Répertoire introuvable: $DEST" >&2; exit 1; }
DEST="$(cd "$DEST" && pwd)"
echo "Projet : $DEST"

# Windows (Git Bash) : php existe parfois seulement en .bat.
if ! command -v php >/dev/null 2>&1 && command -v php.bat >/dev/null 2>&1; then
  php() { php.bat "$@"; }
fi

C="$DEST/.claude"
mkdir -p "$C/commands" "$C/agents" "$C/scripts" "$C/hooks"

for f in commands/stack-init.md commands/story.md agents/planner.md agents/tester.md agents/dev.md agents/reviewer.md \
         scripts/review.sh scripts/tests-guard.sh hooks/block-dangerous.sh hooks/format-php.sh hooks/guard-path.sh; do
  cp "$SRC/claude/$f" "$C/$f"
  echo "write .claude/$f"
done
chmod +x "$C"/scripts/*.sh "$C"/hooks/*.sh

if [[ -e "$C/stack.md" ]]; then
  echo "skip  .claude/stack.md (déjà présent)"
else
  cp "$SRC/claude/stack.md" "$C/stack.md"
  echo "write .claude/stack.md (à remplir avec /stack-init)"
fi

if [[ ! -e "$C/settings.json" ]]; then
  cp "$SRC/claude/settings.json" "$C/settings.json"
  echo "write .claude/settings.json"
elif command -v php >/dev/null 2>&1 || declare -F php >/dev/null; then
  php "$SRC/merge-settings.php" "$C/settings.json" "$SRC/claude/settings.json"
  echo "merge .claude/settings.json (hooks et permissions.deny ajoutés)"
else
  echo "warn  php introuvable : fusionner à la main $SRC/claude/settings.json dans .claude/settings.json"
fi

if [[ -f "$DEST/.gitignore" ]] && grep -qxF '.claude/work/' "$DEST/.gitignore"; then
  echo "skip  .gitignore (.claude/work/ déjà ignoré)"
else
  printf '.claude/work/\n' >> "$DEST/.gitignore"
  echo "write .gitignore (.claude/work/)"
fi

echo
echo "Prérequis de la review OpenRouter (facultatif, sinon review par Claude) :"
command -v jq >/dev/null 2>&1 && echo "  ok      jq" || echo "  manque  jq"
command -v curl >/dev/null 2>&1 && echo "  ok      curl" || echo "  manque  curl"
[[ -n "${OPENROUTER_API_KEY:-}" ]] && echo "  ok      OPENROUTER_API_KEY" || echo "  manque  OPENROUTER_API_KEY"

# --- Étape optionnelle : garde-fou Cribelo (temps de relecture avant merge vers main ou PR) ---
install_cribelo() {
  echo
  echo "Garde-fou Cribelo :"
  if [[ "$CRIBELO" == ask ]]; then
    local r=""
    read -r -p "  Installer le hook (bloque merge/PR au-delà d'un temps de relecture) ? [o/N] " r || true
    [[ "$r" =~ ^[oOyY] ]] || { echo "  skip  étape Cribelo"; return 0; }
    [[ -n "$CRIBELO_LIMIT" ]] || { read -r -p "  Limite de temps de relecture [30m] : " CRIBELO_LIMIT || true; }
  fi
  CRIBELO_LIMIT="${CRIBELO_LIMIT:-30m}"
  [[ "$CRIBELO_LIMIT" =~ ^([0-9]+h)?([0-9]+m)?$ && -n "$CRIBELO_LIMIT" ]] \
    || { echo "  warn  limite invalide ($CRIBELO_LIMIT, ex. 30m, 1h, 1h30m) : étape sautée"; return 0; }

  # Langages lus par Cribelo : Go, PHP, Python, Rust, TypeScript, Java, C#.
  if ! git -C "$DEST" ls-files 2>/dev/null | grep -Eiq '\.(go|php|py|rs|tsx?|java|cs)$'; then
    echo "  skip  aucun fichier Go/PHP/Python/Rust/TypeScript/Java/C# suivi par git : Cribelo ne lirait rien"
    return 0
  fi

  if ! command -v cribelo >/dev/null 2>&1; then
    local how
    if command -v brew >/dev/null 2>&1; then how="brew install cribelo/tap/cribelo"
    elif [[ "$(uname -s)" == MINGW* || "$(uname -s)" == MSYS* ]]; then how=""
    else how="curl -fsSL https://raw.githubusercontent.com/cribelo/cribelo/main/install.sh | sh"
    fi
    if [[ -z "$how" ]]; then
      echo "  manque cribelo : télécharger le binaire Windows sur https://github.com/cribelo/cribelo/releases,"
      echo "         le mettre dans le PATH, puis relancer ce script. Étape sautée."
      return 0
    fi
    echo "  manque cribelo. Installation : $how"
    local r=""
    [[ "$CRIBELO" == ask ]] && { read -r -p "  Lancer cette commande ? [o/N] " r || true; }
    if [[ "$r" =~ ^[oOyY] ]]; then
      bash -c "$how" && command -v cribelo >/dev/null 2>&1 || { echo "  warn  installation échouée : étape sautée"; return 0; }
    else
      echo "  skip  étape Cribelo (cribelo absent)"; return 0
    fi
  fi
  echo "  ok    $(cribelo --version 2>/dev/null | head -n 1)"

  cp "$SRC/claude/hooks/cribelo-gate.sh" "$C/hooks/cribelo-gate.sh"
  chmod +x "$C/hooks/cribelo-gate.sh"
  echo "  write .claude/hooks/cribelo-gate.sh"
  printf 'FAIL_OVER=%s\n' "$CRIBELO_LIMIT" > "$C/cribelo-gate.conf"
  echo "  write .claude/cribelo-gate.conf (FAIL_OVER=$CRIBELO_LIMIT)"
  if command -v php >/dev/null 2>&1 || declare -F php >/dev/null; then
    php "$SRC/merge-settings.php" "$C/settings.json" "$SRC/claude/settings.cribelo.json"
    echo "  merge .claude/settings.json (hook cribelo-gate)"
  else
    echo "  warn  php introuvable : fusionner à la main $SRC/claude/settings.cribelo.json dans .claude/settings.json"
  fi
}
[[ "$CRIBELO" == no ]] && { echo; echo "Garde-fou Cribelo : skip (--no-cribelo)"; } || install_cribelo

echo
echo "Ensuite, dans Claude Code : /stack-init, puis /story <user story>"
