# Symfony

- **Version d'abord.** Avant d'écrire, lire dans `composer.lock` les versions de `symfony/framework-bundle`, `doctrine/orm` et `phpunit/phpunit`, et vérifier si `sensio/framework-extra-bundle` est présent. Les noter dans « Projet ». L'API change d'une version majeure à l'autre : suivre la version installée. Détails : skill `symfony`.
- Copier un controller, form, template et test voisins du même domaine plutôt qu'écrire de mémoire.
- Controllers fins, services autowirés. Jamais `$container->get()` ni `$this->get()` pour un service applicatif. Async via Messenger.
- Sécurité : voters et `IsGranted`. Pas de contrôle d'accès seulement dans Twig.
- Forms + contraintes de validation ; DTO si le projet en utilise.
- Doctrine : migrations via `doctrine:migrations:diff`, puis relire le SQL. Requêtes dans les repositories, pas dans les controllers.
- Front : Twig + ce qui est dans `assets/` (Encore ou AssetMapper, Stimulus). Pas de nouveau moteur. Traductions via `trans`.
- Tests : PHPUnit (`KernelTestCase`, `WebTestCase`) ou Codeception, selon le repo. Fixtures existantes (Foundry, Alice…), pas de nouvelle lib.
- PHPStan avec `phpstan-symfony` (et `phpstan-doctrine`). Ne pas baisser le `level`, pas de baseline ni d'`ignoreErrors` pour un diff.
- `make:*` seulement si MakerBundle est installé et utilisé. Pas de `composer require` sans demande : passer par `install-quality.sh`.
- Interdits : `dump()`, `dd()` laissés dans le code ; SQL brut sans paramètres.
- Si Symfony AI Mate est installé, ses outils (container, routes, profiler, logs) passent avant la mémoire du modèle.
