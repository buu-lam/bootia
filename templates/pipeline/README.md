# Pipeline TDD pour Claude Code

Réalise une user story dans un projet PHP en TDD, avec des sous-agents spécialisés : plan, tests, implémentation, review. Tu n'es sollicité qu'au début (questions et validation du plan) et à la fin (validation des hypothèses et du résultat). Rien n'est fusionné ni poussé.

## Installation

```bash
templates/pipeline/install-pipeline.sh [projet]                  # demande pour le garde-fou Cribelo
templates/pipeline/install-pipeline.sh --cribelo=45m [projet]    # garde-fou sans question, limite 45 min
templates/pipeline/install-pipeline.sh --no-cribelo [projet]     # sans garde-fou (le retire s'il était installé)
```

Sans chemin, le projet est le dossier courant. Puis, dans Claude Code :

1. `/stack-init` : détecte la stack et remplit `.claude/stack.md` (commandes de tests, d'analyse, de formatage, dossier de tests, sources des stories, conventions), en posant ses questions.
2. `/backlog` (facultatif) : analyse toutes les stories et calcule l'ordre de réalisation.
3. `/story <user story>` ou `/story <ID>` : déroule une story, donnée en texte ou prise dans le backlog.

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
/story ─► planner ─► [toi : questions majeures, validation du plan et des hypothèses]
              │
              ▼  branche story/<slug>
        pour chaque tâche T1, T2… :
          tester (tests rouges) ─► tests figés
          dev ─► tests + analyse ─► reviewer ─► commit de la tâche
            ▲                          │
            └── points bloquants ◄─────┘   (3 tours au plus)
              │
              ▼
        knowledge (capitalise dans knowledge.md) ─► commit
              │
              ▼
        rapport ─► [toi : validation des hypothèses, squash proposé]
```

1. **Plan.** Le `planner` lit `stack.md` et le code, reformule la story en critères d'acceptation (C1, C2…) et la découpe en tâches (T1, T2…) assez petites pour un `dev` limité à 80 tours. Il écrit `.claude/work/plan.md` : critères, contexte, hypothèses, tâches avec fichiers, interface exacte et tests prévus.
2. **Questions, en amont.** Le `planner` pose en une fois toutes les questions, y compris celles qu'auraient le `tester` et le `dev`, chacune avec une réponse par défaut. L'orchestrateur les trie :
   - **majeures** (règle métier, droits, données, comportement visible, interface publique, story trop grosse) : posées à toi ;
   - **mineures** (nommage, message, cas improbable, choix interne réversible) : tranchées par l'orchestrateur et notées dans la section `Hypothèses` du plan ;
   - dans le doute : majeure.
3. **Validation.** L'orchestrateur te présente critères, hypothèses et tâches, et attend ton accord. Puis il crée la branche `story/<slug>` (arbre de travail propre exigé).
4. **Par tâche :**
   - le `tester` écrit les tests, qui doivent échouer pour la bonne raison ; ils sont ensuite figés par empreinte (`tests-guard.sh`) ;
   - le `dev` implémente sans pouvoir toucher aux tests ; l'orchestrateur lance tests, analyse statique, analyse de sécurité (`SECURITY_CMD`, Psalm taint), contrôles qualité et, si configuré, Infection ;
   - le `reviewer` relit le diff : points bloquants (bug, faille, N+1, critère non couvert, test qui ne vérifie rien, hors périmètre) renvoyés au `dev`, trois tours au plus ; remarques non bloquantes (code mort, lisibilité, refactoring) gardées pour le rapport ; le style est laissé au formateur ;
   - tâche approuvée : un commit `Tn : <titre>`.
5. **Capitalisation.** L'orchestrateur tient pendant la story un journal des incidents (`.claude/work/journal.md` : échecs de tests, refus du reviewer, tâches redécoupées, questions et réponses). À la fin, l'agent `knowledge` en tire ce qui fera gagner du temps aux stories suivantes et l'écrit dans `.claude/knowledge.md` (carte du code, patterns, pièges, règles issues des reviews, décisions métier), en fusionnant plutôt qu'en empilant. Il remplace aussi le `Fournit` de la fiche du backlog par ce que le code livre réellement. Une entrée par ligne (`- date · story · constat → règle`), 30 au plus par section, jamais de code ; dans *Pièges*, préfixe `[dev]` ou `[test]`. Chaque agent ne lit que ses sections, extraites par `.claude/scripts/knowledge.sh` (un titre introuvable est signalé) :

   | Agent | Sections |
   |---|---|
   | `planner` | Carte du code, Décisions métier |
   | `dev` | Carte du code, Patterns à réutiliser, Pièges `[dev]` |
   | `tester` | Pièges `[test]`, Décisions métier |
   | `reviewer` (et `review.sh`) | Règles issues des reviews, Patterns à réutiliser, Décisions métier, Pièges `[test]` |
6. **Rapport.** En tête, les hypothèses à valider après coup ; puis tâches faites, fichiers, état des tests et de l'analyse, points ouverts et remarques non bloquantes. Le squash de la branche est proposé, jamais fait sans accord.

## Agents

| Agent | Rôle | Écrit | Modèle |
|---|---|---|---|
| `planner` | critères, découpage, interface, hypothèses | `.claude/work/` seulement | opus, effort high, 40 tours |
| `tester` | tests de la tâche courante, en rouge | `TEST_DIR` seulement | sonnet, effort medium, 60 tours |
| `dev` | code de production de la tâche courante | tout sauf `TEST_DIR`, `composer.*`, `.claude/` | sonnet, effort medium, 80 tours |
| `reviewer` | relecture du diff, bloquant ou non | rien | opus, effort high, 40 tours |
| `backlog` | dépendances, ordre et état de toutes les stories | `.claude/backlog.md`, `.claude/work/` | opus, effort high, 40 tours |
| `knowledge` | capitalise en fin de story ce qui servira aux suivantes | `.claude/knowledge.md`, `Fournit` du backlog, `.claude/work/` | sonnet, effort medium, 30 tours |

Ces réglages sont dans l'en-tête de chaque agent ; `effort`, `maxTurns` et `hooks` demandent une version récente de Claude Code.

L'orchestrateur (la commande `/story`) ne code jamais : il délègue, lance les vérifications et te parle. Les sous-agents repartent sans mémoire à chaque appel ; tout passe par le plan et les messages de l'orchestrateur.

## Garde-fous

- **Tests figés** : après le `tester`, une empreinte des tests est enregistrée ; toute modification par le `dev` est détectée et annulée.
- **Chemins** (`hooks/guard-path.sh`) : refuse les `Write`/`Edit` hors du périmètre de chaque agent. Les écritures par Bash lui échappent : l'empreinte reste le contrôle de référence.
- **Commandes dangereuses** (`hooks/block-dangerous.sh`) et `permissions.deny` : pas de `git push`, `git reset --hard`, `git clean`, ni lecture de `.env`.
- **Formatage** (`hooks/format-php.sh`) : formateur et contrôle de syntaxe après chaque écriture PHP.
- **Review externe** : par un modèle d'un autre éditeur via OpenRouter si `OPENROUTER_API_KEY`, `jq` et `curl` sont présents (`REVIEW_MODEL`, défaut `openai/gpt-5.3-codex`), sinon par Claude (`REVIEW_MODE: claude`). Le diff relu inclut les fichiers non suivis et exclut `.env*`, clés, `*.lock` et `.claude/`.
- **Cribelo** (optionnel) : bloque un `git merge` vers main, `gh pr create` ou `glab mr create` lancé par Claude si le temps de relecture de la branche dépasse la limite (`FAIL_OVER` dans `.claude/cribelo-gate.conf`). Ne bloque pas les commandes tapées à la main. Étape sautée si cribelo est absent (installation proposée) ou si le projet n'a ni Go, PHP, Python, Rust, TypeScript, Java ni C#.

## Fichiers posés dans le projet

| Fichier | À la réinstallation |
|---|---|
| `.claude/agents/`, `commands/`, `hooks/`, `scripts/` | mis à jour ; copie `.bak` s'ils ont été modifiés localement |
| `.claude/stack.md` | jamais modifié ; `stack.md.new` et diff si le modèle a de nouvelles clés |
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
