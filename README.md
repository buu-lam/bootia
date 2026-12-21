# bootia

Règles et skills pour agents de code, **indépendants de l'outil** : Claude Code, Cursor, Codex, Mistral Vibe, OpenCode, ou tout agent qui lit `AGENTS.md` et des skills au format `SKILL.md`.

Une seule source de vérité (`AGENTS.md` + `skills/`), recopiée dans le dossier attendu par chaque outil.

## Démarrage rapide

Un seul point d'entrée, `install.sh` à la racine, qui appelle les installeurs de `templates/` (sans logique propre) :

```bash
./install.sh all <projet>                             # ai, puis quality, puis pipeline ; harness demandé une seule fois
./install.sh ai <projet> --harness=claude,cursor      # règles et skills (AGENTS.md, skills/)
./install.sh quality <projet> -- --check              # inventaire des outils qualité, rien d'installé
./install.sh pipeline <projet> -- --no-cribelo        # pipeline TDD pour Claude Code / Cursor / autres
./install.sh all --dry-run <projet>                   # affiche les commandes qui seraient lancées
```

`<projet>` est optionnel (dossier courant par défaut). Ce qui suit `--` est transmis tel quel au script appelé ; `all` le refuse, les options diffèrent d'un script à l'autre. `--harness` va à `ai` et `pipeline`, jamais à `quality`. `./install.sh -h` affiche l'aide. Tests du point d'entrée : `tests/install/run.sh`.

Les appels directs aux scripts restent documentés plus bas.

## Contenu

```text
templates/user/
├── AGENTS.md        # contexte projet + règles, source unique
├── CLAUDE.md        # importe AGENTS.md pour Claude Code
├── install-ai.sh    # installe le tout dans un projet (--harness=claude,cursor,codex,vibe,opencode)
├── local-README.md  # copié en .bootia/local/README.md dans le projet (jamais écrasé)
├── tests/           # run.sh + cases/ : faux projets vides, un fichier expect par cas
└── skills/
    ├── sparring-senior/       # challenger une implémentation / archi avant d'agir
    ├── fullstack-feature/     # user story, CRUD, écran admin, API + UI
    ├── test-retroaction/      # après un run de tests
    └── refactor-retroaction/  # après un diff (SOLID, anti-patterns)

templates/laravel/             # Laravel 8 → 13, Filament v2 → v5, Livewire 2 → 4, NativePHP Mobile v4
templates/symfony/             # Symfony 5.4 → 8.x, Doctrine ORM 2 → 3
templates/phalcon/             # Phalcon 3.4 → 6 (extension C ou paquet Composer)
templates/nextcloud/           # apps Nextcloud 32 → 35 (outils dans vendor-bin/, voir plus bas)
├── AGENTS.md                  # section ajoutée au AGENTS.md du projet
├── install-quality.sh         # PHPStan + extensions, runner de tests
├── install-ai-tool.sh         # outil IA de la stack (Laravel Boost, Symfony AI Mate), lancé par l'entrée ai
└── skills/<stack>/
    ├── SKILL.md               # détecter la version, puis ordre de travail et vérifs
    └── references/            # différences par version, lues seulement si utiles

templates/quality/install-quality.sh   # détecte stack + outils qualité, propose ce qui manque
templates/lib/install-quality-lib.sh   # helpers communs aux install-quality.sh

templates/pipeline/            # pipeline TDD multi-agents (projet PHP), 5 harness
├── install-pipeline.sh        # installe dans le projet (--harness=claude,cursor,codex,vibe,opencode, -h)
├── merge-settings.php         # fusionne hooks et permissions.deny dans .claude/settings.json
├── merge-hooks.php            # même chose pour .cursor/hooks.json
├── gen-harness.py             # génère codex/, vibe/ et opencode/ depuis claude/ (seule source)
├── claude/                    # source de référence, copiée dans .claude/
│   ├── stack.md               # source de vérité : commandes, conventions, REVIEW_MODE
│   ├── knowledge.md           # mémoire entre stories, source unique (index « pour : » par section)
│   ├── commands/              # /stack-init, /backlog, /story (orchestrateur), /plan-lots (stories en parallèle)
│   ├── agents/                # planner (tech lead), tester, dev, senior-dev, reviewer, backlog, knowledge
│   │                          # (modèle, effort et maxTurns dans l'en-tête)
│   ├── scripts/               # review.sh (OpenRouter), tests-guard.sh (tests figés),
│   │                          # knowledge.sh (extrait par agent), run-lots.sh (lots parallèles)
│   ├── hooks/                 # commandes destructrices, formatage PHP, garde des chemins écrits,
│   │                          # injection des connaissances (knowledge-inject.sh), garde-fou Cribelo (optionnel)
│   ├── settings.json          # fragment fusionné dans celui du projet
│   └── settings.cribelo.json  # fragment du hook Cribelo, fusionné seulement si l'étape est acceptée
├── cursor/                    # variante Cursor, maintenue à la main (skills, agents, hooks.json)
└── codex/ vibe/ opencode/     # variantes générées : ne pas modifier, relancer gen-harness.py

install.sh                     # point d'entrée : ai, quality, pipeline, all
tests/install/                 # tests du point d'entrée (--dry-run)
```

## Installation dans un projet

```bash
templates/user/install-ai.sh <projet>                                  # terminal : cases à cocher (Claude coché) ; sans terminal : claude seul
templates/user/install-ai.sh --harness=claude,codex <projet>           # harness au choix : claude,cursor,codex,vibe,opencode
templates/user/install-ai.sh --harness=claude,cursor --stack laravel <projet>
templates/user/tests/run.sh                                            # tests de l'installeur (faux projets)
templates/laravel/install-quality.sh <projet>         # socle qualité d'une stack (composer)
templates/quality/install-quality.sh <projet>         # inventaire + installation guidée des outils qualité
```

`templates/quality/install-quality.sh` détecte le framework et les outils déjà là, puis propose, outil par outil, ce qui manque : socle de la stack (script ci-dessus), runner de tests (PHPUnit, Pest, Codeception), Psalm en analyse taint (injections SQL, XSS, shell… : plugin du framework, `psalm.xml` niveau 8, pas dans GrumPHP car trop lent), PHP-CS-Fixer, PHPMD, Rector, Infection, GrumPHP (config générée avec les outils présents, hook pre-commit) et le binaire Cribelo. Il repère aussi les outils équivalents déjà installés (PHP_CodeSniffer, Easy Coding Standard ou Pint pour PHP-CS-Fixer ; PHP Insights pour PHPMD ; CaptainHook, composer-git-hooks, Husky, Lefthook ou pre-commit pour GrumPHP) : l'inventaire les marque `≈` et la question passe à « non » par défaut. Sous Symfony sans formateur, PHP-CS-Fixer (règles @Symfony) est recommandé. Listes `EQUIV_*` en tête du script. `--check` affiche l'inventaire sans rien installer, `--plan` y ajoute les questions avec leur réponse par défaut (toujours sans rien installer), `--yes` prend les choix par défaut. Tests de détection : `templates/quality/tests/run.sh` lance `--plan` sur des faux projets (`tests/cases/*` : composer.json, composer.lock, configs, Cribelo simulé dans le PATH) et vérifie ce qui est proposé ou non ; sortie complète dans `tests/out/`. Les configs existantes ne sont jamais écrasées.

Le chemin du projet est optionnel : sans lui, les scripts travaillent sur le dossier courant (`cd mon-projet && <bootia>/templates/user/install-ai.sh --stack laravel`). Un chemin relatif part du dossier courant.

Sans `--stack`, la stack est détectée (`appinfo/info.xml`, `artisan`, `bin/console`, `composer.json`, `composer.lock`), affichée avec ses versions, puis installée après confirmation. `--yes` saute la question, `--no-stack` désactive la détection.

`--stack` ajoute la section de la stack à `AGENTS.md` (une seule fois, entre marqueurs `<!-- bootia:<stack> -->`) et installe son skill. Il peut être répété.

| Harness | Skills | Fichier d'instructions |
|---|---|---|
| `claude` | `.claude/skills/` | `CLAUDE.md` (« @AGENTS.md ») |
| `cursor` | `.cursor/skills/` | `AGENTS.md` lu seul |
| `codex` | `.agents/skills/` | `AGENTS.md` lu seul |
| `vibe` | `.vibe/skills/` | `AGENTS.md` lu seul |
| `opencode` | `.opencode/skills/` | `AGENTS.md` lu seul |

Dossier partagé = copie unique : Vibe et OpenCode lisent aussi `.agents/skills/` (OpenCode lit en plus `.claude/skills/`), donc `vibe` et `opencode` ne créent pas leur dossier propre si l'un de ceux-là est déjà installé. `--harness` accepte la liste dans n'importe quel ordre ; une valeur inconnue est une erreur. Ancienne forme conservée : `install-ai.sh <projet> claude agents vibe` (« agents » = `.agents/skills/`, comme `codex`). `-h` affiche l'aide.

`AGENTS.md` est toujours posé. `AGENTS.md` et `CLAUDE.md` ne sont jamais écrasés s'ils existent ; les skills sont recopiées à chaque lancement.

### Personnalisations locales : `.bootia/local/`

Les skills et `AGENTS.md` installés sont gérés par l'installeur : ne pas les modifier, ils sont réécrits (skills) ou complétés (AGENTS.md) à chaque lancement. Les ajouts propres au projet vont dans `.bootia/local/`, commun à tous les harness, jamais touché par les installeurs (seul `README.md` y est créé, s'il manque) et à commiter :

```text
.bootia/local/
├── README.md                     # explique ces deux emplacements, avec un exemple
├── AGENTS.md                     # consignes du projet qui complètent AGENTS.md
└── skills/<nom-de-la-skill>.md   # ajouts à une skill précise (ex. skills/test-retroaction.md)
```

Chaque `SKILL.md` et `AGENTS.md` demande de lire ces fichiers s'ils existent ; ils priment en cas de conflit. Pour un `AGENTS.md` déjà présent, la consigne est ajoutée une seule fois entre `<!-- bootia:local -->` et `<!-- /bootia:local -->`.

Après installation, remplir la section « Projet » de `AGENTS.md` (stack, commandes de tests et d'analyse, particularités).

### Apps Nextcloud

```bash
templates/user/install-ai.sh --stack nextcloud <app>   # règles et skill
templates/nextcloud/install-quality.sh <app>           # ou templates/quality/install-quality.sh, qui l'appelle
```

Comme [nextcloud/app_template](https://github.com/nextcloud/app_template) : `nextcloud/ocp` (version `min-version` d'`info.xml`), `nextcloud/coding-standard`, Psalm (types et taint), PHPUnit, outils isolés dans `vendor-bin/` avec `bamarni/composer-bin-plugin` ; Rector et `openapi-extractor` en option ; ESLint, Stylelint et Playwright s'il y a un `package.json`. `composer.json` est créé s'il manque.

Ajoutés par bootia : PHPStan, et **PHPMD** (`codesize` et `design` : complexité, taille, couplage, que Psalm ne mesure pas), qui est **not Nextcloud standard**, comme Infection et GrumPHP (proposés à non).

Écarts avec app_template dans `psalm.xml` : `UnusedClass` et `PossiblyUnusedMethod` sont coupés (faux positifs sur les classes instanciées par Nextcloud). Les tests PHPUnit demandent un serveur, l'app étant dans `<serveur>/apps/<id>` (par exemple avec `nextcloud-docker-dev`, non installé par bootia).

## Pipeline TDD

```bash
templates/pipeline/install-pipeline.sh <projet>                  # cases à cocher des harness (Claude coché), puis question Cribelo
templates/pipeline/install-pipeline.sh --harness=claude,opencode <projet>   # harness au choix : claude,cursor,codex,vibe,opencode
templates/pipeline/install-pipeline.sh -h                        # aide
templates/pipeline/install-pipeline.sh --cribelo=45m <projet>    # garde-fou sans question, limite 45 min
templates/pipeline/install-pipeline.sh --no-cribelo <projet>     # sans garde-fou
```

Puis, dans Claude Code : `/stack-init` complète `.claude/stack.md`, prérempli par l'installeur, `/story <user story>` enchaîne plan, revue du plan, tests, revue des tests, implémentation et review, avec escalade `dev` → `senior-dev` → `planner`. Mêmes commandes dans Cursor, Vibe et OpenCode (`/story`) ; dans Codex, ce sont des skills (`$story`).

Déroulé, agents, garde-fous et comportement à la réinstallation : [templates/pipeline/README.md](templates/pipeline/README.md).

## Ajouter un outil ou une skill

- **Outil (règles et skills)** : ajouter son nom au `case` de `--harness` et son dossier de skills dans `DIRS` de `install-ai.sh`, puis un cas dans `templates/user/tests/cases/`.
- **Outil (pipeline)** : ajouter un générateur dans `templates/pipeline/gen-harness.py` (sur le modèle de `gen_opencode`), le relancer, puis ajouter le harness au `--harness` et aux cases à cocher d'`install-pipeline.sh` (`install_generated_tree`) et d'`install.sh`.
- **Skill** : créer `templates/user/skills/<nom>/SKILL.md` (frontmatter `name` + `description`), puis la référencer dans la section « Skills » de `AGENTS.md`.

## Hors dépôt

`playground/` (essais, anciens templates par stack) est ignoré par git.
