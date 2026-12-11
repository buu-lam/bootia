#!/usr/bin/env bash
# Installe le pipeline agentique (/stack-init, /backlog, /story, /plan-lots) dans un projet PHP.
# Usage : install-pipeline.sh [--harness=claude,cursor,codex,vibe,opencode] [--cribelo[=30m] | --no-cribelo] [projet]
#   -h, --help          affiche cette aide
#   --harness=<liste>   un ou plusieurs harness séparés par des virgules (ordre indifférent) :
#                       claude (.claude/), cursor (.cursor/), codex (.codex/ et .agents/skills/), vibe (.vibe/), opencode (.opencode/)
#   Sans --harness : cases à cocher (Claude Code coché par défaut) ; sans terminal interactif, Claude seulement.
#   Codex, Vibe et OpenCode viennent de codex/, vibe/ et opencode/, générés depuis claude/ par gen-harness.py.
#   Anciennes options encore comprises : --only=claude|cursor|both, --cursor (= claude,cursor).
#   --cribelo[=LIMITE]  installe le garde-fou Cribelo sans question (limite par défaut 30m)
#   --no-cribelo        saute l'étape Cribelo, et retire le garde-fou s'il était installé
#   Sans option : la question est posée, sauf si le garde-fou est déjà installé (mode et limite conservés).
# Relançable : agents, commandes, hooks et scripts sont mis à jour (copie .bak si modifiés localement) ;
# stack.md et knowledge.md ne sont jamais écrasés (modèle dans .new s'il a de nouvelles clés ou sections) ;
# les lignes de stack.md encore « À REMPLIR » sont préremplies par scripts/stack-detect.sh.
set -euo pipefail
SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CRIBELO=ask; CRIBELO_LIMIT=""; HARNESS=""
POS=()
for a in "$@"; do
  case "$a" in
    --cribelo) CRIBELO=yes ;;
    --cribelo=*) CRIBELO=yes; CRIBELO_LIMIT="${a#--cribelo=}" ;;
    --no-cribelo) CRIBELO=no ;;
    -h|--help) awk 'NR == 1 { next } /^#/ { sub(/^# ?/, ""); print; next } { exit }' "${BASH_SOURCE[0]}"; exit 0 ;;
    --harness=*) HARNESS="${a#--harness=}" ;;
    --only=both) HARNESS="claude,cursor" ;;
    --only=*) HARNESS="${a#--only=}" ;;
    --cursor) HARNESS="claude,cursor" ;;
    -*) echo "Option inconnue: $a" >&2; exit 1 ;;
    *) POS+=("$a") ;;
  esac
done
W_CLAUDE=0; W_CURSOR=0; W_CODEX=0; W_VIBE=0; W_OPENCODE=0
if [[ -n "$HARNESS" ]]; then
  IFS=',' read -r -a hs <<< "${HARNESS// /}"
  for h in "${hs[@]}"; do
    case "$h" in
      claude) W_CLAUDE=1 ;; cursor) W_CURSOR=1 ;; codex) W_CODEX=1 ;; vibe) W_VIBE=1 ;; opencode) W_OPENCODE=1 ;;
      "") ;;
      *) echo "Option inconnue: --harness=$HARNESS (claude, cursor, codex, vibe, opencode, séparés par des virgules)" >&2; exit 1 ;;
    esac
  done
  (( W_CLAUDE + W_CURSOR + W_CODEX + W_VIBE + W_OPENCODE > 0 )) || { echo "Option inconnue: --harness=$HARNESS (claude, cursor, codex, vibe, opencode)" >&2; exit 1; }
elif [[ -t 0 ]]; then
  # Pas de --harness : cases à cocher, Claude Code coché par défaut.
  W_CLAUDE=1
  box() { [[ $1 == 1 ]] && echo x || echo ' '; }
  while :; do
    echo "Harness à installer (tape un numéro pour cocher/décocher, Entrée pour valider) :"
    echo "  1) [$(box $W_CLAUDE)] Claude Code   (.claude/)"
    echo "  2) [$(box $W_CURSOR)] Cursor        (.cursor/)"
    echo "  3) [$(box $W_CODEX)] Codex         (.codex/, .agents/skills/)"
    echo "  4) [$(box $W_VIBE)] Mistral Vibe  (.vibe/)"
    echo "  5) [$(box $W_OPENCODE)] OpenCode      (.opencode/)"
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
DEST="${POS[0]:-$PWD}"
[[ -d "$DEST" ]] || { echo "Répertoire introuvable: $DEST" >&2; exit 1; }
DEST="$(cd "$DEST" && pwd)"
echo "Projet : $DEST"

# Windows (Git Bash) : php existe parfois seulement en .bat.
if ! command -v php >/dev/null 2>&1 && command -v php.bat >/dev/null 2>&1; then
  php() { php.bat "$@"; }
fi

# Préremplit <harness>/stack.md avec ce que stack-detect.sh trouve dans le projet (lignes « À REMPLIR » seulement).
prefill_stack() {
  local dir="$1"
  [[ -f "$DEST/$dir/scripts/stack-detect.sh" && -f "$DEST/$dir/stack.md" ]] || return 0
  grep -q 'À REMPLIR' "$DEST/$dir/stack.md" || return 0
  echo "Préremplissage de $dir/stack.md :"
  local out
  if ! out="$(bash "$DEST/$dir/scripts/stack-detect.sh" --write "$DEST" 2>&1)"; then
    printf '%s\n' "$out" | sed 's/^/  /'
    echo "  warn  stack-detect.sh a échoué : /stack-init remplira tout"
    return 0
  fi
  # Rapport complet une fois ; pour les harness suivants, seulement le bilan d'écriture.
  if [[ -z "${PREFILL_SHOWN:-}" ]]; then printf '%s\n' "$out" | sed 's/^/  /'; PREFILL_SHOWN=1
  else printf '%s\n' "$out" | sed -n '/^stack.md :/,$p' | sed 's/^/  /'; fi
}

if (( W_CLAUDE )); then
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
         agents/planner.md agents/tester.md agents/dev.md agents/senior-dev.md agents/reviewer.md agents/backlog.md agents/knowledge.md \
         scripts/review.sh scripts/tests-guard.sh scripts/run-lots.sh scripts/knowledge.sh scripts/stack-detect.sh hooks/block-dangerous.sh hooks/format-php.sh hooks/guard-path.sh hooks/knowledge-inject.sh; do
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
install_user_file stack.md "à compléter avec /stack-init"
install_user_file knowledge.md "complété en fin de story par l'agent knowledge, à committer"
prefill_stack .claude

if [[ ! -e "$C/settings.json" ]]; then
  cp "$SRC/claude/settings.json" "$C/settings.json"
  echo "write .claude/settings.json"
elif command -v php >/dev/null 2>&1 || declare -F php >/dev/null; then
  php "$SRC/merge-settings.php" "$C/settings.json" "$SRC/claude/settings.json"
  echo "merge .claude/settings.json (hooks et permissions.deny ajoutés)"
else
  echo "warn  php introuvable : fusionner à la main $SRC/claude/settings.json dans .claude/settings.json"
fi

for pat in '.claude/work/' '.claude/knowledge/' '.claude/stack.md.new' '.claude/**/*.bak'; do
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
    [[ "$r" =~ ^[oOyY] ]] || { CRIBELO_ANSWER=no; echo "  skip  étape Cribelo"; return 0; }
    CRIBELO_ANSWER=yes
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

fi

install_cursor_tree() {
  local C="$DEST/.cursor"
  mkdir -p "$C/skills" "$C/agents" "$C/scripts" "$C/hooks"
  local MANIFEST="$C/.pipeline-manifest"
  touch "$MANIFEST"
  sum() { cksum < "$1" | awk '{print $1 "-" $2}'; }
  manifest_get() { awk -v f="$1" '$1 == f { print $2 }' "$MANIFEST"; }
  manifest_set() {
    [[ "$(manifest_get "$1")" == "$2" ]] && return 0
    awk -v f="$1" '$1 != f' "$MANIFEST" > "$MANIFEST.tmp"
    printf '%s %s\n' "$1" "$2" >> "$MANIFEST.tmp"
    mv "$MANIFEST.tmp" "$MANIFEST"
  }
  install_mapped() {
    local f="$1" src="$2" dst="$3" want have
    want="$(sum "$src")"
    if [[ -e "$dst" ]]; then
      have="$(sum "$dst")"
      if [[ "$have" == "$want" ]]; then
        manifest_set "$f" "$want"
        echo "skip  .cursor/$f (à jour)"
        return 0
      fi
      if [[ "$have" != "$(manifest_get "$f")" ]]; then
        cp "$dst" "$dst.bak"
        echo "warn  .cursor/$f modifié localement : copie dans .cursor/$f.bak"
      fi
    fi
    mkdir -p "$(dirname "$dst")"
    cp "$src" "$dst"
    manifest_set "$f" "$want"
    echo "write .cursor/$f"
  }
  local f name
  for f in commands/stack-init.md commands/story.md commands/backlog.md commands/plan-lots.md; do
    name="$(basename "$f" .md)"
    install_mapped "skills/$name/SKILL.md" "$SRC/cursor/$f" "$C/skills/$name/SKILL.md"
  done
  for f in agents/planner.md agents/tester.md agents/dev.md agents/senior-dev.md agents/reviewer.md agents/backlog.md agents/knowledge.md \
           scripts/review.sh scripts/tests-guard.sh scripts/run-lots.sh scripts/knowledge.sh scripts/stack-detect.sh \
           hooks/block-dangerous.sh hooks/format-php.sh hooks/guard-path.sh hooks/record-role.sh hooks/block-env.sh; do
    [[ -f "$SRC/cursor/$f" ]] || continue
    install_mapped "$f" "$SRC/cursor/$f" "$C/$f"
  done
  chmod +x "$C"/scripts/*.sh "$C"/hooks/*.sh 2>/dev/null || true

  stack_keys() {
    grep -E '^#{1,6} ' "$1" || true
    grep -E 'À REMPLIR' "$1" | sed -nE 's/^([A-Z_]+):.*/\1:/p; s/^(- [^:]+ ):.*/\1:/p' || true
  }
  install_user_file() {
    local f="$1" hint="$2" src="$SRC/cursor/$1" dst="$C/$1" missing="" k
    if [[ ! -e "$dst" ]]; then
      cp "$src" "$dst"
      echo "write .cursor/$f ($hint)"
      return 0
    fi
    while IFS= read -r k; do
      [[ -n "$k" ]] || continue
      grep -qF -- "$k" "$dst" || missing+="      $k"$'\n'
    done < <(stack_keys "$src")
    if [[ -z "$missing" ]]; then
      rm -f "$dst.new"
      echo "skip  .cursor/$f conservé, déjà à jour"
      return 0
    fi
    cp "$src" "$dst.new"
    echo "warn  .cursor/$f conservé, mais le modèle a des sections ou clés absentes :"
    printf '%s' "$missing"
    echo "      Modèle écrit dans .cursor/$f.new : fusion manuelle, puis supprimer le .new."
    (cd "$DEST" && diff -u ".cursor/$f" ".cursor/$f.new") || true
  }
  install_user_file stack.md "à compléter avec /stack-init"
  install_user_file knowledge.md "complété en fin de story par l'agent knowledge, à committer"
  prefill_stack .cursor

  if [[ ! -e "$C/hooks.json" ]]; then
    cp "$SRC/cursor/hooks.json" "$C/hooks.json"
    echo "write .cursor/hooks.json"
  elif command -v php >/dev/null 2>&1 || declare -F php >/dev/null; then
    php "$SRC/merge-hooks.php" "$C/hooks.json" "$SRC/cursor/hooks.json"
    echo "merge .cursor/hooks.json"
  else
    echo "warn  php introuvable : fusionner à la main $SRC/cursor/hooks.json dans .cursor/hooks.json"
  fi

  for pat in '.cursor/work/' '.cursor/knowledge/' '.cursor/stack.md.new' '.cursor/**/*.bak'; do
    if [[ -f "$DEST/.gitignore" ]] && grep -qxF -- "$pat" "$DEST/.gitignore"; then
      echo "skip  .gitignore ($pat déjà ignoré)"
    else
      printf '%s\n' "$pat" >> "$DEST/.gitignore"
      echo "write .gitignore ($pat)"
    fi
  done

  # Cribelo : même choix que pour Claude, fichiers sous .cursor/.
  if [[ "${CRIBELO_ANSWER:-}" == no ]]; then
    echo "Garde-fou Cribelo (Cursor) : skip (même choix que pour Claude)"
    return 0
  fi
  if [[ "$CRIBELO" == no ]]; then
    if [[ -e "$C/cribelo-gate.conf" || -e "$C/hooks/cribelo-gate.sh" ]]; then
      echo "Garde-fou Cribelo (Cursor) : retrait (--no-cribelo)"
      rm -f "$C/cribelo-gate.conf"
      if [[ -e "$C/hooks/cribelo-gate.sh" ]]; then
        if [[ "$(sum "$C/hooks/cribelo-gate.sh")" != "$(manifest_get hooks/cribelo-gate.sh)" ]]; then
          mv "$C/hooks/cribelo-gate.sh" "$C/hooks/cribelo-gate.sh.bak"
          echo "  warn  .cursor/hooks/cribelo-gate.sh modifié localement : déplacé en .bak"
        else
          rm -f "$C/hooks/cribelo-gate.sh"
          echo "  rm    .cursor/hooks/cribelo-gate.sh"
        fi
      fi
      if command -v php >/dev/null 2>&1 || declare -F php >/dev/null; then
        php "$SRC/merge-hooks.php" "$C/hooks.json" "$SRC/cursor/hooks.cribelo.json" --remove
        echo "  merge .cursor/hooks.json (hook cribelo-gate retiré)"
      fi
    fi
    return 0
  fi
  local limit="$CRIBELO_LIMIT"
  if [[ "$CRIBELO" == ask && "${CRIBELO_ANSWER:-}" != yes ]]; then
    if [[ -f "$C/cribelo-gate.conf" ]]; then
      limit="$(sed -n 's/^FAIL_OVER=//p' "$C/cribelo-gate.conf" | head -n 1 | tr -d '\r[:space:]')"
      limit="${limit:-30m}"
      echo "Mode cribelo Cursor $limit conservé."
    else
      local r=""
      read -r -p "  Installer le hook Cribelo pour Cursor ? [o/N] " r || true
      [[ "$r" =~ ^[oOyY] ]] || { echo "  skip  Cribelo Cursor"; return 0; }
      [[ -n "$limit" ]] || { read -r -p "  Limite de temps de relecture [30m] : " limit || true; }
    fi
  fi
  limit="${limit:-30m}"
  [[ "$limit" =~ ^([0-9]+h)?([0-9]+m)?$ && -n "$limit" ]] || { echo "  warn  limite invalide ($limit) : Cribelo Cursor sauté"; return 0; }
  if ! command -v cribelo >/dev/null 2>&1; then
    echo "  skip  Cribelo Cursor (binaire cribelo absent)"
    return 0
  fi
  install_mapped hooks/cribelo-gate.sh "$SRC/cursor/hooks/cribelo-gate.sh" "$C/hooks/cribelo-gate.sh"
  chmod +x "$C/hooks/cribelo-gate.sh"
  printf 'FAIL_OVER=%s\n' "$limit" > "$C/cribelo-gate.conf"
  echo "  write .cursor/cribelo-gate.conf (FAIL_OVER=$limit)"
  if command -v php >/dev/null 2>&1 || declare -F php >/dev/null; then
    php "$SRC/merge-hooks.php" "$C/hooks.json" "$SRC/cursor/hooks.cribelo.json"
    echo "  merge .cursor/hooks.json (hook cribelo-gate)"
  else
    echo "  warn  php introuvable : fusionner à la main $SRC/cursor/hooks.cribelo.json"
  fi
}

if (( W_CURSOR )); then
  echo
  echo "Pipeline Cursor :"
  install_cursor_tree
fi

# Codex et Mistral Vibe : arbres générés par gen-harness.py, copiés tels quels à la racine du projet.
# Fichiers gérés mis à jour (copie .bak si modifiés localement) ; stack.md et knowledge.md jamais écrasés.
install_generated_tree() {
  local h="$1" dir="$2" base="$SRC/$1" MANIFEST="$DEST/$2/.pipeline-manifest" rel src dst want have
  [[ -d "$base" ]] || { echo "warn  $base absent : lance python3 templates/pipeline/gen-harness.py"; return 0; }
  mkdir -p "$DEST/$dir"; touch "$MANIFEST"
  while IFS= read -r -d '' src; do
    rel="${src#$base/}"; dst="$DEST/$rel"; want="$(cksum < "$src" | awk '{print $1 "-" $2}')"
    case "$rel" in
      */stack.md|*/knowledge.md)
        if [[ -e "$dst" ]]; then echo "skip  $rel conservé"; else mkdir -p "$(dirname "$dst")"; cp "$src" "$dst"; echo "write $rel"; fi
        continue ;;
    esac
    if [[ -e "$dst" ]]; then
      have="$(cksum < "$dst" | awk '{print $1 "-" $2}')"
      if [[ "$have" == "$want" ]]; then echo "skip  $rel (à jour)"; continue; fi
      if [[ "$have" != "$(awk -v f="$rel" '$1 == f { print $2 }' "$MANIFEST")" ]]; then
        cp "$dst" "$dst.bak"; echo "warn  $rel modifié localement : copie dans $rel.bak"
      fi
    fi
    mkdir -p "$(dirname "$dst")"; cp "$src" "$dst"
    [[ "$rel" == *.sh ]] && chmod +x "$dst"
    awk -v f="$rel" '$1 != f' "$MANIFEST" > "$MANIFEST.tmp"; printf '%s %s\n' "$rel" "$want" >> "$MANIFEST.tmp"; mv "$MANIFEST.tmp" "$MANIFEST"
    echo "write $rel"
  done < <(find "$base" -type f -print0 | sort -z)
  local pat
  for pat in "$dir/work/" "$dir/knowledge/" "$dir/**/*.bak"; do
    if [[ -f "$DEST/.gitignore" ]] && grep -qxF -- "$pat" "$DEST/.gitignore"; then :; else printf '%s\n' "$pat" >> "$DEST/.gitignore"; echo "write .gitignore ($pat)"; fi
  done
}
if (( W_CODEX )); then
  echo
  echo "Pipeline Codex :"
  install_generated_tree codex .codex
  prefill_stack .codex
fi
if (( W_VIBE )); then
  echo
  echo "Pipeline Mistral Vibe :"
  install_generated_tree vibe .vibe
  prefill_stack .vibe
fi
if (( W_OPENCODE )); then
  echo
  echo "Pipeline OpenCode :"
  install_generated_tree opencode .opencode
  prefill_stack .opencode
fi

echo
if (( W_CLAUDE )); then
  echo "Claude Code : /stack-init, puis /backlog (facultatif) et /story <user story | ID> ou /plan-lots"
fi
if (( W_CURSOR )); then
  echo "Cursor : /stack-init, puis /backlog (facultatif) et /story <user story | ID> ou /plan-lots (fichiers dans .cursor/)"
fi
if (( W_CODEX )); then
  echo "Codex : \$stack-init, puis \$backlog (facultatif) et \$story <user story | ID> (projet à marquer de confiance pour les hooks ; pas de lots parallèles)"
fi
if (( W_VIBE )); then
  echo "Mistral Vibe : /stack-init, puis /backlog (facultatif) et /story <user story | ID> (dossier à marquer de confiance ; pas de lots parallèles)"
fi
if (( W_OPENCODE )); then
  echo "OpenCode : /stack-init, puis /backlog (facultatif) et /story <user story | ID> (pas de lots parallèles)"
fi
