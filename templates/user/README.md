# config-ia

Règles et skills pour agents de code, indépendants de l'outil (Claude Code, Cursor, Codex, Mistral Vibe, OpenCode).

- `AGENTS.md` : contexte projet et règles, source unique.
- `CLAUDE.md` : importe `AGENTS.md` pour Claude Code.
- `skills/` : skills au format `SKILL.md`.

## Installation dans un projet

```bash
./install-ai.sh <projet>                           # terminal : cases à cocher (Claude coché) ; sans terminal : claude seul
./install-ai.sh --harness=claude,codex <projet>    # claude,cursor,codex,vibe,opencode, ordre indifférent
./install-ai.sh -h                                 # aide
```

| Harness | Skills | Instructions |
|---|---|---|
| `claude` | `.claude/skills/` | `CLAUDE.md` |
| `cursor` | `.cursor/skills/` | `AGENTS.md` seul |
| `codex` | `.agents/skills/` | `AGENTS.md` seul |
| `vibe` | `.vibe/skills/` | `AGENTS.md` seul |
| `opencode` | `.opencode/skills/` | `AGENTS.md` seul |

`vibe` et `opencode` ne créent pas leur dossier si `.agents/skills/` (ou `.claude/skills/` pour OpenCode) est déjà installé : ils le lisent aussi. Ancienne forme encore comprise : `./install-ai.sh <projet> claude agents vibe` (`agents` = `.agents/skills/`). Options conservées : `--stack <nom>`, `--no-stack`, `-y`.

`AGENTS.md` et `CLAUDE.md` ne sont pas écrasés s'ils existent. Les skills sont recopiées à chaque lancement.

## Personnalisations locales

Ne pas modifier les skills installées ni `AGENTS.md` : l'installeur les réécrit ou les complète. Mettre ses ajouts dans `.bootia/local/`, commun à tous les harness, jamais touché par l'installeur (seul `README.md` y est créé, s'il manque) et à commiter :

- `.bootia/local/AGENTS.md` : consignes du projet qui complètent `AGENTS.md`.
- `.bootia/local/skills/<nom-de-la-skill>.md` : ajouts à une skill précise.

Chaque skill et `AGENTS.md` demandent de lire ces fichiers s'ils existent ; ils priment en cas de conflit. Pour un `AGENTS.md` déjà présent, la consigne est ajoutée une seule fois entre `<!-- bootia:local -->` et `<!-- /bootia:local -->`.

Tests : `tests/run.sh` (faux projets dans `tests/cases/`, un fichier `expect` par cas).

Après installation, remplir la section « Projet » de `AGENTS.md`.
