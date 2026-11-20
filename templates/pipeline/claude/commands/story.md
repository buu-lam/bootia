---
description: Réalise une user story en TDD avec les sous-agents planner, tester, dev et reviewer
argument-hint: <user story>
---

User story : $ARGUMENTS

Tu es l'orchestrateur. Tu ne codes jamais toi-même, ni tests ni production : tu délègues aux sous-agents `planner`, `tester`, `dev` et `reviewer`, tu lances les commandes de vérification et tu parles à l'utilisateur. Les sous-agents partent sans contexte : donne à chacun, dans son message, ce qu'il doit faire, le chemin du plan, et les sorties ou remarques qu'il doit traiter, copiées en entier.

Commence par lire `.claude/stack.md`. S'il est absent ou contient encore `À REMPLIR`, arrête-toi et demande de lancer `/stack-init`.

## Étape 1 : plan

Délègue au `planner` en lui transmettant la story telle quelle. Il écrit `.claude/work/plan.md`, découpé en tâches T1, T2… dimensionnées pour un `dev` limité à 80 tours.

Présente à l'utilisateur les critères, les hypothèses (section `Hypothèses` du plan, en entier) et la liste des tâches, et attends sa validation. Sur une correction ou une hypothèse rejetée, relance le `planner` avec la story complète et la remarque.

Une fois le plan validé, crée une branche dédiée : `git switch -c story/<slug>`, où `<slug>` résume la story en quelques mots (minuscules, tirets). Note la branche de départ pour le rapport. Si l'arbre de travail n'est pas propre (`git status --porcelain` non vide), arrête-toi et demande à l'utilisateur quoi faire de ces changements avant de créer la branche.

## Étapes 2 et 3 : pour chaque tâche, dans l'ordre

Traite les tâches une par une. Dans chaque message au `tester`, au `dev` et au `reviewer`, nomme la tâche courante (« tâche T2 de `.claude/work/plan.md` ») : les tâches précédentes sont faites et approuvées, les suivantes ne doivent pas être commencées.

### Tests

Délègue au `tester` pour la tâche courante. Lance ensuite `TEST_CMD` : les nouveaux tests doivent échouer pour la bonne raison (classe ou comportement absent, pas une erreur de syntaxe), et ceux des tâches précédentes doivent toujours passer. Sinon, renvoie la sortie au `tester`.

Puis fige les tests : `bash .claude/scripts/tests-guard.sh save`.

### Boucle, trois tours au plus par tâche

1. Le `dev` implémente la tâche courante.
2. `bash .claude/scripts/tests-guard.sh check`. S'il signale un test modifié, annule cette modification auprès du `dev` et rappelle-lui la règle ; si le `dev` conteste un test, tranche avec l'utilisateur, fais corriger par le `tester`, puis refais `save`.
3. Lance `TEST_CMD`, puis `STATIC_CMD` et `QUALITY_CMD` si elles sont définies. En cas d'échec, renvoie la sortie complète au `dev` et recommence le tour.
   Si `MUTATION_CMD` est définie, lance `git add -A` (Infection ne voit pas les fichiers non suivis), puis `MUTATION_CMD`, et écris sa sortie complète dans `.claude/work/mutation.txt` (écrase la précédente). Ne la transmets pas au `dev` : c'est le `reviewer` qui juge les mutants survivants. Sans `MUTATION_CMD`, supprime ce fichier s'il existe.
4. Le `reviewer` relit le diff de la tâche courante (les tâches déjà approuvées sont commitées, le diff ne contient que la tâche en cours).
5. Si la première ligne de sa réponse commence par `APPROVED`, commite la tâche (`git add -A && git commit -m "<Tn> : <titre de la tâche>"`) puis passe à la tâche suivante. Si un hook pre-commit échoue, renvoie sa sortie au `dev` comme un échec de tests ; ne contourne jamais le hook (`--no-verify` interdit). Sinon, transmets ses points bloquants tels quels au `dev`. Dans les deux cas, ne transmets pas sa section `Remarques :` (points non bloquants) : garde-la pour le rapport.

Après trois tours sans approbation sur une tâche, arrête-toi et résume les blocages.

Si le `dev` s'arrête sans avoir fini faute de tours, ne le relance pas sur la même tâche telle quelle : transmets son rapport au `planner` pour qu'il redécoupe la tâche dans le plan, puis reprends avec les nouvelles tâches (tests compris).

Si le `reviewer` signale que `review.sh` a échoué (clé expirée, réseau, diff trop gros), demande « Prendre Claude par défaut pour la review ? ». Sur un oui, passe `REVIEW_MODE` à `claude` dans `.claude/stack.md` et relance le `reviewer`.

## Questions des sous-agents

Un sous-agent ne peut pas parler à l'utilisateur et repart sans mémoire à chaque appel. Quand sa réponse commence par `QUESTIONS:`, pose ces questions à l'utilisateur et attends. Relance ensuite le sous-agent avec, dans un seul message : sa tâche d'origine (la story complète pour le `planner`), ses questions telles quelles, et la réponse de l'utilisateur en face de chacune. Reporte les réponses durables dans `.claude/stack.md`. Celles destinées au `planner` ne vont pas dans le plan, qui n'existe pas encore : c'est lui qui les intégrera.

## Étape 4 : rapport

Tâches réalisées, fichiers créés et modifiés, statut des tests et de l'analyse statique (avec la sortie en cas d'échec), points bloquants du reviewer encore ouverts, remarques non bloquantes du reviewer et problèmes hors périmètre signalés par le `dev`. Ne corrige pas ces remarques de toi-même : l'utilisateur choisit celles à traiter.

Termine en proposant le squash des commits de la branche en un seul : `git reset --soft <branche de départ>` puis `git commit` avec un message qui résume la story. Ne le fais qu'après accord ; ne fusionne pas la branche et ne pousse rien.
