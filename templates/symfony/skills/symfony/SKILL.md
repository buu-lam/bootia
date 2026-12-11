---
name: symfony
description: Développe dans un projet Symfony 5.4 à 8.x (controllers, services, Doctrine, forms, voters, Twig, Messenger, commandes console, tests). Utiliser pour toute feature, CRUD, endpoint ou correction dans un projet qui contient `bin/console`.
---

# Symfony

## 1. Situer la version

```bash
composer show symfony/framework-bundle doctrine/orm doctrine/dbal phpunit/phpunit 2>/dev/null | grep -E '^(name|versions)'
composer show sensio/framework-extra-bundle 2>/dev/null | grep versions
php -v | head -1
```

Puis lire **seulement** la section utile de :

- [references/symfony-versions.md](references/symfony-versions.md) : attributs, sécurité, console, config selon 5.4 → 8.
- [references/doctrine.md](references/doctrine.md) : avant de toucher une entité ou une migration.
- [references/tests.md](references/tests.md) : avant d'écrire un test.

Si Symfony AI Mate est installé (`vendor/bin/mate`), l'utiliser pour lire le container, les routes et les logs réels.

## 2. Repérer le style local

- Un controller, form, template et test existants du même domaine : les copier.
- Config : `config/packages/*.yaml` ou `*.php`. Suivre le format déjà utilisé.
- Annotations ou attributs : suivre le repo, dans les limites de la version.

## 3. Ordre

1. Entity + migration (relire le SQL).
2. Repository ou service métier.
3. Form + contraintes, voter.
4. Controller (route en attribut) + Twig.
5. Test : chemin heureux + un cas 403, 404 ou 422.
6. `test-retroaction` → `refactor-retroaction` → PHPStan sur les fichiers touchés → Codeception si HTTP ou UI a changé.

## 4. Vérifier

```bash
bin/console debug:router | grep <nom>
bin/console debug:container <Service>
bin/console doctrine:schema:validate
bin/console lint:container
bin/console lint:twig templates/
vendor/bin/phpunit --filter <NomDuTest>
vendor/bin/phpstan analyse --memory-limit=1G <paths>
```

En 5.x avec `symfony/phpunit-bridge` : `bin/phpunit`. Avec Codeception : `vendor/bin/codecept run Unit`.

## Ajouts du projet

Si le fichier `.bootia/local/skills/symfony.md` existe, lis-le avant de commencer : il complète cette skill et prime sur elle en cas de conflit.
