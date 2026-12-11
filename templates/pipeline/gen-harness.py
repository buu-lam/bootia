#!/usr/bin/env python3
"""Génère les variantes Codex et Mistral Vibe du pipeline à partir de claude/ (la source).

Usage : python3 templates/pipeline/gen-harness.py
Relance-le après chaque modification de claude/ : codex/, vibe/ et opencode/ sont écrasés.
Ne modifie pas codex/, vibe/ ni opencode/ à la main.

python3 templates/pipeline/gen-harness.py --check
    Régénère dans un dossier temporaire et compare avec codex/, vibe/ et opencode/.
    Liste les fichiers qui diffèrent, manquent ou sont en trop, puis sort en 1.
    Ne touche à aucun fichier du dépôt.
"""
import os, re, shutil, stat, subprocess, sys, tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent
SRC = ROOT / "claude"
AGENTS = ["planner", "tester", "dev", "senior-dev", "reviewer", "backlog", "knowledge"]
SKILLS = ["stack-init", "story", "backlog"]  # /plan-lots (lots parallèles) n'est pas porté
INJECTED = ["planner", "tester", "dev", "senior-dev", "reviewer"]

H = {
    "opencode": dict(dir=".opencode", skills=".opencode/commands", label="OpenCode", call="/"),
    "codex": dict(dir=".codex", skills=".agents/skills", label="Codex", call="$"),
    "vibe":  dict(dir=".vibe",  skills=".vibe/skills",   label="Mistral Vibe", call="/"),
}

def rd(p): return Path(p).read_text(encoding="utf-8")
def wr(p, s, exe=False):
    p = Path(p); p.parent.mkdir(parents=True, exist_ok=True)
    p.write_text(s, encoding="utf-8", newline="\n")
    if exe: p.chmod(p.stat().st_mode | stat.S_IXUSR | stat.S_IXGRP | stat.S_IXOTH)

def split_fm(s):
    m = re.match(r"^---\n(.*?)\n---\n", s, re.S)
    fm = {}
    for line in m.group(1).splitlines():
        mm = re.match(r"^([A-Za-z-]+):\s*(.*)$", line)
        if mm and not line.startswith(" "): fm[mm.group(1)] = mm.group(2).strip().strip('"')
    return fm, s[m.end():]

def must(s, old, new, h, where):
    if old not in s: raise SystemExit(f"[{h}] motif introuvable dans {where} : {old[:60]!r}")
    return s.replace(old, new)

def common(s, h):
    c = H[h]
    s = s.replace(".claude/", c["dir"] + "/").replace("`.claude`", "`" + c["dir"] + "`").replace(" .claude\n", " " + c["dir"] + "\n")
    s = s.replace("${CLAUDE_PROJECT_DIR:-$(pwd)}", "$(git rev-parse --show-toplevel 2>/dev/null || pwd)")
    s = s.replace("$CLAUDE_PROJECT_DIR", "$(git rev-parse --show-toplevel 2>/dev/null || pwd)")
    # pas de répartition de modèles imposée : chacun choisit dans l'en-tête des agents
    s = s.replace("Le `dev` tourne sur Haiku :", "Le `dev` peut tourner sur un modèle rapide et peu cher :")
    s = s.replace("pour un `dev` sur Haiku", "pour un `dev` sur un modèle rapide")
    s = s.replace("Le `dev` (Haiku) a échoué", "Le `dev` a échoué").replace("le dev (Haiku) a échoué", "le dev a échoué")
    s = s.replace("':(exclude).claude'", "':(exclude)" + c["dir"] + "'")
    s = s.replace("**Niveau 1, `senior-dev` (Sonnet).**", "**Niveau 1, `senior-dev`.**")
    s = s.replace("**Niveau 2, `planner` (Opus).**", "**Niveau 2, `planner`.**")
    # pas de guard-path : seule l'empreinte des tests protège
    s = s.replace("Un hook bloque ces écritures, et l'orchestrateur vérifie par empreinte après chaque tour.",
                  "Rien ne bloque ces écritures : l'orchestrateur vérifie par empreinte après chaque tour et annule toute modification.")
    s = s.replace(" (un hook bloque les écritures hors du dossier de tests)", " (rien ne le bloque techniquement : respecte-le)")
    # mode de review local
    s = s.replace("## Mode `claude`", "## Mode `" + h + "`")
    s = s.replace("`REVIEW_MODE` : `openrouter` ou `claude`.", "`REVIEW_MODE` : `openrouter` ou `" + h + "`.")
    s = s.replace("Ne demande pas le passage de `REVIEW_MODE` à `claude`", "Ne demande pas le passage de `REVIEW_MODE` à `" + h + "`")
    s = s.replace("demande « Prendre Claude par défaut pour la review ? ». Sur un oui, passe `REVIEW_MODE` à `claude`",
                  "demande « Prendre le reviewer " + c["label"] + " par défaut pour la review ? ». Sur un oui, passe `REVIEW_MODE` à `" + h + "`")
    s = s.replace("Prendre Claude par défaut pour la review ? 1. Oui, Claude (moins de diversité",
                  "Prendre le reviewer " + c["label"] + " par défaut pour la review ? 1. Oui, " + c["label"] + " (moins de diversité")
    s = s.replace("Réponse 1 : `REVIEW_MODE: claude`.", "Réponse 1 : `REVIEW_MODE: " + h + "`.")
    # commandes devenues skills
    if c["call"] != "/":
        for k in ["stack-init", "story", "backlog", "plan-lots"]:
            s = s.replace("`/" + k, "`" + c["call"] + k).replace(" /" + k + "\n", " " + c["call"] + k + "\n")
    return s

def agent_body(a, h):
    fm, body = split_fm(rd(SRC / "agents" / f"{a}.md"))
    body = common(body, h)
    if "'''" in body: raise SystemExit(f"''' dans {a}.md : incompatible avec une chaîne TOML littérale")
    return fm, body

def toml_str(s): return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'

HEADER = "# Généré par templates/pipeline/gen-harness.py depuis claude/ : ne pas modifier à la main.\n"

def gen_codex():
    out = ROOT / "codex"; shutil.rmtree(out, ignore_errors=True)
    d = out / ".codex"
    for a in AGENTS:
        fm, body = agent_body(a, "codex")
        effort = fm.get("effort", "medium")
        t = HEADER
        t += f"name = {toml_str(a)}\ndescription = {toml_str(common(fm['description'], 'codex'))}\n"
        t += "# model = \"...\"  # choisis ici un modèle moins cher pour tester/dev, plus fort pour planner/reviewer ; sinon celui de la session\n"
        t += f"model_reasoning_effort = {toml_str(effort)}\n"
        if a == "reviewer":
            t += "# Lecture seule par consigne seulement : Codex ne permet pas de restreindre le bac à sable d'un sous-agent.\n"
        t += "developer_instructions = '''\n" + body.strip("\n") + "\n'''\n"
        wr(d / "agents" / f"{a}.toml", t)
    for k in SKILLS:
        fm, body = split_fm(rd(SRC / "commands" / f"{k}.md"))
        body = common(body, "codex")
        body = body.replace("$ARGUMENTS", "le texte qui accompagne `$" + k + "`")
        body = orchestrator_intro(body, "codex")
        desc = common(fm["description"], "codex")
        wr(out / ".agents" / "skills" / k / "SKILL.md",
           f"---\nname: {k}\ndescription: {desc}\n---\n" + body)
    scripts(d, "codex")
    wr(d / "hooks" / "block-dangerous.sh", common(rd(SRC / "hooks/block-dangerous.sh"), "codex"), True)
    wr(d / "hooks" / "knowledge-inject.sh", INJECT % dict(dir=".codex", field="agent_type", out=OUT_CODEX), True)
    top = '"$(git rev-parse --show-toplevel)/.codex/hooks/%s"'
    wr(d / "hooks.json", """{
  "description": "Pipeline bootia (généré par gen-harness.py)",
  "hooks": {
    "PreToolUse": [
      { "matcher": "Bash", "hooks": [ { "type": "command", "command": "bash %s", "timeout": 30 } ] }
    ],
    "SubagentStart": [
      { "matcher": "%s", "hooks": [ { "type": "command", "command": "bash %s", "timeout": 30 } ] }
    ]
  }
}
""" % ((top % "block-dangerous.sh").replace('"', '\\"'), "|".join(INJECTED), (top % "knowledge-inject.sh").replace('"', '\\"')))

def gen_vibe():
    out = ROOT / "vibe"; shutil.rmtree(out, ignore_errors=True)
    d = out / ".vibe"
    for a in AGENTS:
        fm, body = agent_body(a, "vibe")
        wr(d / "prompts" / f"{a}.md", body.lstrip("\n"))
        t = HEADER + 'agent_type = "subagent"\n'
        t += f"display_name = {toml_str(a)}\ndescription = {toml_str(common(fm['description'], 'vibe'))}\n"
        t += f"system_prompt_id = {toml_str(a)}\n"
        t += "# active_model = \"...\"  # choisis ici un modèle moins cher pour tester/dev, plus fort pour planner/reviewer ; sinon celui de la session\n"
        if a == "reviewer":
            t += '\n[tools.write_file]\npermission = "never"\n\n[tools.edit]\npermission = "never"\n'
        wr(d / "agents" / f"{a}.toml", t)
    for k in SKILLS:
        fm, body = split_fm(rd(SRC / "commands" / f"{k}.md"))
        body = common(body, "vibe")
        body = body.replace("$ARGUMENTS", "le texte qui accompagne `/" + k + "`")
        body = orchestrator_intro(body, "vibe")
        desc = common(fm["description"], "vibe")
        wr(d / "skills" / k / "SKILL.md",
           f"---\nname: {k}\ndescription: {desc}\nuser-invocable: true\ndisable-model-invocation: true\n---\n" + body)
    scripts(d, "vibe")
    wr(d / "hooks" / "block-dangerous.sh", common(rd(SRC / "hooks/block-dangerous.sh"), "vibe"), True)
    wr(d / "hooks" / "guard-bash.sh", VIBE_GUARD, True)
    wr(d / "hooks" / "knowledge-inject.sh", INJECT % dict(dir=".vibe", field="agent_name", out=OUT_VIBE), True)
    wr(d / "hooks.toml", HEADER + """
[[hooks]]
name = "block-dangerous"
type = "pre_tool"
match = "re:bash|process_start"
command = "bash .vibe/hooks/guard-bash.sh"
description = "Refuse les commandes destructrices (git push, reset --hard, rm -r…)."

[[hooks]]
name = "knowledge-inject"
type = "pre_agent"
command = "bash .vibe/hooks/knowledge-inject.sh"
description = "Injecte à chaque sous-agent du pipeline ses connaissances du projet."
""")

def orchestrator_intro(body, h):
    old = "Tu es l'orchestrateur. Tu ne codes jamais"
    if old in body:
        body = body.replace(old, "Tu es l'orchestrateur. Délègue aux sous-agents du projet en les nommant (`planner`, `tester`, `dev`, `senior-dev`, `reviewer`, `knowledge`) : ce sont les fichiers de `"
                            + H[h]["dir"] + "/agents/`. Tu ne codes jamais", 1)
    return body

def scripts(d, h):
    for s in ["review.sh", "tests-guard.sh", "knowledge.sh", "stack-detect.sh"]:
        wr(d / "scripts" / s, common(rd(SRC / "scripts" / s), h), True)
    for f in ["stack.md", "knowledge.md"]:
        wr(d / f, common(rd(SRC / f), h))

INJECT = r'''#!/usr/bin/env bash
# Généré par gen-harness.py. Injecte au démarrage d'un sous-agent du pipeline ses connaissances du projet,
# extraites par knowledge.sh. Ne bloque jamais : sans injection, l'agent lance le script lui-même.
set -uo pipefail
INPUT="$(cat)"
ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
AGENT="$(printf '%%s' "$INPUT" | sed -n 's/.*"%(field)s"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -n 1)"
AGENT="${AGENT##*:}"
case "$AGENT" in planner|tester|dev|senior-dev|reviewer) ;; *) exit 0 ;; esac
TEXT="$(bash "$ROOT/%(dir)s/scripts/knowledge.sh" pour "$AGENT" 2>/dev/null)" || exit 0
TEXT="Connaissances du projet, injectées au démarrage (inutile de relancer knowledge.sh) :

$TEXT"
%(out)s
exit 0
'''
OUT_CODEX = '# Codex ajoute la sortie texte au contexte du sous-agent.\nprintf \'%s\\n\' "$TEXT"'
OUT_VIBE = r'''# Vibe attend du JSON : échappement sans dépendance (awk).
ESC="$(printf '%s' "$TEXT" | awk 'BEGIN{ORS=""} {gsub(/\\/,"\\\\"); gsub(/"/,"\\\""); gsub(/\t/,"\\t"); gsub(/\r/,""); if (NR>1) print "\\n"; print}')"
printf '{"hook_specific_output":{"additional_context":"%s"}}\n' "$ESC"'''

VIBE_GUARD = r'''#!/usr/bin/env bash
# Généré par gen-harness.py. Adapte block-dangerous.sh (sortie 2 + message) au format de refus de Vibe.
set -uo pipefail
INPUT="$(cat)"
ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
MSG="$(printf '%s' "$INPUT" | bash "$ROOT/.vibe/hooks/block-dangerous.sh" 2>&1 >/dev/null)"; code=$?
if [[ $code -eq 2 ]]; then
  ESC="$(printf '%s' "$MSG" | awk 'BEGIN{ORS=""} {gsub(/\\/,"\\\\"); gsub(/"/,"\\\""); if (NR>1) print " "; print}')"
  printf '{"decision":"deny","reason":"%s"}\n' "$ESC"
fi
exit 0
'''

MODELS = {"opus": "anthropic/claude-opus-5-5", "sonnet": "anthropic/claude-sonnet-5-5", "haiku": "anthropic/claude-haiku-5-5"}
NO_INJECT = re.compile(r" \(déjà injectée au démarrage sous le titre « Connaissances pour `[a-z-]+` » : ne la relance que si elle est absente\)")

def gen_opencode():
    out = ROOT / "opencode"; shutil.rmtree(out, ignore_errors=True)
    d = out / ".opencode"
    for a in AGENTS:
        fm, body = agent_body(a, "opencode")
        body = NO_INJECT.sub("", body)  # pas d'injection possible : l'agent lance le script
        t = "---\n"
        t += "description: " + common(fm["description"], "opencode") + "\n"
        t += "mode: subagent\n"
        if fm.get("model") in MODELS:
            t += "model: " + MODELS[fm["model"]] + "\n"
        if fm.get("maxTurns"):
            t += "steps: " + fm["maxTurns"] + "\n"
        t += "---\n"
        t += "<!-- Généré par templates/pipeline/gen-harness.py depuis claude/ : ne pas modifier à la main. -->\n"
        if a == "reviewer":
            t += "<!-- Lecture seule par consigne : aucune permission n'est posée, pour rester compatible OpenCode V1 et V2. -->\n"
        wr(d / "agents" / f"{a}.md", t + body)
    for k in SKILLS:
        fm, body = split_fm(rd(SRC / "commands" / f"{k}.md"))
        body = orchestrator_intro(common(body, "opencode"), "opencode")
        wr(d / "commands" / f"{k}.md", "---\ndescription: " + common(fm["description"], "opencode") + "\n---\n" + body)
    scripts(d, "opencode")
    for f in ["knowledge.md"]:
        wr(d / f, NO_INJECT.sub("", rd(d / f)))
    wr(d / "hooks" / "block-dangerous.sh", common(rd(SRC / "hooks/block-dangerous.sh"), "opencode"), True)
    wr(d / "plugins" / "bootia.js", OPENCODE_PLUGIN)

OPENCODE_PLUGIN = """// Généré par templates/pipeline/gen-harness.py : ne pas modifier à la main.
// Refuse les commandes shell destructrices en réutilisant .opencode/hooks/block-dangerous.sh (sortie 2 = refus).
export const Bootia = async ({ $, worktree, directory }) => {
  const root = worktree || directory;
  return {
    "tool.execute.before": async (input, output) => {
      if (input.tool !== "bash") return;
      const payload = JSON.stringify({ tool_name: "Bash", tool_input: { command: String(output.args?.command ?? "") } });
      const res = await $`bash ${root + "/.opencode/hooks/block-dangerous.sh"} < ${new Response(payload)}`.nothrow().quiet();
      if (res.exitCode === 2) {
        throw new Error(res.stderr.toString().trim() || "Commande bloquée par block-dangerous.sh");
      }
    },
  };
};
"""

def compare(gen, cur):
    """Liste (nature, chemin relatif) des fichiers de gen qui diffèrent de cur, manquent ou sont en trop."""
    def files(base):
        return {p.relative_to(base).as_posix() for p in base.rglob("*") if p.is_file()} if base.is_dir() else set()
    a, b = files(gen), files(cur)
    out = [("manque", p) for p in sorted(a - b)]
    out += [("en trop", p) for p in sorted(b - a)]
    out += [("diffère", p) for p in sorted(a & b) if (gen / p).read_bytes() != (cur / p).read_bytes()]
    return out

def check():
    """Régénère toutes les variantes dans une copie temporaire (claude/ et ce script) et compare au dépôt."""
    with tempfile.TemporaryDirectory() as tmp:
        tmp = Path(tmp)
        shutil.copytree(SRC, tmp / "claude")
        shutil.copy2(Path(__file__).resolve(), tmp / "gen-harness.py")
        env = {**os.environ, "PYTHONIOENCODING": "utf-8"}
        r = subprocess.run([sys.executable, str(tmp / "gen-harness.py")], capture_output=True, text=True, encoding="utf-8", errors="replace", env=env)
        if r.returncode != 0:
            print(r.stderr or r.stdout, file=sys.stderr)
            print("Génération impossible : corrige claude/ avant de vérifier les variantes.", file=sys.stderr)
            return 1
        problems = [f"{d}/{p} : {nature}" for d in ("codex", "vibe", "opencode")
                    for nature, p in compare(tmp / d, ROOT / d)]
    if problems:
        print("\n".join(problems))
        print("Variantes désynchronisées avec claude/ : relance gen-harness.py (puis valide avec validate-harness.py).")
        return 1
    print("Variantes à jour avec claude/.")
    return 0

if __name__ == "__main__":
    args = sys.argv[1:]
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")  # accents identiques quelle que soit la console (Windows)
    if args == ["--check"]:
        raise SystemExit(check())
    if args:
        print(f"Option inconnue : {' '.join(args)}\nUsage : gen-harness.py [--check]", file=sys.stderr)
        raise SystemExit(2)
    gen_codex(); gen_vibe(); gen_opencode()
    print("Généré : templates/pipeline/codex/, vibe/ et opencode/")
