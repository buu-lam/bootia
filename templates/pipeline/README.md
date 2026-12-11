# Pipeline TDD

Réalise une user story dans un projet PHP en TDD, avec des sous-agents spécialisés : plan, tests, implémentation, review. Tu n'es sollicité qu'au début (questions et validation du plan) et à la fin (validation des hypothèses et du résultat). Rien n'est fusionné ni poussé.

Deux cibles, même déroulé :

- **Claude Code** : `templates/pipeline/claude/`, installé dans `.claude/` (`/stack-init`, `/backlog`, `/story`, `/plan-lots`).
- **Cursor** : `templates/pipeline/cursor/`, installé dans `.cursor/` (skills, sous-agents, hooks). Le détail est en fin de document ; le déroulé ci-dessous vaut pour les deux, en lisant `.cursor/` là où il est écrit `.claude/`.

## Installation

```bash
templates/pipeline/install-pipeline.sh [projet]                          # cases à cocher Claude Code / Cursor / Codex / Vibe / OpenCode (Claude coché) ; demande pour Cribelo
templates/pipeline/install-pipeline.sh --harness=claude [projet]         # Claude Code seul, sans question
templates/pipeline/install-pipeline.sh --harness=cursor [projet]         # Cursor seul
templates/pipeline/install-pipeline.sh --harness=claude,cursor [projet]  # les deux
templates/pipeline/install-pipeline.sh --harness=codex,vibe [projet]    # Codex et Mistral Vibe
templates/pipeline/install-pipeline.sh --harness=opencode [projet]      # OpenCode
templates/pipeline/install-pipeline.sh --cribelo=45m [projet]    # garde-fou sans question, limite 45 min
templates/pipeline/install-pipeline.sh --no-cribelo [projet]     # sans garde-fou (le retire s'il était installé)
```

Sans chemin, le projet est le dossier courant. Puis, dans Claude Code ou dans Cursor :

1. `/stack-init` : complète `.claude/stack.md` (commandes de tests, d'analyse, de formatage, dossier de tests, sources des stories, conventions), en ne posant que les questions que le projet ne tranche pas. L'installeur l'a déjà prérempli avec `.claude/scripts/stack-detect.sh` (voir plus bas).
2. `/backlog` (facultatif) : analyse toutes les stories et calcule l'ordre de réalisation.
3. `/story <user story>` ou `/story <ID>` : déroule une story, donnée en texte ou prise dans le backlog.

## Préremplissage de `stack.md`

`scripts/stack-detect.sh` lit le projet et écrit dans `stack.md` tout ce qui ne laisse aucun doute, seulement sur les lignes encore `À REMPLIR` : l'installeur le lance à chaque passage, `/stack-init` le relance. Sans option, il affiche ce qu'il trouve sans rien écrire (`bash .claude/scripts/stack-detect.sh`).

| Lu | Rempli |
|---|---|
| `composer.json`, `composer.lock` | PHP, framework et versions, `Mocks` (Mockery), fixtures, namespaces PSR-4 (`autoload` et `autoload-dev`) |
| `phpunit.xml(.dist)`, Pest, Codeception | `TEST_CMD`, `TEST_FILE_CMD` (`--no-coverage` si la config produit des rapports), `TEST_DIR` (dossiers des testsuites) |
| PHPStan, Larastan, Psalm | `STATIC_CMD` (avec le `memory_limit` de la tâche GrumPHP), `SECURITY_CMD`, niveau et chemins |
| PHP_CodeSniffer, PHP-CS-Fixer, Pint | `FORMAT_CMD` (`phpcbf` avec un `phpcs.xml(.dist)`, `php-cs-fixer fix`, `pint`) |
| `grumphp.yml` | `QUALITY_CMD` : `grumphp run --tasks=` sans les tâches déjà lancées par `TEST_CMD`, `STATIC_CMD` ou `MUTATION_CMD` (phpunit, pest, phpstan, psalm, clover_coverage, infection) |
| Infection | `MUTATION_CMD` si Infection 0.25 ou plus et une configuration |
| `docs/*stor*.md` | `STORIES_SOURCE` et `STORIES_ID` s'il n'y a qu'une source |
| sources PSR-4 | `strict_types` si tous les fichiers ou aucun le déclarent |

Le reste est listé sous « À trancher » et laissé à `À REMPLIR` pour `/stack-init` : **formateurs en doublon** (Pint et PHP-CS-Fixer, ou phpcbf et un autre : le hook ne doit en lancer qu'un), indices de conteneur (Docker, DDEV, Sail, FrankenPHP, Dokku), plusieurs sources de stories, `strict_types` partiel, Infection trop ancien, outil installé sans configuration. Une commande déjà remplie qui diffère de la détection est signalée, jamais remplacée. Le hook de formatage accepte le code de sortie 1 de `phpcbf` (fichier corrigé).

## Backlog : ordonner les stories

Les stories dépendent souvent les unes des autres, et l'ordre de rédaction ou de priorisation n'est pas forcément le bon. `/backlog` les lit toutes et écrit `.claude/backlog.md`, sans rien coder ni modifier les sources.

**Sources** (`STORIES_SOURCE` dans `stack.md`, plusieurs possibles, séparées par des virgules) :

- un fichier contenant plusieurs stories : chaque titre contenant un identifiant (`### US-01 · Créer une salle`) ouvre une story, les titres sans identifiant sont des epics ;
- un dossier ou un motif (`docs/stories/`, `specs/**/*.story.md`) : une story par fichier ;
- `mcp:<outil>:<référence>` (Notion, Monday, Wrike…) : lu par le MCP correspondant s'il est configuré.

Format d'identifiant : `STORIES_ID` (expression régulière, défaut `[A-Z]+-[0-9]+`).

**Ce que produit l'agent `backlog`** :

- pour chaque story : ce qu'elle fournit, ce qu'elle requiert, ses dépendances (écrites ou déduites, avec la raison), les règles transverses concernées, son état d'après le code (`fait`, `partiel`, `à faire`, avec la preuve) et si elle est prête ;
- l'ordre de réalisation (tri sur les dépendances, puis priorisation de l'équipe, puis ordre des epics) ;
- les problèmes : cycles, prérequis que personne ne fournit, priorisation qui place une story avant sa dépendance, recouvrements, stories sans critères ou trop grosses, identifiants en double ;
- le contexte partagé (glossaire, règles transverses, pistes techniques), référencé pour être transmis au `planner`.

Les questions sont triées comme pour `/story` (voir plus bas). L'orchestrateur te présente hypothèses, problèmes, ordre et prochaine story prête, puis propose de committer `.claude/backlog.md`.

**`/story US-10`** : prend la story dans sa source avec son contexte (règles, glossaire, fiche du backlog), refuse de partir sans `/backlog`, et demande quoi faire si une dépendance n'est pas `fait`. Il passe l'état à `en cours` puis `fait`, et indique à la fin la prochaine story prête.

## Déroulé d'une story

```
/story ─► planner ─► reviewer (revue du plan, 1 reprise au plus)
              │
              ▼  [toi : questions majeures, points ouverts, validation du plan et des hypothèses]
              │
              ▼  branche story/<slug>
        pour chaque tâche T1, T2… :
          tester (tests rouges) ─► reviewer (revue des tests) ─► tests figés
          dev ─► tests + analyse ─► reviewer ─► commit de la tâche
            ▲                          │
            └── points bloquants ◄─────┘
              │ 2 échecs du dev
              ▼
          senior-dev (Sonnet) reprend la tâche, une fois
              │ 2 nouveaux échecs, même erreur deux fois, plan flou…
              ▼
          planner en tech lead : CORRIGER_PLAN | REDECOUPER | INDICATION | BLOQUER
          (2 escalades au plus par tâche, puis arrêt et question à toi)
              │
              ▼
        knowledge (capitalise dans knowledge.md) ─► commit
              │
              ▼
        rapport ─► [toi : validation des hypothèses, squash proposé]
```

1. **Plan.** Le `planner` lit `stack.md` et le code, reformule la story en critères d'acceptation (C1, C2…) et la découpe en tâches (T1, T2…) assez petites pour un `dev` sur Haiku limité à 80 tours : une classe ou quelques méthodes, avec une interface complète, pour que le `dev` n'ait aucun choix de conception à faire. Il écrit `.claude/work/plan.md` : critères, contexte, hypothèses, tâches avec fichiers, interface exacte et tests prévus.
2. **Questions, en amont.** Le `planner` pose en une fois toutes les questions, y compris celles qu'auraient le `tester` et le `dev`, chacune avec une réponse par défaut. L'orchestrateur les trie :
   - **majeures** (règle métier, droits, données, comportement visible, interface publique, story trop grosse) : posées à toi ;
   - **mineures** (nommage, message, cas improbable, choix interne réversible) : tranchées par l'orchestrateur et notées dans la section `Hypothèses` du plan ;
   - dans le doute : majeure.
3. **Revue du plan, puis validation.** Le `reviewer` confronte le plan à la story (`REVUE_PLAN`) : exigence ou cas limite oublié, interface trop floue pour Haiku, tâche trop grosse, contradiction avec une décision métier, hypothèse qui devrait être une question. S'il bloque, le plan repart une fois au `planner`, puis est relu une dernière fois. Ensuite seulement, l'orchestrateur te présente les points encore ouverts, les critères, hypothèses et tâches, et attend ton accord. Puis il crée la branche `story/<slug>` (arbre de travail propre exigé).
4. **Par tâche :**
   - le `tester` écrit les tests, qui doivent échouer pour la bonne raison ;
   - le `reviewer` relit les tests avant tout code (`REVUE_TESTS`) : critère ou cas sans test, test qui passerait avec un code vide ou faux, écart avec l'interface du plan, test non déterministe. Refus renvoyés au `tester` ; au deuxième refus, escalade vers le `planner`. Les tests sont ensuite figés par empreinte (`tests-guard.sh`) ;
   - le `dev` implémente sans pouvoir toucher aux tests ; l'orchestrateur lance tests, analyse statique, analyse de sécurité (`SECURITY_CMD`, Psalm taint), contrôles qualité et, si configuré, Infection ;
   - le `reviewer` relit le diff : points bloquants (bug, faille, N+1, critère non couvert, test qui ne vérifie rien, hors périmètre) renvoyés au `dev` ; remarques non bloquantes (code mort, lisibilité, refactoring) gardées pour le rapport ; le style est laissé au formateur ;
   - tâche approuvée : un commit `Tn : <titre>` ;
   - **escalade** : l'orchestrateur ne juge rien lui-même et compte les échecs par tâche. Au deuxième échec du `dev` (tests, analyse ou refus du reviewer), le `senior-dev` sur Sonnet reprend la tâche, une seule fois, en partant du code existant ; il diagnostique d'abord la cause et peut répondre `PLAN_A_REVOIR`. L'orchestrateur rappelle ensuite le `planner`, qui joue le tech lead, si le `senior-dev` échoue deux fois à son tour ou signale un plan à revoir, mais aussi directement, sans passer par le `senior-dev`, quand la même erreur revient deux fois de suite, que les tests sont refusés deux fois, qu'un agent signale un plan incohérent ou que le `dev` doit sortir des fichiers de sa tâche. Le `planner` corrige seulement le plan et répond `CORRIGER_PLAN` (reprise aux tests), `REDECOUPER` (diff mis de côté par `git stash`, nouvelles tâches), `INDICATION` (une piste, un seul tour de plus) ou `BLOQUER` (question à toi). Après deux escalades sur la même tâche, ou avant une action irréversible, l'orchestrateur s'arrête et te demande.
5. **Capitalisation.** L'orchestrateur tient pendant la story un journal des incidents (`.claude/work/journal.md` : échecs de tests, refus du reviewer, tâches redécoupées, questions et réponses). À la fin, l'agent `knowledge` en tire ce qui fera gagner du temps aux stories suivantes et l'écrit dans `.claude/knowledge.md` (carte du code, patterns, pièges, règles issues des reviews, décisions métier), en fusionnant plutôt qu'en empilant. Il remplace aussi le `Fournit` de la fiche du backlog par ce que le code livre réellement. Une entrée par ligne (`- date · story · constat → règle`), 30 au plus par section, jamais de code.

   **Un fichier de connaissances par agent.** `knowledge.md` est la source unique : c'est le seul fichier que l'agent `knowledge` écrit et que tu corriges. Sous chaque titre, une ligne `<!-- pour : … -->` (l'index) dit quels agents reçoivent la section ; une leçon qui concerne d'autres agents porte une étiquette `- [pour: dev, tester] …`. Elle n'est écrite qu'une fois : `.claude/scripts/knowledge.sh` la recopie dans l'extrait de chaque destinataire, `.claude/knowledge/<agent>.md`, régénéré à chaque lancement d'agent : le hook `SubagentStart` (`hooks/knowledge-inject.sh`, déclaré dans `settings.json`) l'injecte au démarrage de `planner`, `tester`, `dev`, `senior-dev` et `reviewer`. Si le hook n'a rien injecté (PHP absent, ancienne version de Claude Code), l'agent lance lui-même `knowledge.sh pour <agent>` ; `knowledge.sh build` régénère tous les extraits. Une correction de la source se retrouve donc partout. Les extraits sont ignorés par git ; ouvre-les pour voir exactement ce que lit chaque agent. Répartition par défaut :

   | Section | Agents |
   |---|---|
   | Carte du code | `planner`, `dev`, `senior-dev` |
   | Patterns à réutiliser | `dev`, `senior-dev`, `reviewer` |
   | Pièges | tous sauf `planner` ; en pratique, chaque piège est étiqueté |
   | Règles issues des reviews | `reviewer`, `dev`, `senior-dev` |
   | Décisions métier | `planner`, `tester`, `reviewer` |

   Les anciennes étiquettes `[dev]` et `[test]` restent comprises, et un `knowledge.md` sans lignes `pour :` (projet existant) suit cette répartition.
6. **Rapport.** En tête, les hypothèses à valider après coup ; puis tâches faites, fichiers, état des tests et de l'analyse, points ouverts et remarques non bloquantes. Le squash de la branche est proposé, jamais fait sans accord.
7. **Historique.** Après le rapport, l'orchestrateur archive le plan, les notes du planner, le journal, le rapport de mutation et le rapport final dans `.claude/work/stories/<slug>/`, un dossier par story (ignoré par git). C'est pour toi seulement : aucun agent ne le relit, seul `knowledge.md` transmet les leçons d'une story à l'autre. Une story interrompue est archivée au début de la suivante, suffixée `-interrompue`. Purge ce dossier de temps en temps.

## Agents

| Agent | Rôle | Écrit | Modèle |
|---|---|---|---|
| `planner` | critères, découpage, interface, hypothèses ; tech lead en escalade | `.claude/work/` seulement | opus, effort high, 40 tours |
| `tester` | tests de la tâche courante, en rouge | `TEST_DIR` seulement | haiku, effort medium, 60 tours |
| `dev` | code de production de la tâche courante | tout sauf `TEST_DIR`, `composer.*`, `.claude/` | haiku, effort medium, 80 tours |
| `senior-dev` | reprend une tâche après deux échecs du `dev`, diagnostic d'abord | comme `dev` | sonnet, effort high, 60 tours |
| `reviewer` | revue du plan, revue des tests, relecture du diff (bloquant ou non) | rien | sonnet, effort high, 40 tours |
| `backlog` | dépendances, ordre et état de toutes les stories | `.claude/backlog.md`, `.claude/work/` | opus, effort high, 40 tours |
| `knowledge` | capitalise en fin de story ce qui servira aux suivantes | `.claude/knowledge.md`, `Fournit` du backlog, `.claude/work/` | sonnet, effort medium, 30 tours |

Ces réglages sont dans l'en-tête de chaque agent ; `effort`, `maxTurns` et `hooks` demandent une version récente de Claude Code.

Répartition des coûts : Opus réfléchit (plan, backlog, arbitrage des blocages), Sonnet contrôle (revues) et dépanne (`senior-dev`), Haiku exécute (tests et code de tâches très cadrées). Si Haiku échoue trop souvent sur ton projet, repasse `tester` ou `dev` sur `sonnet` dans leur en-tête.

L'orchestrateur (la commande `/story`) ne code jamais : il délègue, lance les vérifications et te parle. Les sous-agents repartent sans mémoire à chaque appel ; tout passe par le plan et les messages de l'orchestrateur.

## Garde-fous

- **Tests figés** : après le `tester`, une empreinte des tests est enregistrée ; toute modification par le `dev` est détectée et annulée.
- **Chemins** (`hooks/guard-path.sh`) : refuse les `Write`/`Edit` hors du périmètre de chaque agent. Les écritures par Bash lui échappent : l'empreinte reste le contrôle de référence.
- **Commandes dangereuses** (`hooks/block-dangerous.sh`) et `permissions.deny` : pas de `git push`, `git reset --hard`, `git clean`, ni lecture de `.env`.
- **Formatage** (`hooks/format-php.sh`) : formateur et contrôle de syntaxe après chaque écriture PHP.
- **Review externe** : par un modèle d'un autre éditeur via OpenRouter si `OPENROUTER_API_KEY`, `jq` et `curl` sont présents (`REVIEW_MODEL`, défaut `openai/gpt-5.3-codex`), sinon par Claude (`REVIEW_MODE: claude`). Cela ne concerne que la relecture du code : les revues du plan et des tests sont toujours faites par le `reviewer` Claude. Le diff relu inclut les fichiers non suivis et exclut `.env*`, clés, `*.lock` et `.claude/`.
- **Cribelo** (optionnel) : bloque un `git merge` vers main, `gh pr create` ou `glab mr create` lancé par Claude si le temps de relecture de la branche dépasse la limite (`FAIL_OVER` dans `.claude/cribelo-gate.conf`). Ne bloque pas les commandes tapées à la main. Étape sautée si cribelo est absent (installation proposée) ou si le projet n'a ni Go, PHP, Python, Rust, TypeScript, Java ni C#.

## Fichiers posés dans le projet

| Fichier | À la réinstallation |
|---|---|
| `.claude/agents/`, `commands/`, `hooks/`, `scripts/` | mis à jour ; copie `.bak` s'ils ont été modifiés localement |
| `.claude/stack.md` | jamais écrasé ; lignes `À REMPLIR` préremplies par `stack-detect.sh` ; `stack.md.new` et diff si le modèle a de nouvelles clés |
| `.claude/knowledge.md` | jamais modifié (complété par l'agent `knowledge`) ; à committer |
| `.claude/settings.json` | fusionné (hooks et `permissions.deny`, avec `php`) |
| `.claude/cribelo-gate.conf` | conservé avec sa limite sans option ; changé par `--cribelo=<durée>`, retiré par `--no-cribelo` |
| `.claude/.pipeline-manifest` | empreintes des fichiers posés, pour repérer les modifications locales |
| `.claude/work/` | plan et fichiers de travail, ignoré par git |
| `.claude/backlog.md` | créé par `/backlog`, pas par l'installeur ; à committer |

Le script est idempotent : le relancer sans changement de template ne modifie rien.

## Stories en parallèle : /plan-lots

Deux façons de travailler, au choix à l'usage : `/story <ID>` story par story, ou `/plan-lots` pour lancer en parallèle toutes les stories pas encore faites.

1. `/plan-lots [IDs]` lit `.claude/backlog.md`, retient les stories `à faire` prêtes, construit les dépendances (`Dépend de`, une dépendance `fait` ne bloque pas) et compare les `Zones touchées` pour repérer les conflits de fichiers. Il propose des lots (lot 1 : parallélisable tout de suite, lot 2 : attend le lot 1…), en séquentiel au moindre doute, explique ses choix et **attend ta validation**.
2. `.claude/scripts/run-lots.sh start <ID>...` crée pour chaque story un worktree (`../<projet>-wt/<id en minuscules>`, ex. `us-10`) et une branche `story/<id>`, puis lance `claude -p "/story <ID>"` en arrière-plan avec `STORY_HEADLESS=1` et un `--session-id` connu. Journaux : `.claude/work/lots/`. `run-lots.sh status` montre l'état, `run-lots.sh resume <ID> "<réponses>"` reprend la session (en remettant `STORY_HEADLESS=1`).
3. En mode `STORY_HEADLESS=1`, `/story` n'attend personne : il écrit ses questions dans `.claude/work/questions.md` du worktree, passe `.claude/work/status` à `blocked` et termine. Chaque session s'arrête une première fois sur la validation de son plan ; l'orchestrateur te présente tous les plans et questions d'un coup, puis relance. Sans la variable, `/story` se comporte comme avant.
4. En fin de lot, l'orchestrateur te montre les rapports, fusionne les branches une par une, lance les tests après chaque fusion, met `.claude/backlog.md` à jour (états écrits seulement sur la branche principale, pour éviter les conflits). Chaque session a écrit ses apprentissages dans `.claude/work/knowledge-delta.md` de son worktree au lieu de toucher `knowledge.md` ; l'agent `knowledge` les fusionne en une fois (mode `merge`), puis l'orchestrateur propose le lot suivant, qui part de ces connaissances.

Les outils nécessaires sont autorisés d'avance par `run-lots.sh` (`--allowedTools` : édition, git, commandes de `stack.md`) ; `git push` et le reste restent bloqués par les hooks et `permissions.deny`. Pour reprendre une session à la main, ouvre le worktree (`cd <worktree> && claude --resume <session-id>`).

## Cursor

Même pipeline, installé dans `.cursor/` à partir de `templates/pipeline/cursor/`. Dans Cursor, les commandes sont des skills (`/stack-init`, `/backlog`, `/story`, `/plan-lots`) et les sous-agents sont `.cursor/agents/` (`planner`, `tester`, `dev`, `senior-dev`, `reviewer`, `backlog`, `knowledge`). Le déroulé est le même (revue du plan, revue des tests, escalade `dev` → `senior-dev` → `planner`, historique par story, connaissances par agent dans `.cursor/knowledge/`), avec deux différences :

- **Modèles** : chaque sous-agent est en `inherit` (le modèle de la conversation) ; la répartition Opus / Sonnet / Haiku de Claude Code n'est pas reprise. Pour économiser, choisis toi-même un modèle par agent dans leur en-tête.
- **Connaissances** : rien n'est injecté au démarrage ; chaque agent lance `knowledge.sh pour <agent>` lui-même.

Le `reviewer` est en lecture seule.

| Claude Code | Cursor |
|---|---|
| `.claude/commands/*.md` | `.cursor/skills/<nom>/SKILL.md` |
| `.claude/agents/` | `.cursor/agents/` |
| `.claude/settings.json` | `.cursor/hooks.json` |
| `REVIEW_MODE: claude` | `REVIEW_MODE: cursor` (le sous-agent relit le diff) |
| `claude -p` dans `run-lots.sh` | `agent` ou `cursor-agent --print --trust --force` |

Les hooks (`beforeShellExecution`, `preToolUse`, `beforeReadFile`, `afterFileEdit`) bloquent les commandes destructrices et la lecture de `.env`, formatent le PHP, et limitent les écritures de chaque sous-agent selon `.cursor/work/role` (posé au démarrage du sous-agent). Les écritures faites par le shell échappent à ce contrôle : `tests-guard.sh` reste la référence. Les lots parallèles lancent la CLI Cursor ; `git push` reste bloqué par le hook. Reprise manuelle : `cd <worktree> && agent --resume <session-id>`.

## Codex, Mistral Vibe et OpenCode

Variantes **générées** depuis `claude/`, qui reste la seule source : après toute modification de `claude/`, lance `python3 templates/pipeline/gen-harness.py`, qui réécrit `codex/`, `vibe/` et `opencode/`. Ne les modifie pas à la main. Même déroulé que Claude Code (revue du plan et des tests, escalade `dev` → `senior-dev` → `planner`, historique par story, connaissances par agent), sans les lots parallèles (`/plan-lots`, `run-lots.sh`).

| | Codex | Mistral Vibe |
|---|---|---|
| Commandes | skills dans `.agents/skills/`, appelés `$stack-init`, `$backlog`, `$story` | skills dans `.vibe/skills/`, appelés `/stack-init`, `/backlog`, `/story` |
| Sous-agents | `.codex/agents/<agent>.toml` (consignes dans `developer_instructions`) | `.vibe/agents/<agent>.toml` + consignes dans `.vibe/prompts/<agent>.md` |
| Modèles | ligne `model` commentée : à remplir toi-même par agent (sinon celui de la session) ; `model_reasoning_effort` repris | ligne `active_model` commentée : à remplir toi-même |
| Commandes dangereuses | hook `PreToolUse` (`.codex/hooks.json`) | hook `pre_tool` (`.vibe/hooks.toml`, `guard-bash.sh`) |
| Connaissances par agent | hook `SubagentStart` | hook `pre_agent` |
| `REVIEW_MODE` local | `codex` | `vibe` |

Limites, à vérifier sur ta version : les hooks ne sont lus que si le projet est marqué de confiance ; il n'y a pas de limite d'écriture par agent (pas de `guard-path`) : seule l'empreinte des tests (`tests-guard.sh`) protège ; le `reviewer` Codex n'est en lecture seule que par consigne (Vibe lui interdit `write_file` et `edit`) ; pas de `maxTurns` par agent ; le formatage PHP après écriture n'est pas branché. Rien de tout cela n'a encore été essayé en réel.

**Vérifier les variantes** (Python 3.11+, bibliothèque standard seule, rien à installer) :

1. après toute modification de `claude/`, lance `python3 templates/pipeline/gen-harness.py`, puis `python3 templates/pipeline/validate-harness.py` ;
2. avant un commit, lance `python3 templates/pipeline/gen-harness.py --check` : il régénère dans un dossier temporaire et liste les fichiers de `codex/`, `vibe/` et `opencode/` qui diffèrent, manquent ou sont en trop, puis sort en 1 (« relance gen-harness.py »). Il ne modifie rien.

`validate-harness.py` contrôle chaque variante (ou les dossiers passés en argument, ex. `validate-harness.py codex`) : aucun reste de `.claude/`, `CLAUDE_PROJECT_DIR` ou nom de modèle Claude (`$ARGUMENTS` n'est gardé que pour OpenCode), les 7 agents présents, chaque script ou hook cité qui existe et passe `bash -n`, les TOML et JSON valides, les `name` qui correspondent aux fichiers, les en-têtes des skills et des commandes, et le `plugins/bootia.js` passé à `node --check` (avertissement seulement si `node` est absent). Il liste chaque problème avec son fichier et sort en 1. Ses tests sont dans `tests/validate/run.sh`, qui casse volontairement une copie de chaque variante.

**OpenCode** : agents en Markdown dans `.opencode/agents/` (`mode: subagent`), commandes dans `.opencode/commands/` (`/stack-init`, `/backlog`, `/story`, `$ARGUMENTS` comme Claude Code). La répartition des modèles est reprise via le fournisseur Anthropic (`anthropic/claude-opus-5-5`, `-sonnet-5-5`, `-haiku-5-5`), à changer dans l'en-tête si tu passes par un autre fournisseur ; `maxTurns` devient `steps`. Le blocage des commandes dangereuses passe par un plugin (`.opencode/plugins/bootia.js`, événement `tool.execute.before`) qui appelle `block-dangerous.sh`. Pas d'injection des connaissances (aucun événement ne donne le nom du sous-agent) : chaque agent lance `knowledge.sh pour <agent>` lui-même. Aucune permission n'est posée dans les en-têtes, dont le format diffère entre OpenCode V1 et V2 : le `reviewer` n'est en lecture seule que par consigne.
