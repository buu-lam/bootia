---
name: backlog
description: Analyse toutes les user stories (dépendances, ordre, problèmes, avancement) et écrit .cursor/backlog.md. À invoquer explicitement avec /backlog.
disable-model-invocation: true
---

Sources supplémentaires pour cette fois : le texte qui accompagne `/backlog`.

Tu es l'orchestrateur. Tu ne lis pas les stories toi-même en détail : tu délègues l'analyse au sous-agent `backlog` (`.cursor/agents/backlog.md`) et tu parles à l'utilisateur.

Lis `.cursor/stack.md`. Si `STORIES_SOURCE` est absent, vide ou vaut `À REMPLIR`, et qu'aucune source n'est donnée en argument, demande où sont les stories (fichiers, dossiers, motifs, ou `mcp:<outil>:<référence>`), puis écris la réponse dans `STORIES_SOURCE` (et `STORIES_ID` si l'utilisateur précise un format d'identifiant ; sinon `[A-Z]+-[0-9]+`).

## Analyse

Délègue au `backlog` en lui donnant les sources (celles de `stack.md` plus celles de l'argument). Il écrit `.cursor/backlog.md`.

Quand sa réponse commence par `QUESTIONS:`, trie-les :

- **Majeures, à poser à l'utilisateur** : choix métier, prérequis orphelin (qui doit le fournir), inversion de priorisation (quelle story avancer), recouvrement ou contradiction entre stories, découpage d'une story trop grosse.
- **Mineures, à trancher toi-même** : dépendance purement technique et évidente, nommage, ordre entre deux stories indépendantes. Retiens le `Défaut :` proposé.
- Dans le doute, la question est majeure.

Pose les majeures en un seul message, puis relance le `backlog` avec ses questions, la réponse de l'utilisateur ou ton choix marqué `(hypothèse)` en face de chacune.

## Présentation

Présente à l'utilisateur, dans cet ordre :

1. Les hypothèses (section `Hypothèses`, en entier), et demande s'il les valide.
2. Les problèmes, du plus bloquant au moins bloquant.
3. L'ordre de réalisation, et les écarts avec la priorisation de l'équipe s'il y en a une.
4. La prochaine story prête dont toutes les dépendances sont `fait`, à lancer avec `/story <ID>`.

Sur une hypothèse rejetée ou une correction, relance le `backlog` avec la remarque. Une fois validé, propose de committer `.cursor/backlog.md` : `/story` exige un arbre de travail propre et met à jour les états dans ce fichier.

Ne modifie jamais les sources des stories. Si des dépendances déduites seraient utiles dans des sources Markdown, propose d'ajouter une ligne `Dépend de : …` à chaque story concernée, et ne le fais qu'après accord.
