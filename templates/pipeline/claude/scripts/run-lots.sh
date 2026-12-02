#!/usr/bin/env bash
# Lance des stories en parallèle, chacune dans son worktree et sa session claude -p (mode STORY_HEADLESS=1).
# Usage : run-lots.sh start <ID>...            crée worktree + branche story/<id>, lance /story <ID> en arrière-plan
#         run-lots.sh resume <ID> "<réponses>"  reprend la session (STORY_HEADLESS=1 remis)
#         run-lots.sh status [<ID>...]          état de chaque story (fichiers de .claude/work/lots/)
# À lancer depuis la racine du projet, arbre de travail propre (.claude/ et backlog.md committés).
set -euo pipefail
ROOT="$(git rev-parse --show-toplevel)"; cd "$ROOT"
LOTS="$ROOT/.claude/work/lots"; mkdir -p "$LOTS"
WT_BASE="$(dirname "$ROOT")/$(basename "$ROOT")-wt"

stack_get() { sed -n "s/^$1:[[:space:]]*//p" "$ROOT/.claude/stack.md" | head -n 1 | tr -d '\r'; }
uuid() {
  uuidgen 2>/dev/null || python3 -c 'import uuid;print(uuid.uuid4())' 2>/dev/null \
    || python -c 'import uuid;print(uuid.uuid4())' 2>/dev/null || node -e 'console.log(require("crypto").randomUUID())'
}
# Sans validation interactive possible : outils autorisés d'avance (commandes de stack.md comprises).
allowed_tools() {
  local t="Read Edit Write Glob Grep Task Bash(git add:*) Bash(git commit:*) Bash(git status:*) Bash(git diff:*) Bash(git log:*) Bash(bash .claude/scripts/*:*)" k v
  for k in TEST_CMD TEST_FILE_CMD STATIC_CMD SECURITY_CMD FORMAT_CMD SYNTAX_CMD QUALITY_CMD MUTATION_CMD; do
    v="$(stack_get "$k")"; [[ -n "$v" ]] && t+=" Bash($v:*)"
  done
  printf '%s' "$t"
}
# Lance claude en arrière-plan dans le worktree ; code de sortie dans <ID>.code
launch() {
  local id="$1" wt="$2"; shift 2
  rm -f "$LOTS/$id.code"
  ( cd "$wt" && STORY_HEADLESS=1 claude -p "$@" --permission-mode acceptEdits \
      --allowedTools "$(allowed_tools)" --output-format json >> "$LOTS/$id.out" 2>&1
    echo $? > "$LOTS/$id.code" ) &
  echo $! > "$LOTS/$id.pid"
}
field() { sed -n "s/^$2=//p" "$LOTS/$1.env" | head -n 1; }

cmd="${1:-}"; shift || true
case "$cmd" in
  start)
    [[ $# -gt 0 ]] || { echo "Usage: run-lots.sh start <ID>..." >&2; exit 1; }
    [[ -z "$(git status --porcelain)" ]] || { echo "Arbre de travail non propre : committer d'abord." >&2; exit 1; }
    for id in "$@"; do
      slug="$(printf '%s' "$id" | tr '[:upper:]' '[:lower:]')"
      wt="$WT_BASE/$slug"; branch="story/$slug"; sid="$(uuid)"
      git worktree add "$wt" -b "$branch"
      mkdir -p "$wt/.claude/work"; echo in_progress > "$wt/.claude/work/status"
      printf 'id=%s\nsession=%s\nworktree=%s\nbranch=%s\n' "$id" "$sid" "$wt" "$branch" > "$LOTS/$slug.env"
      : > "$LOTS/$slug.out"
      launch "$slug" "$wt" "/story $id" --session-id "$sid"
      echo "lancé $id : session $sid, worktree $wt"
    done
    wait ;;
  resume)
    id="${1:?ID}"; answers="${2:?réponses}"; slug="$(printf '%s' "$id" | tr '[:upper:]' '[:lower:]')"
    [[ -f "$LOTS/$slug.env" ]] || { echo "Story inconnue : $id" >&2; exit 1; }
    wt="$(field "$slug" worktree)"; sid="$(field "$slug" session)"
    [[ -f "$wt/.claude/work/questions.md" ]] && mv "$wt/.claude/work/questions.md" "$wt/.claude/work/questions.answered.$(date +%s).md"
    echo in_progress > "$wt/.claude/work/status"
    launch "$slug" "$wt" --resume "$sid" "$answers"
    echo "repris $id (STORY_HEADLESS=1)"
    wait ;;
  status)
    ids=("$@"); [[ ${#ids[@]} -gt 0 ]] || ids=($(cd "$LOTS" && ls *.env 2>/dev/null | sed 's/\.env$//'))
    for slug in "${ids[@]}"; do
      slug="$(printf '%s' "$slug" | tr '[:upper:]' '[:lower:]')"
      wt="$(field "$slug" worktree)"; st="$(cat "$wt/.claude/work/status" 2>/dev/null || echo '?')"
      code="$(cat "$LOTS/$slug.code" 2>/dev/null || echo 'en cours')"
      q=""; [[ -f "$wt/.claude/work/questions.md" ]] && q=" questions.md"
      echo "$slug | status=$st | processus=$code |$q | $wt | session=$(field "$slug" session)"
    done ;;
  *) echo "Usage: run-lots.sh start|resume|status ..." >&2; exit 1 ;;
esac
