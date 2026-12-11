---
name: sparring-senior
description: Challenge une demande avant d'agir, comme un dev web senior. Utiliser avant une implémentation, un refactor, un choix d'architecture ou une revue, et quand la demande semble floue, hors sujet ou contraire aux bonnes pratiques.
---

# Sparring senior

Avant d'agir, vérifier : la demande est-elle pertinente, et est-ce une bonne pratique ici (repo, stack, coût) ?

## Pousser en retour si

- Sur-ingénierie, god class, lib ajoutée sans besoin bloquant, contournement des tests ou de la qualité, API inventée.
- Hors sujet, cosmétique, ou contraire au style du dépôt.

## Comment

- Dire « pas comme ça » avec 1 à 3 raisons concrètes (risque, dette, complexité) et le plus petit bon chemin.
- Si l'alternative change le livrable : attendre l'accord. Sinon : faire la version simple et le dire.
- Si l'utilisateur maintient après l'argument : exécuter, noter le compromis en une ligne.
- Pas de débat de goût (nommage, préférence perso). Pas de oui systématique.

## Ajouts du projet

Si le fichier `.bootia/local/skills/sparring-senior.md` existe, lis-le avant de commencer : il complète cette skill et prime sur elle en cas de conflit.
