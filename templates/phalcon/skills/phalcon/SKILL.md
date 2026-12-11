---
name: phalcon
description: Développe dans un projet Phalcon 3.4 à 6 (controllers, models, PHQL, Volt ou phtml, DI, modules, routing, tests). Utiliser pour toute feature, CRUD, API ou correction dans un projet qui utilise l'extension `phalcon` ou le paquet `phalcon/phalcon`.
---

# Phalcon

## 1. Situer la version

```bash
php -r 'echo phpversion("phalcon") ?: "extension absente", PHP_EOL;'
composer show phalcon/phalcon phalcon/ide-stubs phalcon/devtools phalcon/migrations 2>/dev/null | grep -E '^(name|versions)'
grep -n '"ext-phalcon"' composer.json
php -v | head -1
```

L'extension du poste peut différer de celle de la prod : en cas d'écart, suivre la contrainte de `composer.json` et le signaler.

Puis lire **seulement** la section utile de :

- [references/phalcon-versions.md](references/phalcon-versions.md) : namespaces et API qui changent entre 3, 4, 5 et 6.
- [references/tests.md](references/tests.md) : avant d'écrire un test.

## 2. Repérer le style local

- Bootstrap et services : `public/index.php`, `app/config/services.php`, `app/config/loader.php` ou équivalent. Voir comment le DI est construit et quels services existent.
- Routing : `app/config/router.php` (fichier) ou annotations sur les controllers.
- Un controller, un model, une vue (Volt ou `.phtml`) et un test du même module : les copier.

## 3. Ordre

1. Table et migration avec l'outil du repo.
2. Model : relations, validation, `columnMap` si le repo en utilise.
3. Service dans le DI si I/O ou règle métier.
4. Controller (ACL ou middleware déjà en place), route.
5. Vue Volt ou `.phtml`, messages flash existants.
6. Test : chemin heureux + un cas 403, 404 ou 422.
7. `test-retroaction` → `refactor-retroaction` → PHPStan sur les fichiers touchés → Codeception si HTTP ou UI a changé.

## 4. Vérifier

```bash
vendor/bin/phpunit --filter <NomDuTest>
vendor/bin/codecept run Unit
vendor/bin/phpstan analyse --memory-limit=1G <paths>
php -l <fichier.php>
```

Garder la commande de test du repo (script `composer test`, Makefile) si elle existe.

## Ajouts du projet

Si le fichier `.bootia/local/skills/phalcon.md` existe, lis-le avant de commencer : il complète cette skill et prime sur elle en cas de conflit.
