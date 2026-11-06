# Phalcon 3.4 → 6 : ce qui change pour écrire du code

Règle : suivre la version réellement utilisée. En cas de doute, regarder les `use` du repo, puis les stubs de la même version (`vendor/phalcon/ide-stubs/src`) ou le guide d'upgrade officiel.

| | 3.4 | 4.x | 5.x | 6.x |
|---|---|---|---|---|
| Forme | extension C | extension C (+ extension `psr`) | extension C | paquet Composer en PHP |
| PHP | 5.5–7.3 | 7.2–7.4 | 7.4 / 8.0–8.4 | 8.x |
| Stubs PHPStan | `ide-stubs` v3.4 | `ide-stubs` v4 | `ide-stubs` v5 | pas de stubs : `vendor/phalcon/phalcon` |
| Version en code | `Phalcon\Version::get()` | `Phalcon\Version::get()` | `Phalcon\Support\Version` | voir le paquet |

Phalcon 6 était encore en cours de stabilisation à la date de rédaction : vérifier son état et ses namespaces dans le repo avant d'écrire.

## Classes qui changent de place

| Rôle | 3.4 | 4.x | 5.x |
|---|---|---|---|
| Container | `Phalcon\Di`, `Phalcon\Di\FactoryDefault` | idem | `Phalcon\Di\Di`, `Phalcon\Di\FactoryDefault` |
| Autoloader | `Phalcon\Loader` | `Phalcon\Loader` | `Phalcon\Autoload\Loader` |
| URL | `Phalcon\Mvc\Url` | `Phalcon\Url` | `Phalcon\Mvc\Url` |
| Validation | `Phalcon\Validation` | `Phalcon\Validation` | `Phalcon\Filter\Validation` |
| Validateurs | `Phalcon\Validation\Validator\*` | idem | `Phalcon\Filter\Validation\Validator\*` |
| Security | `Phalcon\Security` | `Phalcon\Security` | `Phalcon\Encryption\Security` |
| Crypt | `Phalcon\Crypt` | `Phalcon\Crypt` | `Phalcon\Encryption\Crypt` |
| Escaper | `Phalcon\Escaper` | `Phalcon\Escaper` | `Phalcon\Html\Escaper` |
| Helpers texte | `Phalcon\Text` | `Phalcon\Helper\Str` | `Phalcon\Support\Helper\Str\*` |
| Tags HTML | `Phalcon\Tag` | `Phalcon\Tag` | `Phalcon\Html\TagFactory` (`Tag` reste, déprécié) |
| Session | `Phalcon\Session\Adapter\Files` | `Phalcon\Session\Manager` + `Adapter\Stream` | idem 4 |
| Logger | `Phalcon\Logger\Adapter\File` | `Phalcon\Logger` + `Adapter\Stream` | `Phalcon\Logger\Logger` + `Adapter\Stream` |
| Cache | `Phalcon\Cache\Backend\*` + `Frontend\*` | `Phalcon\Cache` (PSR-16) + `AdapterFactory` | `Phalcon\Cache\Cache` + `AdapterFactory` |

Les noms exacts varient selon la version mineure : vérifier dans les stubs avant d'écrire un `use`.

## Models

- Nom de table : `getSource()` surchargé (3.4) ; `$this->setSource('table')` dans `initialize()` (4 et +).
- Validation : `validation()` avec `Phalcon\Validation` (3.4, 4) ou `Phalcon\Filter\Validation` (5).
- `find()`, `findFirst()` avec `conditions` + `bind`. Jamais de valeurs concaténées dans `conditions`.
- Query Builder : `$this->modelsManager->createBuilder()`. PHQL : `$this->modelsManager->executeQuery($phql, $bind)`.

## Controllers et routing

- `Phalcon\Mvc\Controller`, accès aux services via `$this->request`, `$this->response`, `$this->di` (ou `getDI()`).
- Routing par fichier (`$router->add()`, groupes) ou par annotations (`Phalcon\Mvc\Router\Annotations`) : un seul style dans un projet.
- Micro applications (`Phalcon\Mvc\Micro`) : handlers et collections, pas de controllers MVC.

## Migrations

- 3.4 : `phalcon/devtools` (`phalcon migration generate/run`).
- 4 et + : paquet `phalcon/migrations` (`vendor/bin/phalcon-migrations`). Suivre ce que le repo utilise, y compris du SQL versionné.
