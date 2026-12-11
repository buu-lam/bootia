# Connaissances du projet

Source unique de la mémoire du pipeline d'une story à l'autre, mise à jour en fin de story par l'agent `knowledge`.
Les agents ne lisent jamais ce fichier : chacun lit son extrait généré, `.opencode/knowledge/<agent>.md`, par `.opencode/scripts/knowledge.sh pour <agent>`. Corrige toujours ici, jamais dans les extraits.

Index : sous chaque titre, la ligne `<!-- pour : … -->` dit quels agents reçoivent la section (planner, tester, dev, senior-dev, reviewer). Ne renomme pas les titres.
Une entrée par ligne, commençant par « - » : `- AAAA-MM-JJ · <story> · <constat> → <règle>`.
Pour l'adresser à d'autres agents que ceux de la section, ajoute une étiquette en tête : `- [pour: dev, tester] AAAA-MM-JJ · …`. Une leçon n'est écrite qu'une fois : le script la recopie chez chaque destinataire.
30 entrées au plus par section. Jamais de code : des constats et des règles.

## Carte du code
<!-- pour : planner, dev, senior-dev -->

## Patterns à réutiliser
<!-- pour : dev, senior-dev, reviewer -->

## Pièges
<!-- pour : dev, senior-dev, tester, reviewer -->

## Règles issues des reviews
<!-- pour : reviewer, dev, senior-dev -->

## Décisions métier
<!-- pour : planner, tester, reviewer -->
