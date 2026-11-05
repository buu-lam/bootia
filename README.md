# config-ia

Règles et skills pour agents de code, indépendants de l'outil (Claude Code, Cursor, Codex, Mistral Vibe…).

- `AGENTS.md` : contexte projet et règles, source unique.
- `CLAUDE.md` : importe `AGENTS.md` pour Claude Code.
- `skills/` : skills au format `SKILL.md`.

## Installation dans un projet

```bash
./install-ai.sh <projet>                  # claude + agents + vibe
./install-ai.sh <projet> cursor vibe      # outils au choix : claude agents vibe cursor
```

`AGENTS.md` et `CLAUDE.md` ne sont pas écrasés s'ils existent. Les skills sont recopiées à chaque lancement.

Après installation, remplir la section « Projet » de `AGENTS.md`.
