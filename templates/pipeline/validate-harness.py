#!/usr/bin/env python3
"""Valide les variantes générées du pipeline (codex/, vibe/, opencode/) avant leur installation.

Usage : python3 templates/pipeline/validate-harness.py [dossier_variante ...]
Sans argument : codex/, vibe/ et opencode/ à côté de ce script.
Le nom du dossier (codex, vibe ou opencode) désigne le harnais à vérifier.

Chaque problème est listé avec son fichier et sa raison ; le script sort en 1 s'il y en a.
Les avertissements (node absent) ne font pas échouer. Bibliothèque standard seule, Python 3.11+ (tomllib).
"""
import json, re, shutil, subprocess, sys, tomllib
from pathlib import Path

HERE = Path(__file__).resolve().parent
AGENTS = ["planner", "tester", "dev", "senior-dev", "reviewer", "backlog", "knowledge"]
DOTDIR = {"codex": ".codex", "vibe": ".vibe", "opencode": ".opencode"}
AGENT_EXT = {"codex": "toml", "vibe": "toml", "opencode": "md"}
HOOK_TYPES = {"pre_tool", "post_tool", "pre_agent", "session_start"}
EFFORTS = {"low", "medium", "high"}
SOURCE_LEFTOVERS = [".claude/", "CLAUDE_PROJECT_DIR"]
MODEL_NAME = re.compile(r"\b(opus|sonnet|haiku)\b|claude-(opus|sonnet|haiku)", re.I)
# Référence à un script ou hook du harnais : « bash .codex/scripts/x.sh », « $ROOT/.codex/hooks/x.sh »…
SCRIPT_REF = re.compile(r"(?<![\w.])\.(codex|vibe|opencode)/(scripts|hooks)/[\w.-]+\.sh")
FRONT = re.compile(r"\A---\r?\n(.*?)\r?\n---\r?\n", re.S)
MISSING = "fichier cité introuvable : {}"


def front_matter(text):
    """Clés simples de l'en-tête YAML (sans dépendance). None si l'en-tête est absent."""
    m = FRONT.match(text)
    if not m:
        return None
    fm = {}
    for line in m.group(1).splitlines():
        mm = re.match(r"^([A-Za-z][\w-]*):\s*(.*)$", line)
        if mm:
            fm[mm.group(1)] = mm.group(2).strip().strip('"').strip("'")
    return fm


class Variant:
    def __init__(self, root):
        self.root = root
        self.name = root.name
        self.problems = []  # (étiquette, raison)
        self.warnings = []

    def label(self, p):
        if p == self.root:
            return self.name
        return f"{self.name}/{p.relative_to(self.root).as_posix()}"

    def problem(self, p, reason):
        self.problems.append((self.label(p), reason))

    def warn(self, p, reason):
        self.warnings.append((self.label(p), reason))

    def load_toml(self, p):
        try:
            return tomllib.loads(p.read_text(encoding="utf-8"))
        except (tomllib.TOMLDecodeError, UnicodeDecodeError, OSError) as e:
            self.problem(p, f"TOML invalide : {e}")
            return None

    def load_json(self, p):
        try:
            return json.loads(p.read_text(encoding="utf-8"))
        except (json.JSONDecodeError, UnicodeDecodeError, OSError) as e:
            self.problem(p, f"JSON invalide : {e}")
            return None

    def read(self, p):
        try:
            return p.read_text(encoding="utf-8")
        except (UnicodeDecodeError, OSError) as e:
            self.problem(p, f"lecture impossible : {e}")
            return None

    def need_file(self, p, what):
        if not p.is_file():
            self.problem(p, f"{what} : fichier absent")
            return False
        return True


def check_common(v, harness):
    dot = DOTDIR[harness]
    if not (v.root / dot).is_dir():
        v.problem(v.root / dot, f"dossier {dot}/ absent")
        return
    ext = AGENT_EXT[harness]
    for a in AGENTS:
        p = v.root / dot / "agents" / f"{a}.{ext}"
        if not p.is_file():
            v.problem(p, f"agent manquant : {a}")
    for p in sorted(v.root.rglob("*")):
        if not p.is_file():
            continue
        text = v.read(p)
        if text is None:
            continue
        for left in SOURCE_LEFTOVERS:
            if left in text:
                v.problem(p, f"reste de la source : « {left} »")
        if harness != "opencode" and "$ARGUMENTS" in text:
            v.problem(p, "reste de la source : « $ARGUMENTS » (seul OpenCode le garde)")
        body = FRONT.sub("", text, count=1) if harness == "opencode" and p.suffix == ".md" else text
        for m in sorted({m.group(0) for m in MODEL_NAME.finditer(body)}):
            v.problem(p, f"nom de modèle Claude hors en-tête OpenCode : « {m} »")
        for m in sorted({m.group(0) for m in SCRIPT_REF.finditer(text)}):
            if m.split("/")[0] != dot:
                v.problem(p, f"référence à un autre harnais : « {m} »")
            elif not (v.root / m).is_file():
                v.problem(p, MISSING.format(m))
        if p.suffix == ".sh":
            r = subprocess.run(["bash", "-n", p.relative_to(v.root).as_posix()], cwd=v.root,
                               capture_output=True, text=True, errors="replace")
            if r.returncode != 0:
                v.problem(p, "bash -n échoue : " + (r.stderr.strip() or "erreur de syntaxe"))


def check_hook_commands(v, owner, commands):
    if not commands:
        v.problem(owner, "aucune commande de hook")
    for cmd in commands:
        m = SCRIPT_REF.search(cmd)
        if not m:
            v.problem(owner, f"commande sans hook du harnais : « {cmd} »")
        elif not (v.root / m.group(0)).is_file():
            v.problem(owner, MISSING.format(m.group(0)))


def check_codex(v):
    d = v.root / ".codex"
    for f in sorted((d / "agents").glob("*.toml")):
        data = v.load_toml(f)
        if data is None:
            continue
        name = data.get("name")
        if not isinstance(name, str) or not name:
            v.problem(f, "name absent")
        elif name != f.stem:
            v.problem(f, f"name = « {name} » ne correspond pas au fichier ({f.stem})")
        if not isinstance(data.get("description"), str) or not data["description"].strip():
            v.problem(f, "description absente")
        if not isinstance(data.get("developer_instructions"), str) or not data["developer_instructions"].strip():
            v.problem(f, "developer_instructions absent ou vide")
        if "model_reasoning_effort" in data and data["model_reasoning_effort"] not in EFFORTS:
            v.problem(f, f"model_reasoning_effort = « {data['model_reasoning_effort']} » (attendu low, medium ou high)")
    hooks_file = d / "hooks.json"
    if v.need_file(hooks_file, "hooks"):
        data = v.load_json(hooks_file)
        if data is not None:
            commands = [h["command"] for groups in (data.get("hooks") or {}).values()
                        for g in groups for h in g.get("hooks", []) if "command" in h]
            check_hook_commands(v, hooks_file, commands)
    for sk in sorted((v.root / ".agents" / "skills").glob("*")):
        if not sk.is_dir():
            continue
        p = sk / "SKILL.md"
        if not v.need_file(p, "skill"):
            continue
        fm = front_matter(v.read(p) or "")
        if fm is None:
            v.problem(p, "en-tête absent")
            continue
        if fm.get("name") != sk.name:
            v.problem(p, f"name = « {fm.get('name', '')} » ne correspond pas au dossier ({sk.name})")
        if not fm.get("description"):
            v.problem(p, "description absente")


def check_vibe(v):
    d = v.root / ".vibe"
    for f in sorted((d / "agents").glob("*.toml")):
        data = v.load_toml(f)
        if data is None:
            continue
        if data.get("agent_type") != "subagent":
            v.problem(f, f"agent_type = « {data.get('agent_type')} » (attendu « subagent »)")
        if not isinstance(data.get("description"), str) or not data["description"].strip():
            v.problem(f, "description absente")
        sp = data.get("system_prompt_id")
        if not isinstance(sp, str) or not sp:
            v.problem(f, "system_prompt_id absent")
        else:
            v.need_file(d / "prompts" / f"{sp}.md", f"system_prompt_id « {sp} »")
    hooks_file = d / "hooks.toml"
    if v.need_file(hooks_file, "hooks"):
        data = v.load_toml(hooks_file)
        if data is not None:
            hooks = data.get("hooks")
            if not isinstance(hooks, list) or not hooks:
                v.problem(hooks_file, "aucun [[hooks]]")
                hooks = []
            commands = []
            for i, h in enumerate(hooks, 1):
                for key in ("name", "type", "command"):
                    if not isinstance(h.get(key), str) or not h.get(key):
                        v.problem(hooks_file, f"[[hooks]] n°{i} : {key} absent")
                if h.get("type") not in HOOK_TYPES and "type" in h:
                    v.problem(hooks_file, f"[[hooks]] n°{i} : type « {h['type']} » (attendu {', '.join(sorted(HOOK_TYPES))})")
                if isinstance(h.get("command"), str):
                    commands.append(h["command"])
            check_hook_commands(v, hooks_file, commands)
    for sk in sorted((d / "skills").glob("*")):
        if not sk.is_dir():
            continue
        p = sk / "SKILL.md"
        if not v.need_file(p, "skill"):
            continue
        fm = front_matter(v.read(p) or "")
        if fm is None:
            v.problem(p, "en-tête absent")
            continue
        for key in ("name", "description", "user-invocable"):
            if key not in fm:
                v.problem(p, f"{key} absent de l'en-tête")


def check_opencode(v):
    d = v.root / ".opencode"
    for f in sorted((d / "agents").glob("*.md")):
        fm = front_matter(v.read(f) or "")
        if fm is None:
            v.problem(f, "en-tête absent")
            continue
        if not fm.get("description"):
            v.problem(f, "description absente")
        if fm.get("mode") != "subagent":
            v.problem(f, f"mode {'= « ' + fm['mode'] + ' »' if 'mode' in fm else 'absent'} (attendu « subagent »)")
        if "model" in fm and not re.fullmatch(r"[\w.-]+/[\w.-]+", fm["model"]):
            v.problem(f, f"model = « {fm['model']} » (attendu fournisseur/modèle)")
        if not re.fullmatch(r"\d+", fm.get("steps", "")):
            v.problem(f, f"steps {'= « ' + fm['steps'] + ' »' if 'steps' in fm else 'absent'} (attendu un entier)")
    for f in sorted((d / "commands").glob("*.md")):
        fm = front_matter(v.read(f) or "")
        if fm is None:
            v.problem(f, "en-tête absent")
        elif not fm.get("description"):
            v.problem(f, "description absente")
    plugin = d / "plugins" / "bootia.js"
    if v.need_file(plugin, "plugin"):
        if shutil.which("node"):
            r = subprocess.run(["node", "--check", plugin.relative_to(v.root).as_posix()], cwd=v.root,
                               capture_output=True, text=True, errors="replace")
            if r.returncode != 0:
                v.problem(plugin, "node --check échoue : " + (r.stderr.strip().splitlines() or ["erreur"])[-1])
        else:
            v.warn(plugin, "node absent : syntaxe du plugin non vérifiée")


CHECKS = {"codex": check_codex, "vibe": check_vibe, "opencode": check_opencode}


def validate(path):
    root = path.resolve()
    v = Variant(root)
    harness = root.name
    if harness not in DOTDIR:
        v.problem(root, "nom de variante inconnu (attendu codex, vibe ou opencode)")
        return v
    if not root.is_dir():
        v.problem(root, "dossier introuvable")
        return v
    check_common(v, harness)
    CHECKS[harness](v)
    # dédoublonne : un même manque peut être signalé par la passe générale et par celle du harnais
    v.problems = list(dict.fromkeys(v.problems))
    return v


def main(argv):
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    targets = [Path(a) for a in argv] or [HERE / h for h in DOTDIR]
    total = 0
    for t in targets:
        v = validate(t)
        for label, reason in v.warnings:
            print(f"AVERT : {label} : {reason}")
        for label, reason in v.problems:
            print(f"{label} : {reason}")
        total += len(v.problems)
        if not v.problems:
            print(f"{v.name} : OK")
    if total:
        print(f"{total} problème(s) : variante(s) cassée(s), à corriger avant l'installation "
              "(si la variante vient de claude/, relance gen-harness.py).")
        return 1
    print("Toutes les variantes sont valides.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
