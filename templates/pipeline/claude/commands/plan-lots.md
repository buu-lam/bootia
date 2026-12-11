---
description: Découpe les stories à faire en lots parallélisables, puis les lance en parallèle (worktrees) après ta validation
argument-hint: "[IDs à inclure, facultatif]"
---

Stories demandées (toutes les stories `à faire` si vide) : $ARGUMENTS

Tu es l'orchestrateur. Tu ne codes jamais. Tu prépares des lots de stories, tu attends la validation de l'utilisateur, puis tu les fais réaliser en parallèle par des sessions `/story` headless (`.claude/scripts/run-lots.sh`) et tu fusionnes les branches. Pour une seule story à la fois, `/story <ID>` suffit.

Lis `.claude/stack.md` (arrête-toi s'il contient `À REMPLIR`, hors `STORIES_SOURCE` et `STORIES_ID` : `/stack-init`) puis `.claude/backlog.md` (absent : propose `/backlog`). `git status --porcelain` doit être vide, avec `.claude/` et `backlog.md` committés (les worktrees ne voient que le commité) ; sinon arrête-toi.

## 1. Construire les lots

1. Candidates : stories `à faire` (ou `bloqué` / `partiel` sur demande), prêtes, restreintes aux IDs de l'argument s'il y en a. Ignore les `fait` ; signale les non prêtes.
2. Dépendances : `Dépend de` du backlog. Une dépendance `fait` ne bloque pas ; une dépendance hors sélection et non `fait` bloque la story (dis-le).
3. Conflits : compare les lignes `Zones touchées` des fiches (migrations, routes, entités, services partagés, fichiers de config). Au moindre doute de recouvrement, mets les deux stories l'une après l'autre.
4. Lots : lot 1 = stories sans dépendance non faite et sans conflit entre elles ; lot 2 = celles qui attendent le lot 1, etc.

Présente les lots avec, pour chaque story, la raison de sa place (dépendance ou conflit possible), puis **attends la validation**. Ne lance rien avant.

## 2. Lancer un lot

`bash .claude/scripts/run-lots.sh start <ID>...` avec `run_in_background: true` (il attend la fin des sessions ; tu es relancé quand elles ont terminé ou se sont arrêtées). Chaque story a son worktree (`../<projet>-wt/<id en minuscules>`), sa branche `story/<id>` et sa session ; le journal du lot est dans `.claude/work/lots/` du dépôt principal (`<id>.env` donne la ligne `worktree=`, le chemin exact). Les sessions n'ont personne à qui parler : sur un blocage, `/story` écrit `<worktree>/.claude/work/questions.md` et passe `<worktree>/.claude/work/status` à `blocked`.

**`status`, `questions.md` et `report.md` n'existent que dans `<worktree>/.claude/work/`, jamais dans `.claude/work/` du dépôt principal** : lis-les toujours avec ce chemin complet.

Les sessions s'arrêtent toutes une première fois sur la validation de leur plan (`questions.md` : critères, hypothèses, tâches, questions majeures).

## 3. Boucle

`bash .claude/scripts/run-lots.sh status` pour voir l'état. Pour chaque story `blocked`, lis `<worktree>/.claude/work/questions.md` (chemin affiché par `status`). Présente à l'utilisateur, **en un seul message**, toutes les questions et tous les plans en attente (par story), et demande ses réponses. Reprends ensuite chaque story : `bash .claude/scripts/run-lots.sh resume <ID> "<réponses>"` (en arrière-plan ; le script remet `STORY_HEADLESS=1`). Répète jusqu'à ce que toutes les stories du lot soient `done` ou abandonnées (dis lesquelles et pourquoi).

## 4. Fusionner

Quand le lot est terminé, présente les rapports (`<worktree>/.claude/work/report.md` de chaque story : hypothèses, points ouverts, remarques du reviewer) et demande accord. Puis, branche par branche, depuis la branche de départ :

1. `git merge --no-ff story/<id>` (un conflit : arrête-toi et montre-le) ;
2. lance `TEST_CMD`, puis `STATIC_CMD` et `SECURITY_CMD` s'ils sont définis ; en cas d'échec, arrête-toi et montre la sortie ;
3. passe la story à `fait` dans `.claude/backlog.md` et committe ce changement.

Une fois toutes les branches du lot fusionnées, capitalise : délègue au sous-agent `knowledge` en mode `merge`, avec les chemins complets des `<worktree>/.claude/work/knowledge-delta.md` existants (un par story). Il met à jour `.claude/knowledge.md` et les `Fournit` du backlog ; committe (`knowledge : lot <n>`) et présente sa réponse. Le lot suivant partira de ces connaissances : fais-le avant de retirer les worktrees, qui contiennent les deltas.

Ne pousse rien. Avant de retirer les worktrees, archive l'historique de chaque story : copie `plan.md`, `planner-notes.md`, `journal.md`, `mutation.txt` et `report.md` de `<worktree>/.claude/work/` (ceux qui existent) dans `.claude/work/stories/<slug>/` du dépôt principal (suffixé par la date si le dossier existe). Personne ne relit cet historique. Retire ensuite les worktrees fusionnés (`git worktree remove <chemin>`), puis annonce le lot suivant : refais l'étape 1 sur ce qui reste, avec les dépendances désormais `fait`, et demande validation avant de le lancer.
