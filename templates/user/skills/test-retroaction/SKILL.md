---
name: test-retroaction
description: Lit, diagnostique et corrige après un run de tests unitaires (PHPUnit, Pest, Codeception unit). Utiliser dès qu'un test vient d'être lancé ou a échoué, et avant d'annoncer qu'une feature est finie.
---

# Rétroaction post-tests

Ne pas s'arrêter au résumé vert ou rouge.

1. Lire la sortie complète : assertion, stack, data provider, warnings.
2. Classer chaque échec : **produit**, **test faux** ou **environnement** (DB, cache, config de suite).
3. Corriger la cause. Interdit : `@skip`, `markTestIncomplete`, assertion assouplie, niveau PHPStan baissé.
4. Rejouer le test en échec, puis son fichier, puis la suite unitaire du projet (commande dans `AGENTS.md`).
5. Ensuite seulement : PHPStan sur les fichiers touchés, puis Codeception si un contrat HTTP, un écran admin ou un parcours UI a changé.

## Compte-rendu

```text
OK     : <comportements verts>
Corrigé: <échec> → <cause> → <correctif>
Reste  : <risque non couvert>
Suite  : phpstan <paths> ; codeception <suite minimale ou "non concerné">
```

## Ajouts du projet

Si le fichier `.bootia/local/skills/test-retroaction.md` existe, lis-le avant de commencer : il complète cette skill et prime sur elle en cas de conflit.
