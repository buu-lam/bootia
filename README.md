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

templates/quality/install-quality.sh   # détecte stack + outils qualité, propose ce qui manque
templates/lib/install-quality-lib.sh   # helpers communs aux install-quality.sh

templates/pipeline/            # pipeline TDD pour Claude Code (projet PHP)
├── install-pipeline.sh        # copie claude/ dans .claude/ du projet
├── merge-settings.php         # fusionne hooks et permissions.deny dans settings.json
└── claude/
    ├── stack.md               # source de vérité : commandes, conventions, REVIEW_MODE
    ├── knowledge.md           # mémoire entre stories, complétée par l'agent knowledge
    ├── commands/              # /stack-init (complète stack.md), /story (orchestrateur)
    ├── agents/                # tester, dev, reviewer (modèle, effort et maxTurns dans l'en-tête)
    ├── scripts/               # review.sh (OpenRouter), tests-guard.sh (tests figés), knowledge.sh (sections par agent)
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
templates/laravel/install-quality.sh <projet>         # socle qualité d'une stack (composer)
templates/quality/install-quality.sh <projet>         # inventaire + installation guidée des outils qualité
```

`templates/quality/install-quality.sh` détecte le framework et les outils déjà là, puis propose, outil par outil, ce qui manque : socle de la stack (script ci-dessus), runner de tests (PHPUnit, Pest, Codeception), Psalm en analyse taint (injections SQL, XSS, shell… : plugin du framework, `psalm.xml` niveau 8, pas dans GrumPHP car trop lent), PHP-CS-Fixer, PHPMD, Rector, Infection, GrumPHP (config générée avec les outils présents, hook pre-commit) et le binaire Cribelo. Il repère aussi les outils équivalents déjà installés (PHP_CodeSniffer, Easy Coding Standard ou Pint pour PHP-CS-Fixer ; PHP Insights pour PHPMD ; CaptainHook, composer-git-hooks, Husky, Lefthook ou pre-commit pour GrumPHP) : l'inventaire les marque `≈` et la question passe à « non » par défaut. Sous Symfony sans formateur, PHP-CS-Fixer (règles @Symfony) est recommandé. Listes `EQUIV_*` en tête du script. `--check` affiche l'inventaire sans rien installer, `--plan` y ajoute les questions avec leur réponse par défaut (toujours sans rien installer), `--yes` prend les choix par défaut. Tests de détection : `templates/quality/tests/run.sh` lance `--plan` sur des faux projets (`tests/cases/*` : composer.json, composer.lock, configs, Cribelo simulé dans le PATH) et vérifie ce qui est proposé ou non ; sortie complète dans `tests/out/`. Les configs existantes ne sont jamais écrasées.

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

Puis, dans Claude Code : `/stack-init` complète `.claude/stack.md`, prérempli par l'installeur, `/story <user story>` enchaîne plan, tests, implémentation et review.

Déroulé, agents, garde-fous et comportement à la réinstallation : [templates/pipeline/README.md](templates/pipeline/README.md).

## Ajouter un outil ou une skill

- **Outil** : ajouter une ligne dans le `case` de `install-ai.sh` avec son dossier de skills.
- **Skill** : créer `templates/user/skills/<nom>/SKILL.md` (frontmatter `name` + `description`), puis la référencer dans la section « Skills » de `AGENTS.md`.

## Hors dépôt

`playground/` (essais, anciens templates par stack) est ignoré par git.
