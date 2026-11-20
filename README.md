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

templates/laravel/             # Laravel 8 → 13, Filament v2 → v5, Livewire 2 → 4
templates/symfony/             # Symfony 5.4 → 8.x, Doctrine ORM 2 → 3
templates/phalcon/             # Phalcon 3.4 → 6 (extension C ou paquet Composer)
├── AGENTS.md                  # section ajoutée au AGENTS.md du projet
├── install-quality.sh         # PHPStan + extensions, runner de tests, Boost ou Mate
└── skills/<stack>/
    ├── SKILL.md               # détecter la version, puis ordre de travail et vérifs
    └── references/            # différences par version, lues seulement si utiles

templates/lib/install-quality-lib.sh   # helpers communs aux install-quality.sh

templates/pipeline/            # pipeline TDD pour Claude Code (projet PHP)
├── install-pipeline.sh        # copie claude/ dans .claude/ du projet
├── merge-settings.php         # fusionne hooks et permissions.deny dans settings.json
└── claude/
    ├── stack.md               # source de vérité : commandes, conventions, REVIEW_MODE
    ├── commands/              # /stack-init (remplit stack.md), /story (orchestrateur)
    ├── agents/                # tester, dev, reviewer (modèle, effort et maxTurns dans l'en-tête)
    ├── scripts/               # review.sh (OpenRouter), tests-guard.sh (tests figés)
    ├── hooks/                 # blocage des commandes destructrices, formatage PHP, garde des chemins écrits,
    │                          # garde-fou Cribelo (cribelo-gate.sh, optionnel)
    ├── settings.json          # fragment fusionné dans celui du projet
    └── settings.cribelo.json  # fragment du hook Cribelo, fusionné seulement si l'étape est acceptée
```

## Installation dans un projet

```bash
templates/user/install-ai.sh <projet>                 # défaut : claude agents vibe
templates/user/install-ai.sh <projet> cursor vibe     # outils au choix
templates/user/install-ai.sh <projet> --stack laravel claude cursor
templates/laravel/install-quality.sh <projet>         # outils qualité (composer)
```

Le chemin du projet est optionnel : sans lui, les scripts travaillent sur le dossier courant (`cd mon-projet && <bootia>/templates/user/install-ai.sh --stack laravel`). Un chemin relatif part du dossier courant.

Sans `--stack`, la stack est détectée (`artisan`, `bin/console`, `composer.json`, `composer.lock`), affichée avec ses versions, puis installée après confirmation. `--yes` saute la question, `--no-stack` désactive la détection.

`--stack` ajoute la section de la stack à `AGENTS.md` (une seule fois, entre marqueurs `<!-- bootia:<stack> -->`) et installe son skill. Il peut être répété.

| Outil | Fichiers posés |
|---|---|
| `claude` | `CLAUDE.md`, `.claude/skills/` |
| `agents` | `.agents/skills/` |
| `vibe` | `.vibe/skills/` |
| `cursor` | `.cursor/skills/` |

`AGENTS.md` est toujours posé. `AGENTS.md` et `CLAUDE.md` ne sont jamais écrasés s'ils existent ; les skills sont recopiées à chaque lancement.

Après installation, remplir la section « Projet » de `AGENTS.md` (stack, commandes de tests et d'analyse, particularités).

## Pipeline TDD (Claude Code)

```bash
templates/pipeline/install-pipeline.sh <projet>                  # demande pour le garde-fou Cribelo
templates/pipeline/install-pipeline.sh --cribelo=45m <projet>    # garde-fou sans question, limite 45 min
templates/pipeline/install-pipeline.sh --no-cribelo <projet>     # sans garde-fou
```

Puis, dans Claude Code : `/stack-init` détecte la stack et remplit `.claude/stack.md` (en posant ses questions), `/story <user story>` enchaîne plan, tests, implémentation et review, sans commit.

- Le script est relançable : agents, commandes, hooks et scripts sont mis à jour (copie `.bak` s'ils ont été modifiés localement, détecté via `.claude/.pipeline-manifest`) ; `stack.md` n'est jamais modifié (modèle dans `stack.md.new` et diff affiché si de nouvelles clés apparaissent) ; `settings.json` est fusionné (avec `php`).
- Review par un modèle d'un autre éditeur si `OPENROUTER_API_KEY`, `jq` et `curl` sont présents (`REVIEW_MODEL`, défaut `openai/gpt-5.3-codex`) ; sinon par Claude (`REVIEW_MODE: claude`).
- Le diff relu inclut les fichiers non suivis et exclut `.env*`, clés, `*.lock` et `.claude/`.
- Les tests sont figés par empreinte après le `tester` : le `dev` ne peut pas les modifier sans que l'orchestrateur le voie.
- Garde-fou Cribelo (optionnel, question posée ; `--cribelo[=30m]` ou `--no-cribelo`) : le hook `cribelo-gate.sh` bloque `git merge` vers main, `gh pr create` et `glab mr create` si le temps de relecture calculé par [Cribelo](https://github.com/cribelo/cribelo) dépasse la limite (`FAIL_OVER` dans `.claude/cribelo-gate.conf`, défaut 30m). Une relance sans option conserve le garde-fou et sa limite ; `--cribelo=<durée>` change la limite ; `--no-cribelo` retire le hook, sa conf et son entrée dans `settings.json`. Étape sautée si cribelo est absent (installation proposée) ou si le projet n'a ni Go, PHP, Python, Rust, TypeScript, Java ni C#.
- `hooks/guard-path.sh`, déclaré dans l'en-tête des agents, refuse les `Write`/`Edit` du `tester` hors de `TEST_DIR`, et ceux du `dev` dans `TEST_DIR`, `composer.json`, `composer.lock` et `.claude/`. Il ne voit pas les écritures faites par Bash : l'empreinte reste le contrôle de référence.
- Le `reviewer` classe ses points en bloquants (bug, faille, N+1, critère non couvert, test qui ne vérifie rien, hors périmètre) et non bloquants (code mort, lisibilité, refactoring) ; le style est laissé au formateur. Seuls les bloquants repartent au `dev`, trois tours au plus. Les remarques non bloquantes sont listées dans le rapport final, à traiter ou non.
- Réglages par agent dans l'en-tête : `reviewer` en `opus`, `effort: high` ; `tester` et `dev` en `sonnet`, `effort: medium` ; `maxTurns` de 40, 60 et 80. Les champs `effort`, `maxTurns` et `hooks` demandent une version récente de Claude Code.
- `agents/*.v1.md` : anciennes versions du `tester` et du `dev`, gardées pour comparaison, non installées.

## Ajouter un outil ou une skill

- **Outil** : ajouter une ligne dans le `case` de `install-ai.sh` avec son dossier de skills.
- **Skill** : créer `templates/user/skills/<nom>/SKILL.md` (frontmatter `name` + `description`), puis la référencer dans la section « Skills » de `AGENTS.md`.

## Hors dépôt

`playground/` (essais, anciens templates par stack) est ignoré par git.
