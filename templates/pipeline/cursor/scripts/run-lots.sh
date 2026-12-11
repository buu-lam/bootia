#!/usr/bin/env bash
# Lance des stories en parallèle, chacune dans son worktree et une session Cursor (mode STORY_HEADLESS=1).
# Usage : run-lots.sh start <ID>...            crée worktree + branche story/<id>, lance /story <ID> en arrière-plan
#         run-lots.sh resume <ID> "<réponses>"  reprend la session (STORY_HEADLESS=1 remis)
#         run-lots.sh status [<ID>...]          état de chaque story (fichiers de .cursor/work/lots/)
# À lancer depuis la racine du projet, arbre de travail propre (.cursor/ et backlog.md committés).
# CLI : `agent` ou `cursor-agent` (--print --trust --force). La session est lue dans la sortie JSON.
set -euo pipefail
ROOT="$(git rev-parse --show-toplevel)"; cd "$ROOT"
LOTS="$ROOT/.cursor/work/lots"; mkdir -p "$LOTS"
WT_BASE="$(dirname "$ROOT")/$(basename "$ROOT")-wt"

agent_bin() {
  if command -v agent >/dev/null 2>&1; then printf '%s' agent
  elif command -v cursor-agent >/dev/null 2>&1; then printf '%s' cursor-agent
  else return 1
  fi
}
field() { sed -n "s/^$2=//p" "$LOTS/$1.env" | head -n 1; }
remember_session() {
  local id="$1" sid
  sid="$(sed -n 's/.*"session_id"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "$LOTS/$id.out" | head -n 1)"
  [[ -n "$sid" ]] || return 0
  awk -v s="$sid" '{ if ($0 ~ /^session=/) print "session=" s; else print }' "$LOTS/$id.env" > "$LOTS/$id.env.tmp"
  mv "$LOTS/$id.env.tmp" "$LOTS/$id.env"
}
# Lance l'agent en arrière-plan dans le worktree ; code de sortie dans <ID>.code
launch() {
  local id="$1" wt="$2"; shift 2
  local bin
  bin="$(agent_bin)" || { echo "manque la CLI Cursor (agent ou cursor-agent)" >&2; echo 127 > "$LOTS/$id.code"; return 1; }
  rm -f "$LOTS/$id.code"
  ( cd "$wt" || exit 127
    STORY_HEADLESS=1 "$bin" --print --trust --force --output-format json "$@" >> "$LOTS/$id.out" 2>&1
    echo $? > "$LOTS/$id.code"
    remember_session "$id" ) &
  echo $! > "$LOTS/$id.pid"
}

cmd="${1:-}"; shift || true
case "$cmd" in
  start)
    [[ $# -gt 0 ]] || { echo "Usage: run-lots.sh start <ID>..." >&2; exit 1; }
    [[ -z "$(git status --porcelain)" ]] || { echo "Arbre de travail non propre : committer d'abord." >&2; exit 1; }
    agent_bin >/dev/null || { echo "manque la CLI Cursor (agent ou cursor-agent)" >&2; exit 1; }
    for id in "$@"; do
      slug="$(printf '%s' "$id" | tr '[:upper:]' '[:lower:]')"
      wt="$WT_BASE/$slug"; branch="story/$slug"
      git worktree add "$wt" -b "$branch"
      mkdir -p "$wt/.cursor/work"; echo in_progress > "$wt/.cursor/work/status"
      printf 'id=%s\nsession=\nworktree=%s\nbranch=%s\n' "$id" "$wt" "$branch" > "$LOTS/$slug.env"
      : > "$LOTS/$slug.out"
      launch "$slug" "$wt" "/story $id"
      echo "lancé $id : worktree $wt (session lue à la fin du premier tour)"
    done
    wait ;;
  resume)
    id="${1:?ID}"; answers="${2:?réponses}"; slug="$(printf '%s' "$id" | tr '[:upper:]' '[:lower:]')"
    [[ -f "$LOTS/$slug.env" ]] || { echo "Story inconnue : $id" >&2; exit 1; }
    wt="$(field "$slug" worktree)"; sid="$(field "$slug" session)"
    [[ -n "$sid" ]] || { echo "Pas de session pour $id : le premier tour n'a pas encore écrit session_id." >&2; exit 1; }
    [[ -f "$wt/.cursor/work/questions.md" ]] && mv "$wt/.cursor/work/questions.md" "$wt/.cursor/work/questions.answered.$(date +%s).md"
    echo in_progress > "$wt/.cursor/work/status"
    launch "$slug" "$wt" --resume "$sid" "$answers"
    echo "repris $id (STORY_HEADLESS=1)"
    wait ;;
  status)
    ids=("$@"); [[ ${#ids[@]} -gt 0 ]] || ids=($(cd "$LOTS" && ls *.env 2>/dev/null | sed 's/\.env$//'))
    for slug in "${ids[@]}"; do
      slug="$(printf '%s' "$slug" | tr '[:upper:]' '[:lower:]')"
      [[ -f "$LOTS/$slug.env" ]] || { echo "$slug | inconnu"; continue; }
      wt="$(field "$slug" worktree)"; st="$(cat "$wt/.cursor/work/status" 2>/dev/null || echo '?')"
      code="$(cat "$LOTS/$slug.code" 2>/dev/null || echo 'en cours')"
      q=""; [[ -f "$wt/.cursor/work/questions.md" ]] && q=" questions.md"
      echo "$slug | status=$st | processus=$code |$q | $wt | session=$(field "$slug" session)"
    done ;;
  *) echo "Usage: run-lots.sh start|resume|status ..." >&2; exit 1 ;;
esac
