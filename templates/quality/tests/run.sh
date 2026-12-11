#!/usr/bin/env bash
# Tests de détection de install-quality.sh : chaque dossier de cases/ est un faux projet
# (composer.json, éventuel composer.lock, fichiers de config) et son fichier expect liste ce qui doit
# apparaître (+) ou non (-) dans la sortie de « install-quality.sh --plan ». Rien n'est installé.
# Usage : tests/run.sh [motif de case]     ex. tests/run.sh symfony
# Sortie complète de chaque case dans tests/out/<case>.txt. Besoin de php dans le PATH (pas de composer).
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SCRIPT="$(dirname "$HERE")/install-quality.sh"
PHP="$(command -v php || command -v php.bat || true)"
[[ -n "$PHP" ]] || { echo "php introuvable dans le PATH" >&2; exit 2; }
mkdir -p "$HERE/out"
WORK="$(mktemp -d)"; trap 'rm -rf "$WORK"' EXIT

# PATH maîtrisé : faux composer, php réel, outils système ; cribelo seulement si la case le demande.
mkdir -p "$WORK/bin" "$WORK/bin-cribelo"
cp "$HERE/bin/composer" "$WORK/bin/"; cp "$HERE/bin/cribelo" "$WORK/bin-cribelo/"
ln -s "$PHP" "$WORK/bin/php" 2>/dev/null || printf '#!/usr/bin/env bash\nexec "%s" "$@"\n' "$PHP" > "$WORK/bin/php"
chmod +x "$WORK/bin/"* "$WORK/bin-cribelo/"*
SYS="$(dirname "$(command -v bash)"):/usr/bin:/bin"

pass=0; fail=0
for c in "$HERE"/cases/*/; do
  name="$(basename "$c")"
  [[ -z "${1:-}" || "$name" == *"$1"* ]] || continue
  proj="$WORK/$name"; cp -r "$c" "$proj"
  path="$WORK/bin:$SYS"; [[ -f "$proj/with-cribelo" ]] && path="$WORK/bin-cribelo:$path"
  out="$HERE/out/$name.txt"
  PATH="$path" bash "$SCRIPT" --plan "$proj" < /dev/null > "$out" 2>&1
  errs=()
  while IFS= read -r line; do
    line="${line%$'\r'}"
    case "$line" in
      "+ "*) grep -Eq -- "${line#+ }" "$out" || errs+=("absent  : ${line#+ }") ;;
      "- "*) grep -Eq -- "${line#- }" "$out" && errs+=("présent : ${line#- }") ;;
    esac
  done < "$c/expect"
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
