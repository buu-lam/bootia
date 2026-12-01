#!/usr/bin/env bash
# Extrait des sections de .claude/knowledge.md, pour qu'un agent ne lise que ce qui le concerne.
# Usage : knowledge.sh "<section>"... ; "Pièges:dev" ou "Pièges:test" filtre les entrées par préfixe.
# Exemple : knowledge.sh "Carte du code" "Pièges:dev"
# Seules les lignes « - … » sont des entrées. Un titre introuvable est signalé (sortie et stderr), sans faire échouer l'appelant.
set -euo pipefail
F="${CLAUDE_PROJECT_DIR:-$(pwd)}/.claude/knowledge.md"
[[ -f "$F" ]] || { echo "(pas de .claude/knowledge.md)"; exit 0; }
for arg in "$@"; do
  name="${arg%%:*}"; tag=""; [[ "$arg" == *:* ]] && tag="${arg#*:}"
  echo "## $name${tag:+ [$tag]}"
  # Titres comparés sans espaces de fin ; la première ligne de sortie dit si le titre a été trouvé.
  out="$(tr -d '\r' < "$F" | awk -v s="## $name" -v tag="$tag" '
    /^## / { h = $0; sub(/[ \t]+$/, "", h); inside = (h == s); if (inside) found = 1; next }
    inside && /^- / { if (tag == "" || index($0, "- [" tag "]") == 1) body = body $0 "\n" }
    END { print (found ? "FOUND" : "MISSING"); printf "%s", body }')"
  if [[ "${out%%$'\n'*}" == MISSING ]]; then
    echo "AVERTISSEMENT : section « $name » introuvable dans .claude/knowledge.md (titre modifié ?)" | tee /dev/stderr
    echo
    continue
  fi
  body="${out#*$'\n'}"; [[ "$out" == *$'\n'* ]] || body=""
  printf '%s\n\n' "${body:-(vide)}"
done
