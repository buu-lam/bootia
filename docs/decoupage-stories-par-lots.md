Contexte : dépôt bootia, pipeline TDD pour Claude Code (templates/pipeline). Aujourd'hui, /story orchestre une story (planner, tester, dev, reviewer). Je veux pouvoir, au choix, continuer story par story, ou lancer en parallèle toutes les stories pas encore faites.

Décisions prises :

1. Front matter des stories
   - Ajouter :
     status: todo | in_progress | blocked | done
     depend_de: [US-xx, ...]   (facultatif)
   - /story met à jour status au début (in_progress) et à la fin (done ou blocked), qu'il soit lancé à la main ou par script.

2. Nouvelle commande /plan-lots
   - Lit toutes les stories avec status: todo.
   - Construit l'arbre des dépendances : depend_de explicite, plus son analyse des fichiers/zones probablement touchés.
   - Une dépendance déjà done ne bloque pas.
   - Propose des lots : lot 1 = parallélisable tout de suite, lot 2 attend le lot 1, etc. En cas de doute sur un conflit de fichiers, mettre les stories l'une après l'autre.
   - Explique ses choix et attend ma validation avant de lancer quoi que ce soit.

3. Script run-lots.sh (lancé par l'agent principal via Bash, après validation)
   - Pour chaque story du lot : git worktree + branche dédiée, puis `claude -p "/story US-xx"` en arrière-plan avec `--session-id` connu.
   - Un log par story (identifiant de session, statut, chemin du worktree).
   - Les sessions sont des sessions principales : elles peuvent utiliser les sous-agents (un sous-agent ne peut pas en lancer d'autres).
   - Permissions réglées à l'avance dans settings.json (pas de validation interactive possible).

4. Mode headless de /story
   - Si la variable STORY_HEADLESS=1 est positionnée (seulement par run-lots.sh) : en cas de blocage, /story écrit ses questions dans questions.md du worktree, passe status à blocked et termine la session.
   - Sans la variable : comportement actuel inchangé.

5. Boucle de l'agent principal
   - Surveille les logs et les fichiers questions.md, me pose les questions, puis relance avec `claude -p --resume <session-id> "<réponses>"`.
   - En fin de lot : fusionne les branches une par une, relance les tests après chaque fusion, puis passe au lot suivant.

6. Installation
   - Tout est installé par défaut par install-pipeline.sh (pas d'option --with-parallel). Le choix se fait à l'usage : /story ou /plan-lots.

À faire : lis d'abord l'existant (commands/story, agents, install-pipeline.sh, merge-settings.php, le tri des questions des sous-agents du dernier commit), propose un plan d'implémentation en réutilisant ce qui existe, et attends ma validation avant de modifier les fichiers. Vérifie aussi si l'extension VS Code permet de reprendre une session lancée par script.