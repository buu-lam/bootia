#!/usr/bin/env bash
# Connaissances par agent, générées depuis la source unique .opencode/knowledge.md.
#
# Usage :
#   knowledge.sh pour <agent>   régénère .opencode/knowledge/<agent>.md et l'affiche (c'est ce que lisent les agents)
#   knowledge.sh build          régénère les fichiers de tous les agents
#   knowledge.sh "<section>"... ancien mode : extrait des sections ; "Pièges:dev" filtre par préfixe [dev]
#
# Destinataires d'une entrée « - … » :
#   1. son étiquette en tête si elle en a une : `- [pour: dev, tester] …` ;
#      anciennes étiquettes : [dev] = dev, senior-dev ; [test] = tester, reviewer ;
#   2. sinon la ligne `<!-- pour : … -->` placée sous le titre de sa section ;
#   3. sinon la table par défaut ci-dessous (anciens knowledge.md sans ces lignes).
# Les fichiers générés ne s'éditent pas à la main : seule la source compte.
set -euo pipefail
ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
F="$ROOT/.opencode/knowledge.md"
OUT="$ROOT/.opencode/knowledge"
AGENTS="planner tester dev senior-dev reviewer"

default_for() {
  case "$1" in
    "Carte du code")              echo "planner, dev, senior-dev" ;;
    "Patterns à réutiliser")      echo "dev, senior-dev, reviewer" ;;
    "Pièges")                     echo "dev, senior-dev, tester, reviewer" ;;
    "Règles issues des reviews")  echo "reviewer, dev, senior-dev" ;;
    "Décisions métier")           echo "planner, tester, reviewer" ;;
    *)                            echo "planner, tester, dev, senior-dev, reviewer" ;;
  esac
}

# Écrit sur la sortie standard la vue d'un agent : ses sections, avec seulement ses entrées.
render() {
  local agent="$1"
  echo "# Connaissances pour \`$agent\`"
  echo
  echo "Fichier généré depuis .opencode/knowledge.md par knowledge.sh : ne pas modifier, corriger la source."
  [[ -f "$F" ]] || { echo; echo "(pas encore de connaissances)"; return; }
  local defaults="" s
  for s in "Carte du code" "Patterns à réutiliser" "Pièges" "Règles issues des reviews" "Décisions métier"; do
    defaults+="$s=$(default_for "$s")"$'\n'
  done
  tr -d '\r' < "$F" | awk -v agent="$agent" -v defaults="$defaults" -v alldef="$(default_for '')" '
    function has(list, a,   n, i, p) { n = split(list, p, /[ ,]+/); for (i = 1; i <= n; i++) if (p[i] == a) return 1; return 0 }
    function flush() { if (title != "" && (body != "" || has(aud, agent))) { printf "\n## %s\n\n", title; printf "%s", (body == "" ? "(rien pour l\047instant)\n" : body) } }
    BEGIN { n = split(defaults, d, "\n"); for (i = 1; i <= n; i++) { k = d[i]; sub(/=.*/, "", k); v = d[i]; sub(/^[^=]*=/, "", v); def[k] = v } }
    /^## / { flush(); title = $0; sub(/^## /, "", title); sub(/[ \t]+$/, "", title); body = ""; aud = (title in def) ? def[title] : alldef; next }
    title != "" && /^<!-- *pour *:/ { aud = $0; sub(/^<!-- *pour *: */, "", aud); sub(/ *-->.*$/, "", aud); next }
    title != "" && /^- / {
      line = $0; who = aud
      if (match(line, /^- \[pour *: *[^]]*\] */)) { tag = substr(line, 1, RLENGTH); line = "- " substr(line, RLENGTH + 1); sub(/^- \[pour *: */, "", tag); sub(/\].*$/, "", tag); who = tag }
      else if (line ~ /^- \[dev\]/)  who = "dev, senior-dev"
      else if (line ~ /^- \[test\]/) who = "tester, reviewer"
      if (has(who, agent)) body = body line "\n"
    }
    END { flush() }'
}

build_one() {
  local agent="$1"
  mkdir -p "$OUT"
  render "$agent" > "$OUT/$agent.md.tmp" && mv "$OUT/$agent.md.tmp" "$OUT/$agent.md"
}

case "${1:-}" in
  pour)
    [[ -n "${2:-}" ]] || { echo "usage : knowledge.sh pour <agent>" >&2; exit 2; }
    build_one "$2"; cat "$OUT/$2.md"; exit 0 ;;
  build)
    for a in $AGENTS; do build_one "$a"; done
    echo "Généré : $(for a in $AGENTS; do printf '.opencode/knowledge/%s.md ' "$a"; done)"; exit 0 ;;
esac

# Ancien mode : extraction de sections (gardé pour review.sh et les anciens agents).
[[ -f "$F" ]] || { echo "(pas de .opencode/knowledge.md)"; exit 0; }
for arg in "$@"; do
  name="${arg%%:*}"; tag=""; [[ "$arg" == *:* ]] && tag="${arg#*:}"
  echo "## $name${tag:+ [$tag]}"
  out="$(tr -d '\r' < "$F" | awk -v s="## $name" -v tag="$tag" '
    /^## / { h = $0; sub(/[ \t]+$/, "", h); inside = (h == s); if (inside) found = 1; next }
    inside && /^- / { if (tag == "" || index($0, "- [" tag "]") == 1) body = body $0 "\n" }
    END { print (found ? "FOUND" : "MISSING"); printf "%s", body }')"
  if [[ "${out%%$'\n'*}" == MISSING ]]; then
    echo "AVERTISSEMENT : section « $name » introuvable dans .opencode/knowledge.md (titre modifié ?)" | tee /dev/stderr
    echo
    continue
  fi
  body="${out#*$'\n'}"; [[ "$out" == *$'\n'* ]] || body=""
  printf '%s\n\n' "${body:-(vide)}"
done
