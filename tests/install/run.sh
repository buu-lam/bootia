#!/usr/bin/env bash
# Tests de install.sh. Tout passe par --dry-run : on vérifie les commandes affichées, rien n'est lancé.
# Chaque cas : sa sortie est comparée à des motifs (grep -E) ; stdin sans terminal (comme en CI).
# Usage : tests/install/run.sh [motif de cas]     ex. tests/install/run.sh all
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(dirname "$(dirname "$HERE")")"
INSTALL="$ROOT/install.sh"
WORK="$(mktemp -d)"; trap 'rm -rf "$WORK"' EXIT
PROJ="$WORK/mon-projet"; mkdir -p "$PROJ"

pass=0; fail=0; FILTER="${1:-}"
NAME=""; ERRS=(); OUT=""; CODE=0

begin() { NAME="$1"; ERRS=(); [[ -z "$FILTER" || "$NAME" == *"$FILTER"* ]]; }
run()   { OUT="$(bash "$INSTALL" "$@" < /dev/null 2>&1)"; CODE=$?; }
expect_code() { [[ "$CODE" == "$1" ]] || ERRS+=("code de sortie $CODE, attendu $1"); }
expect()  { grep -Eq -- "$1" <<< "$OUT" || ERRS+=("absent : $1"); }
forbid()  { grep -Eq -- "$1" <<< "$OUT" && ERRS+=("interdit : $1"); return 0; }
# line <n> <motif> : la n-ième ligne de commande (« bash ... ») doit correspondre.
line()    { sed -n "${1}p" <<< "$(grep '^bash ' <<< "$OUT")" | grep -Eq -- "$2" || ERRS+=("ligne $1 ne correspond pas à : $2"); }
expect_cmds() { local n; n="$(grep -c '^bash ' <<< "$OUT")"; [[ "$n" == "$1" ]] || ERRS+=("$n commande(s) affichée(s), attendu $1"); }
end() {
  [[ -n "$NAME" ]] || return 0
  if (( ${#ERRS[@]} == 0 )); then
    pass=$((pass + 1)); printf 'ok    %s\n' "$NAME"
  else
    fail=$((fail + 1)); printf 'ÉCHEC %s\n' "$NAME"
    printf '        %s\n' "${ERRS[@]}"
    printf '        sortie :\n'; sed 's/^/          /' <<< "$OUT"
  fi
}

# Chaque bloc n'est exécuté que si le motif du cas correspond (begin renvoie non nul sinon).
begin "ai seul" && {
  run ai --dry-run "$PROJ"; expect_code 0; expect_cmds 1
  line 1 'install-ai\.sh .*mon-projet$'; forbid '--harness'
  end; }

begin "quality seul" && {
  run quality --dry-run "$PROJ"; expect_code 0; expect_cmds 1
  line 1 'install-quality\.sh .*mon-projet$'; forbid '--harness'
  end; }

begin "pipeline seul" && {
  run pipeline --dry-run --harness=cursor "$PROJ"; expect_code 0; expect_cmds 1
  line 1 'install-pipeline\.sh --harness=cursor .*mon-projet$'
  end; }

begin "all --harness=claude,cursor" && {
  run all --dry-run --harness=claude,cursor "$PROJ"; expect_code 0; expect_cmds 3
  line 1 'install-ai\.sh --harness=claude,cursor .*mon-projet$'
  line 2 'install-quality\.sh .*mon-projet$'
  line 3 'install-pipeline\.sh --harness=claude,cursor .*mon-projet$'
  forbid 'install-quality\.sh.*--harness'
  [[ -z "$(ls -A "$PROJ")" ]] || ERRS+=("dry-run a modifié le projet")
  end; }

begin "all sans harness hors terminal = claude" && {
  run all --dry-run "$PROJ"; expect_code 0; expect_cmds 3
  line 1 'install-ai\.sh --harness=claude .*mon-projet$'
  line 2 'install-quality\.sh .*mon-projet$'
  line 3 'install-pipeline\.sh --harness=claude .*mon-projet$'
  end; }

begin "quality refuse --harness" && {
  run quality --dry-run --harness=claude "$PROJ"; expect_code 1
  expect "ne s'applique pas à quality"; expect_cmds 0
  end; }

begin "options après --" && {
  run ai --dry-run "$PROJ" -- -y --stack laravel; expect_code 0
  line 1 'install-ai\.sh -y --stack laravel .*mon-projet$'
  run quality --dry-run "$PROJ" -- --check; expect_code 0
  line 1 'install-quality\.sh --check .*mon-projet$'
  run pipeline --dry-run --harness=claude "$PROJ" -- --no-cribelo; expect_code 0
  line 1 'install-pipeline\.sh --harness=claude --no-cribelo .*mon-projet$'
  end; }

begin "all refuse --" && {
  run all --dry-run "$PROJ" -- -y; expect_code 1
  expect "all ne prend pas d'options après"; expect_cmds 0
  end; }

begin "commande inconnue" && {
  run deploy --dry-run "$PROJ"; expect_code 1
  expect "commande inconnue : deploy"; expect_cmds 0
  end; }

begin "projet inexistant" && {
  run ai --dry-run "$WORK/absent"; expect_code 1
  expect "projet introuvable : .*absent"; expect_cmds 0
  end; }

begin "projet par défaut = dossier courant" && {
  OUT="$(cd "$PROJ" && bash "$INSTALL" ai --dry-run < /dev/null 2>&1)"; CODE=$?
  expect_code 0; expect_cmds 1; line 1 'install-ai\.sh .*mon-projet$'
  end; }

begin "aide sans commande" && {
  run; expect_code 0; expect "Point d'entrée"; expect "^ +ai +templates/user"; expect_cmds 0
  end; }

echo; echo "$pass ok, $fail en échec"
(( fail == 0 ))
