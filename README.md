# bootia

Règles et skills pour agents de code, **indépendants de l'outil** : Claude Code, Cursor, Codex, Mistral Vibe, ou tout agent qui lit `AGENTS.md` et des skills au format `SKILL.md`.

Une seule source de vérité (`AGENTS.md` + `skills/`), recopiée dans le dossier attendu par chaque outil.

## Contenu

```text
templates/user/
├── AGENTS.md        # contexte projet + règles, source unique
├── CLAUDE.md        # importe AGENTS.md pour Claude Code
├── install-ai.sh    # installe le tout dans un projet
└── skills/
    ├── sparring-senior/       # challenger une implémentation / archi avant d'agir
    ├── fullstack-feature/     # user story, CRUD, écran admin, API + UI
    ├── test-retroaction/      # après un run de tests
    └── refactor-retroaction/  # après un diff (SOLID, anti-patterns)
```

## Installation dans un projet

```bash
templates/user/install-ai.sh <projet>                 # défaut : claude agents vibe
templates/user/install-ai.sh <projet> cursor vibe     # outils au choix
```

| Outil | Fichiers posés |
|---|---|
| `claude` | `CLAUDE.md`, `.claude/skills/` |
| `agents` | `.agents/skills/` |
| `vibe` | `.vibe/skills/` |
| `cursor` | `.cursor/skills/` |

`AGENTS.md` est toujours posé. `AGENTS.md` et `CLAUDE.md` ne sont jamais écrasés s'ils existent ; les skills sont recopiées à chaque lancement.

Après installation, remplir la section « Projet » de `AGENTS.md` (stack, commandes de tests et d'analyse, particularités).

## Ajouter un outil ou une skill

- **Outil** : ajouter une ligne dans le `case` de `install-ai.sh` avec son dossier de skills.
- **Skill** : créer `templates/user/skills/<nom>/SKILL.md` (frontmatter `name` + `description`), puis la référencer dans la section « Skills » de `AGENTS.md`.

## Hors dépôt

`playground/` (essais, anciens templates par stack) est ignoré par git.
