#!/usr/bin/env bash
# Tests de validate-harness.py et de gen-harness.py --check.
# Chaque cas copie une variante saine (codex/, vibe/ ou opencode/) dans un dossier temporaire, la casse
# volontairement, et vérifie que le validateur sort en 1 avec le motif attendu. Les cas sains doivent passer.
# Les cas --check travaillent sur une copie du pipeline : le dépôt n'est jamais modifié.
# Usage : tests/validate/run.sh [motif de cas]     ex. tests/validate/run.sh codex
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PIPE="$(cd "$HERE/../.." && pwd)"
FILTER="${1:-}"

# Python 3.11+ : `python3` peut être un alias Windows qui ne lance rien, on essaie les deux.
PY=""
for c in python3 python; do
  if "$c" -c 'import sys; sys.exit(0 if sys.version_info >= (3, 11) else 1)' >/dev/null 2>&1; then PY="$c"; break; fi
done
[[ -n "$PY" ]] || { echo "Python 3.11+ introuvable (python3 ou python)." >&2; exit 2; }

WORK="$(mktemp -d)"; trap 'rm -rf "$WORK"' EXIT
pass=0; fail=0

# judge <nom> <code attendu> <motif ou -> <code obtenu> <sortie>
judge() {
  local name="$1" want_code="$2" motif="$3" code="$4" out="$5" why=""
  [[ "$code" == "$want_code" ]] || why="code de sortie $code, attendu $want_code"
  if [[ -z "$why" && "$motif" != "-" ]]; then
    grep -Fq -- "$motif" "$out" || why="sortie sans « $motif »"
  fi
  if [[ -z "$why" ]]; then
    pass=$((pass + 1)); echo "PASS  $name"
  else
    fail=$((fail + 1)); echo "FAIL  $name : $why"; sed 's/^/        /' "$out"
  fi
}

# case <nom> <variante> <motif attendu ou -> <fonction de casse ou ->
# Un motif « - » = cas sain : le validateur doit sortir en 0.
case_run() {
  local name="$1" variant="$2" motif="$3" mutate="$4"
  [[ -z "$FILTER" || "$name" == *"$FILTER"* ]] || return 0
  local dir="$WORK/$name/$variant" out="$WORK/$name.txt" code=0
  mkdir -p "$WORK/$name" && cp -r "$PIPE/$variant" "$dir"
  [[ "$mutate" == "-" ]] || "$mutate" "$dir"
  "$PY" "$PIPE/validate-harness.py" "$dir" > "$out" 2>&1 || code=$?
  if [[ "$motif" == "-" ]]; then judge "$name" 0 - "$code" "$out"; else judge "$name" 1 "$motif" "$code" "$out"; fi
}

# drift <nom> <code attendu> <motif ou -> <fonction de casse ou ->
drift_run() {
  local name="$1" want_code="$2" motif="$3" mutate="$4"
  [[ -z "$FILTER" || "$name" == *"$FILTER"* ]] || return 0
  local dir="$WORK/$name/pipeline" out="$WORK/$name.txt" code=0
  mkdir -p "$dir"
  cp -r "$PIPE/gen-harness.py" "$PIPE/claude" "$PIPE/codex" "$PIPE/vibe" "$PIPE/opencode" "$dir/"
  [[ "$mutate" == "-" ]] || "$mutate" "$dir"
  "$PY" "$dir/gen-harness.py" --check > "$out" 2>&1 || code=$?
  judge "$name" "$want_code" "$motif" "$code" "$out"
}

# ---- fonctions de casse : $1 = dossier de la variante copiée ----
m_agent_supprime()    { rm "$1/.codex/agents/tester.toml"; }
m_toml_invalide()     { printf 'fin = [\n' >> "$1/.codex/agents/planner.toml"; }
m_claude_oublie()     { printf '\n# ancien chemin : .claude/scripts/review.sh\n' >> "$1/.codex/scripts/review.sh"; }
m_hook_absent()       { sed -i 's#hooks/block-dangerous.sh#hooks/absent.sh#' "$1/.codex/hooks.json"; }
m_name_faux()         { sed -i 's/^name = "planner"/name = "plannr"/' "$1/.codex/agents/planner.toml"; }
m_arguments_oublie()  { printf '\nTexte : $ARGUMENTS\n' >> "$1/.agents/skills/story/SKILL.md"; }
m_bash_syntaxe()      { printf 'if true; then\n' >> "$1/.codex/scripts/review.sh"; }
m_vibe_type_inconnu() { sed -i 's/^type = "pre_tool"/type = "pre_run"/' "$1/.vibe/hooks.toml"; }
m_vibe_hook_absent()  { sed -i 's#guard-bash.sh#absent.sh#' "$1/.vibe/hooks.toml"; }
m_opencode_steps()    { sed -i 's/^steps: .*/steps: quarante/' "$1/.opencode/agents/planner.md"; }
m_opencode_sans_mode(){ sed -i '/^mode: subagent$/d' "$1/.opencode/agents/planner.md"; }
m_opencode_modele()   { sed -i 's#^model: anthropic/claude-opus-5-5#model: claude-opus-5-5#' "$1/.opencode/agents/planner.md"; }
m_drift_modifie()     { printf '\n<!-- retouche à la main -->\n' >> "$1/codex/.codex/knowledge.md"; }
m_drift_manque()      { rm "$1/codex/.codex/agents/dev.toml"; }
m_drift_en_trop()     { printf 'x\n' > "$1/vibe/.vibe/agents/extra.toml"; }

echo "== validate-harness.py : variantes saines"
case_run sain-codex    codex    -                 -
case_run sain-vibe     vibe     -                 -
case_run sain-opencode opencode -                 -

echo "== validate-harness.py : variantes cassées (chaque cas doit être détecté)"
case_run agent-supprime        codex    "agent manquant : tester"                    m_agent_supprime
case_run toml-invalide         codex    "TOML invalide"                              m_toml_invalide
case_run claude-oublie         codex    "reste de la source : « .claude/ »"          m_claude_oublie
case_run hook-absent           codex    "fichier cité introuvable : .codex/hooks/absent.sh" m_hook_absent
case_run name-faux             codex    "ne correspond pas au fichier (planner)"     m_name_faux
case_run arguments-oublies     codex    "reste de la source : « \$ARGUMENTS »"       m_arguments_oublie
case_run bash-syntaxe          codex    "bash -n échoue"                             m_bash_syntaxe
case_run vibe-type-inconnu     vibe     "type « pre_run »"                           m_vibe_type_inconnu
case_run vibe-hook-absent      vibe     "fichier cité introuvable : .vibe/hooks/absent.sh" m_vibe_hook_absent
case_run opencode-steps        opencode "steps = « quarante »"                       m_opencode_steps
case_run opencode-sans-mode    opencode "mode absent"                                m_opencode_sans_mode
case_run opencode-modele-nu    opencode "model = « claude-opus-5-5 »"                m_opencode_modele

echo "== gen-harness.py --check"
drift_run check-sain          0 "à jour"                                              -
drift_run check-modifie       1 "codex/.codex/knowledge.md : diffère"                 m_drift_modifie
drift_run check-manque        1 "codex/.codex/agents/dev.toml : manque"               m_drift_manque
drift_run check-en-trop       1 "vibe/.vibe/agents/extra.toml : en trop"              m_drift_en_trop

echo
echo "Résultat : $pass réussi(s), $fail échoué(s)"
[[ $fail -eq 0 ]]
