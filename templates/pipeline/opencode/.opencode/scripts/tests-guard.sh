#!/usr/bin/env bash
# Fige les tests écrits par le tester, puis vérifie que le dev n'y a pas touché.
# Usage : tests-guard.sh save | check
set -euo pipefail

cd "$(git rev-parse --show-toplevel)"
SUMS=".opencode/work/tests.sum"
TEST_DIR="$(sed -n 's/^TEST_DIR:[[:space:]]*//p' .opencode/stack.md | head -n 1 | tr -d '\r')"
[[ -n "$TEST_DIR" && -d "$TEST_DIR" ]] || { echo "tests-guard : TEST_DIR absent de .opencode/stack.md ou dossier introuvable" >&2; exit 1; }

snapshot() {
  local f
  while IFS= read -r -d '' f; do
    printf '%s  %s\n' "$(git hash-object -- "$f")" "$f"
  done < <(find "$TEST_DIR" -type f -print0 | sort -z)
}

case "${1:-}" in
  save)
    mkdir -p "$(dirname "$SUMS")"
    snapshot > "$SUMS"
    echo "tests-guard : $(wc -l < "$SUMS" | tr -d ' ') fichiers figés"
    ;;
  check)
    [[ -f "$SUMS" ]] || { echo "tests-guard : lancer d'abord save" >&2; exit 1; }
    if changes="$(diff <(cat "$SUMS") <(snapshot))"; then
      echo "tests-guard : tests inchangés"
    else
      echo "tests-guard : tests modifiés, ajoutés ou supprimés depuis save :" >&2
      printf '%s\n' "$changes" | sed -n 's/^[<>] [0-9a-f]*  /  /p' | sort -u >&2
      exit 1
    fi
    ;;
  *) echo "Usage : tests-guard.sh save | check" >&2; exit 1 ;;
esac
