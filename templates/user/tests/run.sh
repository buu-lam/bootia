#!/usr/bin/env bash
# Tests de install-ai.sh : chaque dossier de cases/ est un faux projet (fichiers éventuels déjà présents),
# `args` contient les arguments de l'installeur, `expect` ce qui doit être vrai après l'exécution (stdin sans terminal) :
#   + chemin        le fichier ou dossier doit exister      - chemin   il ne doit pas exister
#   = chemin motif  le fichier contient le motif (grep -E)  ~ motif    la sortie de l'installeur contient le motif
#   ? N             code de sortie attendu (0 par défaut)
# Un fichier `runs` (optionnel) donne le nombre de lancements successifs de l'installeur (1 par défaut).
# Usage : tests/run.sh [motif de case]     ex. tests/run.sh vibe
# Sortie complète de chaque case dans tests/out/<case>.txt.
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SCRIPT="$(dirname "$HERE")/install-ai.sh"
mkdir -p "$HERE/out"
WORK="$(mktemp -d)"; trap 'rm -rf "$WORK"' EXIT

pass=0; fail=0
for c in "$HERE"/cases/*/; do
  name="$(basename "$c")"
  [[ -z "${1:-}" || "$name" == *"$1"* ]] || continue
  proj="$WORK/$name"; mkdir -p "$proj"; cp -r "$c". "$proj"; rm -f "$proj/expect" "$proj/args" "$proj/runs"
  out="$HERE/out/$name.txt"
  # shellcheck disable=SC2046
  runs=1; [[ -f "$c/runs" ]] && runs="$(tr -d '\r\n ' < "$c/runs")"
  : > "$out"
  for ((i = 0; i < runs; i++)); do
    bash "$SCRIPT" --no-stack -y $(tr -d '\r' < "$c/args") "$proj" < /dev/null >> "$out" 2>&1; code=$?
  done
  want_code=0; errs=()
  while IFS= read -r line; do
    line="${line%$'\r'}"
    case "$line" in
      "+ "*) [[ -e "$proj/${line#+ }" ]] || errs+=("absent  : ${line#+ }") ;;
      "- "*) [[ ! -e "$proj/${line#- }" ]] || errs+=("présent : ${line#- }") ;;
      "= "*) rest="${line#= }"; grep -Eq -- "${rest#* }" "$proj/${rest%% *}" 2>/dev/null || errs+=("contenu : ${rest%% *} ne contient pas ${rest#* }") ;;
      "~ "*) grep -Eq -- "${line#\~ }" "$out" || errs+=("sortie absente : ${line#\~ }") ;;
      "? "*) want_code="${line#? }" ;;
    esac
  done < "$c/expect"
  [[ "$code" == "$want_code" ]] || errs+=("code de sortie $code, attendu $want_code")
  desc="$(sed -n '1s/^# //p' "$c/expect")"
  if (( ${#errs[@]} == 0 )); then
    pass=$((pass + 1)); printf 'ok    %s  %s\n' "$name" "$desc"
  else
    fail=$((fail + 1)); printf 'ÉCHEC %s  %s\n' "$name" "$desc"
    printf '        %s\n' "${errs[@]}"; printf '        sortie : tests/out/%s.txt\n' "$name"
  fi
done
echo; echo "$pass ok, $fail en échec"
(( fail == 0 ))
