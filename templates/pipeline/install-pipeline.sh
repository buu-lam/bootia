#!/usr/bin/env bash
# Installe le pipeline agentique (/stack-init, /backlog, /story, /plan-lots, agents planner, tester, dev, reviewer, backlog, hooks) dans un projet PHP.
# Usage : install-pipeline.sh [--cribelo[=30m] | --no-cribelo] [projet]   (défaut : dossier courant)
#   --cribelo[=LIMITE]  installe le garde-fou Cribelo sans question (limite par défaut 30m)
#   --no-cribelo        saute l'étape Cribelo, et retire le garde-fou s'il était installé
#   Sans option : la question est posée, sauf si le garde-fou est déjà installé (mode et limite conservés).
# Relançable : agents, commandes, hooks et scripts sont mis à jour (copie .bak si modifiés localement) ;
# .claude/stack.md et .claude/knowledge.md ne sont jamais modifiés (modèle dans .new s'il a de nouvelles clés ou sections) ; settings.json est fusionné.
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

# Empreintes des fichiers posés par l'installeur : distingue une modification locale d'une mise à jour du template.
MANIFEST="$C/.pipeline-manifest"
touch "$MANIFEST"
sum() { cksum < "$1" | awk '{print $1 "-" $2}'; }
manifest_get() { awk -v f="$1" '$1 == f { print $2 }' "$MANIFEST"; }
manifest_set() {
  [[ "$(manifest_get "$1")" == "$2" ]] && return 0
  awk -v f="$1" '$1 != f' "$MANIFEST" > "$MANIFEST.tmp"
  printf '%s %s\n' "$1" "$2" >> "$MANIFEST.tmp"
  mv "$MANIFEST.tmp" "$MANIFEST"
}

# Copie un fichier géré par le template ; sauvegarde en .bak s'il a été modifié localement
# (différent du template et de ce que l'installeur avait posé).
install_managed() {
  local f="$1" src="$SRC/claude/$1" dst="$C/$1" want have
  want="$(sum "$src")"
  if [[ -e "$dst" ]]; then
    have="$(sum "$dst")"
    if [[ "$have" == "$want" ]]; then
      manifest_set "$f" "$want"
      echo "skip  .claude/$f (à jour)"
      return 0
    fi
    if [[ "$have" != "$(manifest_get "$f")" ]]; then
      cp "$dst" "$dst.bak"
      echo "warn  .claude/$f modifié localement : copie dans .claude/$f.bak"
    fi
  fi
  cp "$src" "$dst"
  manifest_set "$f" "$want"
  echo "write .claude/$f"
}

for f in commands/stack-init.md commands/story.md commands/backlog.md commands/plan-lots.md \
         agents/planner.md agents/tester.md agents/dev.md agents/reviewer.md agents/backlog.md agents/knowledge.md \
         scripts/review.sh scripts/tests-guard.sh scripts/run-lots.sh scripts/knowledge.sh hooks/block-dangerous.sh hooks/format-php.sh hooks/guard-path.sh; do
  install_managed "$f"
done
chmod +x "$C"/scripts/*.sh "$C"/hooks/*.sh

# Structure d'un stack.md : titres de section et clés (CLE: et « - Libellé : »), sans les valeurs.
# Les clés sont celles qui portent « À REMPLIR » dans le modèle.
stack_keys() {
  grep -E '^#{1,6} ' "$1" || true
  grep -E 'À REMPLIR' "$1" | sed -nE 's/^([A-Z_]+):.*/\1:/p; s/^(- [^:]+ ):.*/\1:/p' || true
}

# Fichier rempli par l'utilisateur : jamais modifié s'il existe ; .new + diff si le modèle a de nouvelles clés.
install_user_file() {
  local f="$1" hint="$2" src="$SRC/claude/$1" dst="$C/$1" missing="" k
  if [[ ! -e "$dst" ]]; then
    cp "$src" "$dst"
    echo "write .claude/$f ($hint)"
    return 0
  fi
  while IFS= read -r k; do
    [[ -n "$k" ]] || continue
    grep -qF -- "$k" "$dst" || missing+="      $k"$'\n'
  done < <(stack_keys "$src")
  if [[ -z "$missing" ]]; then
    rm -f "$dst.new"
    echo "skip  .claude/$f conservé, déjà à jour"
    return 0
  fi
  cp "$src" "$dst.new"
  echo "warn  .claude/$f conservé, mais le modèle a des sections ou clés absentes :"
  printf '%s' "$missing"
  echo "      Modèle écrit dans .claude/$f.new : fusion manuelle, puis supprimer le .new."
  (cd "$DEST" && diff -u ".claude/$f" ".claude/$f.new") || true
}
install_user_file stack.md "à remplir avec /stack-init"
install_user_file knowledge.md "complété en fin de story par l'agent knowledge, à committer"

if [[ ! -e "$C/settings.json" ]]; then
  cp "$SRC/claude/settings.json" "$C/settings.json"
  echo "write .claude/settings.json"
elif command -v php >/dev/null 2>&1 || declare -F php >/dev/null; then
  php "$SRC/merge-settings.php" "$C/settings.json" "$SRC/claude/settings.json"
  echo "merge .claude/settings.json (hooks et permissions.deny ajoutés)"
else
  echo "warn  php introuvable : fusionner à la main $SRC/claude/settings.json dans .claude/settings.json"
fi

for pat in '.claude/work/' '.claude/stack.md.new' '.claude/**/*.bak'; do
  if [[ -f "$DEST/.gitignore" ]] && grep -qxF -- "$pat" "$DEST/.gitignore"; then
    echo "skip  .gitignore ($pat déjà ignoré)"
  else
    printf '%s\n' "$pat" >> "$DEST/.gitignore"
    echo "write .gitignore ($pat)"
  fi
done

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

  install_managed hooks/cribelo-gate.sh | sed 's/^/  /'
  chmod +x "$C/hooks/cribelo-gate.sh"
  printf 'FAIL_OVER=%s\n' "$CRIBELO_LIMIT" > "$C/cribelo-gate.conf"
  echo "  write .claude/cribelo-gate.conf (FAIL_OVER=$CRIBELO_LIMIT)"
  if command -v php >/dev/null 2>&1 || declare -F php >/dev/null; then
    php "$SRC/merge-settings.php" "$C/settings.json" "$SRC/claude/settings.cribelo.json"
    echo "  merge .claude/settings.json (hook cribelo-gate)"
  else
    echo "  warn  php introuvable : fusionner à la main $SRC/claude/settings.cribelo.json dans .claude/settings.json"
  fi
}
# Retire le garde-fou d'une installation précédente (--no-cribelo explicite).
uninstall_cribelo() {
  echo
  if [[ ! -e "$C/cribelo-gate.conf" && ! -e "$C/hooks/cribelo-gate.sh" ]]; then
    echo "Garde-fou Cribelo : skip (--no-cribelo)"; return 0
  fi
  echo "Garde-fou Cribelo : retrait (--no-cribelo)"
  local h="$C/hooks/cribelo-gate.sh"
  if [[ -e "$h" ]]; then
    if [[ "$(sum "$h")" != "$(manifest_get hooks/cribelo-gate.sh)" ]]; then
      mv "$h" "$h.bak"; echo "  warn  .claude/hooks/cribelo-gate.sh modifié localement : déplacé en .bak"
    else
      rm -f "$h"; echo "  rm    .claude/hooks/cribelo-gate.sh"
    fi
    awk '$1 != "hooks/cribelo-gate.sh"' "$MANIFEST" > "$MANIFEST.tmp" && mv "$MANIFEST.tmp" "$MANIFEST"
  fi
  rm -f "$C/cribelo-gate.conf"; echo "  rm    .claude/cribelo-gate.conf"
  if command -v php >/dev/null 2>&1 || declare -F php >/dev/null; then
    php "$SRC/merge-settings.php" "$C/settings.json" "$SRC/claude/settings.cribelo.json" --remove
    echo "  merge .claude/settings.json (hook cribelo-gate retiré)"
  else
    echo "  warn  php introuvable : retirer à la main le hook cribelo-gate de .claude/settings.json"
  fi
}

# Sans option, une installation précédente en mode cribelo est conservée avec sa limite.
if [[ "$CRIBELO" == ask && -f "$C/cribelo-gate.conf" ]]; then
  prev="$(sed -n 's/^FAIL_OVER=//p' "$C/cribelo-gate.conf" | head -n 1 | tr -d '\r[:space:]')"
  CRIBELO=yes; CRIBELO_LIMIT="${prev:-30m}"
  echo; echo "Mode cribelo $CRIBELO_LIMIT conservé (--no-cribelo pour le retirer, --cribelo=<durée> pour changer la limite)."
fi
[[ "$CRIBELO" == no ]] && uninstall_cribelo || install_cribelo

echo
echo "Ensuite, dans Claude Code : /stack-init, puis /backlog (facultatif) et /story <user story | ID> ou /plan-lots"
