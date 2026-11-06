# Phalcon

- **Version d'abord.** Phalcon 3, 4 et 5 sont une extension C ; Phalcon 6 est un paquet Composer. Avant d'écrire : `php -r 'echo phpversion("phalcon");'`, sinon `phalcon/phalcon` dans `composer.lock`, sinon la contrainte `ext-phalcon` de `composer.json`. Noter la version dans « Projet ». Beaucoup de classes ont changé de namespace entre 3, 4 et 5 : suivre la version installée. Détails : skill `phalcon`.
- Copier un controller, model, vue et test voisins du même module plutôt qu'écrire de mémoire. Ne jamais inventer une classe `Phalcon\*` : vérifier dans les stubs (`vendor/phalcon/ide-stubs`) ou dans `vendor/phalcon/phalcon`.
- MVC + DI : services enregistrés dans le container et récupérés par le DI, pas de `new` d'infra. Controllers fins, logique dans des services ou des models.
- Routing : annotations ou fichier de routes, un seul style, celui du repo. Multi-module : rester dans le module de la feature.
- Models `Phalcon\Mvc\Model` : relations et validation dans `initialize()` / `validation()`. Requêtes PHQL ou Query Builder avec paramètres liés, jamais de SQL concaténé ni de `new PDO`.
- Vues : Volt ou `.phtml`, selon le repo ; partials et helpers existants. Échapper par défaut. Front (Riot, JS, CSS) : suivre `public/` et les composants en place, pas de nouveau bundler.
- Migrations : outil du repo (Devtools, `phalcon/migrations` ou SQL versionné).
- Tests : PHPUnit ou Codeception avec le bootstrap et le DI **de test**. Suites existantes seulement. Pas d'accès réseau ni de base prod.
- PHPStan avec les stubs de la bonne version majeure (3, 4 et 5) ou le source Composer (6). Ne pas baisser le `level`, pas de baseline ni d'`ignoreErrors` pour un diff.
- Pas de `composer require` sans demande : passer par `install-quality.sh`.
- Interdits : `var_dump()`, `print_r()`, `die()` laissés dans le code.
