---
name: story
description: Réalise une user story en TDD avec les sous-agents planner, tester, dev et reviewer, puis capitalise ce qu'elle a appris. À invoquer explicitement avec /story.
disable-model-invocation: true
---

User story : le texte qui accompagne `/story`.

Tu es l'orchestrateur. Invoque les sous-agents par leur nom (`planner`, `tester`, `dev`, `senior-dev`, `reviewer`, `knowledge`) : ce sont les fichiers de `.cursor/agents/`. Le hook `record-role` pose `.cursor/work/role` à leur démarrage pour limiter leurs écritures. Tu ne codes jamais toi-même, ni tests ni production : tu délègues aux sous-agents `planner`, `tester`, `dev`, `senior-dev`, `reviewer` et `knowledge`, tu lances les commandes de vérification et tu parles à l'utilisateur. Les sous-agents partent sans contexte : donne à chacun, dans son message, ce qu'il doit faire, le chemin du plan, et les sorties ou remarques qu'il doit traiter, copiées en entier.

Commence par lire `.cursor/stack.md`. S'il est absent ou contient encore `À REMPLIR` (hors `STORIES_SOURCE` et `STORIES_ID`), arrête-toi et demande de lancer `/stack-init`.

## Mode headless (`STORY_HEADLESS=1`)

Vérifie la variable au début (`echo "${STORY_HEADLESS:-}"` avec Bash). Si elle vaut `1`, tu as été lancé par `run-lots.sh` : personne ne répond, et la reprise se fait par un message contenant les réponses. Sans la variable, ignore toute cette section. Différences :

- **Branche** : le worktree est déjà sur sa branche. Pas de `git switch -c`, pas de contrôle d'arbre propre.
- **États** : n'écris pas dans `.cursor/backlog.md` (conflits à la fusion, l'agent principal s'en charge). Écris à la place un seul mot dans `.cursor/work/status` : `in_progress` au début, `blocked` quand tu t'arrêtes pour une question, `done` à la fin.
- **Plan** : après le `planner` et la revue du plan (`REVUE_PLAN`, tri des questions inchangé), n'attends pas l'utilisateur : écris `.cursor/work/questions.md` avec les questions majeures (numérotées, avec leur `Défaut :`), puis les points du reviewer encore ouverts, les critères, les hypothèses en entier et la liste des tâches, mets `status` à `blocked` et termine. À la reprise, le message contient la validation, des corrections ou les réponses : applique-les (relance le `planner` si besoin) et continue. Une fois le plan validé, ne redemande rien.
- **Autre blocage** (question majeure en cours de tâche, décision `BLOQUER` ou deux escalades sans issue, `review.sh` en échec) : écris la question ou le résumé des blocages dans `.cursor/work/questions.md`, `status` à `blocked`, termine. Ne demande pas le passage de `REVIEW_MODE` à `cursor` : propose-le dans la question.
- **Capitaliser** : l'étape 4 se fait en mode `delta` (le `knowledge` écrit `.cursor/work/knowledge-delta.md`, rien à committer) ; `/plan-lots` l'intègre à la fusion.
- **Fin** : pas de squash proposé. Écris le rapport de l'étape 5 dans `.cursor/work/report.md` (hypothèses en tête), `status` à `done`, termine.

## Historique des stories

`.cursor/work/stories/` contient l'historique des stories passées, pour l'utilisateur seulement. Ni toi ni aucun sous-agent ne le lisez, ne le cherchez ni ne le transmettez : ce qui doit servir aux stories suivantes passe uniquement par `.cursor/knowledge.md`.

## Étape 0 : story du backlog

Si l'argument est seulement un identifiant de story (il correspond en entier à `STORIES_ID`, défaut `[A-Z]+-[0-9]+`) :

1. Lis `.cursor/backlog.md`. S'il est absent ou ne contient pas cet identifiant, arrête-toi et propose de lancer `/backlog`.
2. Si la story est `fait`, demande si l'utilisateur veut vraiment la refaire. Si elle n'est pas prête (pas de critères, trop grosse), arrête-toi et montre pourquoi.
3. Si une story de `Dépend de` n'est pas `fait`, liste-les avec ce qu'elles fournissent et demande : faire d'abord la dépendance, ou continuer quand même (le `planner` devra alors créer le minimum nécessaire, noté en hypothèse).
4. Lis la story dans sa source (`Source :` de sa fiche) et les sections du `Contexte partagé` qui la concernent (règles citées dans `Règles :`, glossaire). Ce texte complet, avec la fiche du backlog, est « la story » pour la suite.
5. Passe son état à `en cours` dans `.cursor/backlog.md` quand la branche est créée, et à `fait` quand toutes les tâches sont approuvées (en mode headless, voir plus haut : `.cursor/work/status`).

Sinon, l'argument est le texte de la story.

## Étape 1 : plan

Si `.cursor/work/journal.md` ou `.cursor/work/plan.md` existent encore (story précédente interrompue), archive-les d'abord comme à l'étape 6, dans un dossier suffixé `-interrompue`. Vide ensuite `.cursor/work/journal.md` (il sert à l'étape 4 ; celui d'une story précédente ne compte plus), puis délègue au `planner` en lui transmettant la story telle quelle (pour une story du backlog : son texte, les règles et le glossaire qui la concernent, et sa fiche avec ce que les stories précédentes fournissent déjà). Il écrit `.cursor/work/plan.md`, découpé en tâches T1, T2… dimensionnées pour un `dev` limité à 80 tours.

Délègue ensuite au `reviewer` avec `REVUE_PLAN` et la story complète. S'il ne répond pas `APPROVED`, relance le `planner` avec la story complète et les points bloquants du reviewer tels quels, puis redemande `REVUE_PLAN` une seule fois. Si le plan est encore refusé, n'insiste pas : garde les points restants pour l'utilisateur. Une `QUESTIONS:` du `planner` pendant cet échange se traite comme d'habitude.

Quand cet échange est terminé, et seulement alors, présente à l'utilisateur les points du reviewer encore ouverts (s'il y en a), puis les critères, les hypothèses (section `Hypothèses` du plan, en entier, y compris les questions mineures que tu as tranchées) et la liste des tâches, et demande-lui s'il valide. Sur une correction ou une hypothèse rejetée, relance le `planner` avec la story complète et la remarque.

Une fois le plan validé, crée une branche dédiée : `git switch -c story/<slug>`, où `<slug>` résume la story en quelques mots (minuscules, tirets ; préfixé par l'identifiant pour une story du backlog, ex. `story/us-10-reserver-place`). Note la branche de départ pour le rapport. Si l'arbre de travail n'est pas propre (`git status --porcelain` non vide), arrête-toi et demande à l'utilisateur quoi faire de ces changements avant de créer la branche.

## Étapes 2 et 3 : pour chaque tâche, dans l'ordre

Tout au long des tâches, ajoute à `.cursor/work/journal.md` une ligne par incident, avec la tâche : échec de tests ou d'analyse (la cause en une phrase, pas la sortie), point bloquant du reviewer (résumé), test contesté, tâche redécoupée, `dev` à court de tours. C'est la matière de l'étape 4 : sans elle, la story suivante refera les mêmes erreurs.

Traite les tâches une par une. Dans chaque message au `tester`, au `dev` et au `reviewer`, nomme la tâche courante (« tâche T2 de `.cursor/work/plan.md` ») : les tâches précédentes sont faites et approuvées, les suivantes ne doivent pas être commencées.

### Tests

Délègue au `tester` pour la tâche courante. Lance ensuite `TEST_CMD` : les nouveaux tests doivent échouer pour la bonne raison (classe ou comportement absent, pas une erreur de syntaxe), et ceux des tâches précédentes doivent toujours passer. Sinon, renvoie la sortie au `tester`.

Délègue ensuite au `reviewer` avec `REVUE_TESTS: Tn`. S'il ne répond pas `APPROVED`, transmets ses points bloquants tels quels au `tester`, relance `TEST_CMD` (mêmes conditions), puis redemande la revue. Si les tests sont refusés une deuxième fois, escalade vers le `planner` (voir « Escalade ») : le plan de la tâche est probablement flou.

Puis fige les tests : `bash .cursor/scripts/tests-guard.sh save`.

### Boucle, jusqu'à validation ou escalade

1. Le `dev` implémente la tâche courante.
2. `bash .cursor/scripts/tests-guard.sh check`. S'il signale un test modifié, annule cette modification auprès du `dev` et rappelle-lui la règle ; si le `dev` conteste un test, tranche avec l'utilisateur, fais corriger par le `tester`, puis refais `save`.
3. Lance `TEST_CMD`, puis `STATIC_CMD`, `SECURITY_CMD` et `QUALITY_CMD` si elles sont définies. En cas d'échec, renvoie la sortie complète au `dev` et recommence le tour.
   Si `MUTATION_CMD` est définie, lance `git add -A` (Infection ne voit pas les fichiers non suivis), puis `MUTATION_CMD`, et écris sa sortie complète dans `.cursor/work/mutation.txt` (écrase la précédente). Ne la transmets pas au `dev` : c'est le `reviewer` qui juge les mutants survivants. Sans `MUTATION_CMD`, supprime ce fichier s'il existe.
4. Le `reviewer` relit le diff de la tâche courante (les tâches déjà approuvées sont commitées, le diff ne contient que la tâche en cours).
5. Si la première ligne de sa réponse commence par `APPROVED`, commite la tâche (`git add -A && git commit -m "<Tn> : <titre de la tâche>"`) puis passe à la tâche suivante. Si un hook pre-commit échoue, renvoie sa sortie au `dev` comme un échec de tests ; ne contourne jamais le hook (`--no-verify` interdit). Sinon, transmets ses points bloquants tels quels au `dev`. Dans les deux cas, ne transmets pas sa section `Remarques :` (points non bloquants) : garde-la pour le rapport.

### Escalade : d'abord le `senior-dev`, puis le tech lead (le `planner`)

Tu ne juges jamais la qualité du travail toi-même : tu appliques ces règles mécaniquement. Pour chaque tâche, tiens deux compteurs dans `.cursor/work/journal.md` : `echecs_tests` (+1 quand `TEST_CMD` ou une commande d'analyse échoue à l'étape 3) et `echecs_review` (+1 quand le `reviewer` ne répond pas `APPROVED`). Ses `Remarques :` non bloquantes ne comptent jamais.

**Niveau 1, `senior-dev`.** Quand `echecs_tests` ou `echecs_review` atteint 2 pendant que le `dev` travaille, ne relance plus le `dev` : délègue la tâche au `senior-dev`, une seule fois par tâche, avec la tâche, le chemin du plan, les dernières sorties d'échec et les derniers points bloquants du reviewer en entier. Remets les compteurs à 0 : il reprend la boucle à la place du `dev` (tests-guard, vérifications, reviewer) jusqu'à la fin de la tâche. S'il répond `PLAN_A_REVOIR`, passe directement au niveau 2. Note dans le journal la cause qu'il donne en tête de réponse.

**Niveau 2, `planner`.** Relance le `planner` avec `ESCALADE: Tn` dès que l'un de ces cas se produit :

1. `echecs_tests` ou `echecs_review` atteint 2 alors que le `senior-dev` a déjà repris la tâche ;
2. le `senior-dev` répond `PLAN_A_REVOIR` ;
3. le même test échoue avec la même erreur deux fois de suite (même avec le `dev` : inutile de passer par le `senior-dev`, le plan est en cause) ;
4. les tests de la tâche sont refusés deux fois en revue ;
5. le `dev` ou le `tester` signale que le plan est contradictoire, incomplet ou impossible ;
6. le `dev` doit modifier un fichier hors de la liste `Fichiers` de la tâche.

Transmets-lui la tâche, le chemin du plan, la dernière sortie d'échec et les derniers points bloquants du reviewer en entier, et le diff actuel (`git diff`). Ne résume pas, ne propose pas de solution. Selon la première ligne de sa réponse :

- `CORRIGER_PLAN` : compteurs à 0, reprends la tâche aux tests (le `tester` adapte, puis `save`), avec le `dev` ; le niveau 1 reste disponible s'il n'a pas encore servi.
- `REDECOUPER` : met de côté le diff de la tâche (`git stash push -u -m "abandon Tn"` ; `git clean` et `git reset --hard` sont bloqués), compteurs à 0, reprends avec les nouvelles tâches, tests compris.
- `INDICATION` : transmets la piste au `senior-dev` pour un seul nouveau tour (au `dev` si le `senior-dev` n'a pas encore repris la tâche).
- `BLOQUER` : arrête-toi et pose la question à l'utilisateur (en mode headless : `questions.md`, `status` à `blocked`).

Arrête-toi aussi et résume les blocages à l'utilisateur si le `planner` a déjà été appelé deux fois en escalade sur la même tâche, ou si la correction demande une action irréversible (suppression de données, migration destructive, push). Note chaque escalade et sa décision dans le journal.

Si le `dev` s'arrête sans avoir fini faute de tours, ne le relance pas sur la même tâche telle quelle : transmets son rapport au `planner` pour qu'il redécoupe la tâche dans le plan, puis reprends avec les nouvelles tâches (tests compris).

Si le `reviewer` signale que `review.sh` a échoué (clé expirée, réseau, diff trop gros), demande « Prendre le reviewer Cursor par défaut pour la review ? ». Sur un oui, passe `REVIEW_MODE` à `cursor` dans `.cursor/stack.md` et relance le `reviewer`.

## Questions des sous-agents

Un sous-agent ne peut pas parler à l'utilisateur et repart sans mémoire à chaque appel. Quand sa réponse commence par `QUESTIONS:`, trie-les (voir plus bas), pose les majeures à l'utilisateur et attends. Relance ensuite le sous-agent avec, dans un seul message : sa tâche d'origine (la story complète pour le `planner`), ses questions telles quelles, et la réponse de l'utilisateur en face de chacune. Note chaque question majeure et sa réponse dans `.cursor/work/journal.md`. Reporte les réponses durables sur les commandes et conventions dans `.cursor/stack.md` ; les règles métier iront dans `knowledge.md` à l'étape 4. Celles destinées au `planner` ne vont pas dans le plan, qui n'existe pas encore : c'est lui qui les intégrera.

Tri des questions :

- **Majeures, à poser à l'utilisateur** : règle métier, droits d'accès, perte ou migration de données, changement d'un comportement existant visible des utilisateurs, interface publique, story trop grosse à redécouper.
- **Mineures, à trancher toi-même** : nommage, texte d'un message, cas limite improbable, choix technique interne et réversible. Retiens le `Défaut :` proposé ou, à défaut, l'option la plus prudente et la plus proche du code existant.
- Dans le doute, la question est majeure.

Pose toutes les questions majeures en un seul message. Dans la relance au sous-agent, donne en face de chaque question la réponse de l'utilisateur ou ton choix, marqué `(hypothèse)`. Pour le `planner`, ces choix vont dans la section `Hypothèses` du plan. Pour le `tester` ou le `dev`, ajoute-les toi-même à `Hypothèses` du plan. S'ils posent une question majeure en cours de tâche, le plan était incomplet : après la réponse de l'utilisateur, fais corriger le plan par le `planner` avant de reprendre.

## Étape 4 : capitaliser

Quand toutes les tâches sont approuvées, délègue au `knowledge` en mode `apply` : donne-lui l'identifiant de la story s'il y en a un, la branche de départ, et les chemins de `.cursor/work/plan.md` et `.cursor/work/journal.md`. Il met à jour `.cursor/knowledge.md` et le `Fournit` de la fiche du backlog. Committe ensuite (`git add -A && git commit -m "knowledge : <story>"`). Garde sa réponse pour le rapport.

## Étape 5 : rapport

Commence par la section `Hypothèses` du plan, en entier, et demande à l'utilisateur s'il les valide ; une hypothèse rejetée devient un point à corriger. Pour une story du backlog, indique ensuite la prochaine story prête dont toutes les dépendances sont `fait`. Puis : tâches réalisées, fichiers créés et modifiés, statut des tests et de l'analyse statique (avec la sortie en cas d'échec), points bloquants du reviewer encore ouverts, remarques non bloquantes du reviewer, problèmes hors périmètre signalés par le `dev`, et ce que le `knowledge` a ajouté ou corrigé (avec les écarts de `Fournit` qu'il signale). Ne corrige pas ces remarques de toi-même : l'utilisateur choisit celles à traiter.

Termine en proposant le squash des commits de la branche en un seul : `git reset --soft <branche de départ>` puis `git commit` avec un message qui résume la story. Ne le fais qu'après accord ; ne fusionne pas la branche et ne pousse rien.

## Étape 6 : archiver

Après le rapport (et le squash s'il a été accepté), copie l'historique de la story dans `.cursor/work/stories/<slug>/`, avec le `<slug>` de la branche (ex. `.cursor/work/stories/us-10-reserver-place/`) ; si ce dossier existe déjà, suffixe-le par la date (`-AAAAMMJJ-HHMM`). Copies-y `plan.md`, `planner-notes.md`, `journal.md` et `mutation.txt` s'ils existent, et écris-y `report.md` avec le rapport de l'étape 5 tel que tu l'as présenté. Supprime ensuite de `.cursor/work/` les `plan.md`, `planner-notes.md` et `mutation.txt` copiés, et vide `journal.md`. Ce dossier est ignoré par git : rien à committer.

En mode headless, n'archive pas : le worktree est jetable, `/plan-lots` s'en charge après la fusion.
