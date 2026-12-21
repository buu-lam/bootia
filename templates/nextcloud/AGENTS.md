# Nextcloud (apps)

- **Version d'abord.** Avant d'écrire, lire dans `appinfo/info.xml` les `min-version` et `max-version` de `<nextcloud>` et de `<php>`, et la version de `@nextcloud/vue` dans `package.json`. Les noter dans « Projet ». Le code doit marcher de la version minimale à la maximale. Détails : skill `nextcloud`.
- Copier un controller, service, mapper, composant et test voisins plutôt qu'écrire de mémoire.
- **API publique seulement** : `OCP\`. Jamais `OC\`, `OC_*`, `\OC::$server` ni les classes d'une autre app sans vérifier qu'elle est activée. Ne jamais inventer une classe : vérifier dans `vendor/nextcloud/ocp`.
- Injection par le constructeur. `OCP\Server::get()` seulement là où l'injection est impossible. Enregistrements dans `AppInfo/Application.php` (`IBootstrap`).
- Controllers fins, logique dans des services. API : `OCSController`. Sécurité par attributs : par défaut une route exige un administrateur et un jeton CSRF ; n'ajouter `NoAdminRequired`, `NoCSRFRequired` ou `PublicPage` que si c'est voulu, puis vérifier dans le service que l'utilisateur a le droit d'accéder à l'objet demandé.
- Base : `QBMapper` et `Entity`, paramètres nommés (`createNamedParameter`), jamais de SQL concaténé. Schéma par migrations (`lib/Migration`, `SimpleMigrationStep`) : ne jamais modifier une migration déjà publiée. Portable entre SQLite, MariaDB, PostgreSQL et Oracle.
- Traductions : `IL10N` en PHP, `t()` et `n()` en JS. `l10n/` est généré (Transifex) : ne pas le modifier à la main.
- En-tête SPDX sur les nouveaux fichiers si le dépôt en a (REUSE).
- Tests : PHPUnit avec `Test\TestCase` ou `PHPUnit\Framework\TestCase`, selon le repo. Ils demandent un serveur, l'app étant dans `<serveur>/apps/<id>`.
- Psalm et PHPStan : ne pas baisser le niveau, pas de nouvelle entrée de baseline ni d'`ignoreErrors` pour un diff.
- PHPMD (`codesize`, `design`) n'est pas un standard Nextcloud : le suivre s'il est installé, sans refactorer le code non touché.
- Pas de `composer require` ni de `npm install` sans demande : passer par `install-quality.sh`.
- Interdits : `var_dump()`, `print_r()`, `die()`, `console.log` laissés dans le code.
