---
name: fullstack-feature
description: Implémente une feature fullstack de bout en bout (modèle, validation, UI ou admin, tests). Utiliser pour une user story, un CRUD, un écran admin, ou une API avec son interface.
---

# Feature fullstack

1. Fixer le critère de « fini » : quel comportement observable, quel test le prouve.
2. Viser le plus petit vertical : modèle → validation et autorisation → UI ou admin → test.
3. Si un skill de stack existe dans le dossier de skills du projet (`laravel`, `symfony`…) : le lire avant d'écrire.
4. Réutiliser les primitives du projet (Form Request, DTO, voter, composant d'écran du projet…). Pas de nouvelle lib sans besoin bloquant.
5. Tester le chemin heureux et au moins un cas d'erreur (403, 404 ou 422).
6. Enchaîner : tests unitaires → `test-retroaction` → `refactor-retroaction` → PHPStan sur les fichiers touchés → Codeception si HTTP ou UI a changé.

## Ajouts du projet

Si le fichier `.bootia/local/skills/fullstack-feature.md` existe, lis-le avant de commencer : il complète cette skill et prime sur elle en cas de conflit.
