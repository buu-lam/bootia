# Tests Phalcon selon la version

- Runner : PHPUnit ou Codeception, celui du repo. Suites existantes seulement.
- Bootstrap de test (`tests/bootstrap.php`, `tests/_bootstrap.php`) : il construit un DI **de test**. Ne pas charger les services de prod ni ouvrir de connexion réseau.

## PHPUnit

- Phalcon 3.4 (PHP ≤ 7.3) : PHPUnit 5 à 8. Méthodes `setUp()` sans type de retour en PHPUnit < 8, `setUp(): void` à partir de 8.
- Phalcon 4 : PHPUnit 8 ou 9. Phalcon 5 : PHPUnit 9 à 11 selon PHP. Attributs `#[Test]` et `#[DataProvider]` seulement en PHPUnit 10 et +.
- Pour un test qui a besoin du DI : réutiliser la classe de base de test du repo, sinon créer un `Phalcon\Di\FactoryDefault` (même nom de 3.4 à 5) et y enregistrer des doubles.

## Codeception

- Module du `*.suite.yml` : `Phalcon` (3.4), `Phalcon4`, `Phalcon5`. Il n'y a pas de module officiel pour Phalcon 6 : ne pas en inventer.
- Copier un Cest voisin. Actor `$I` et helpers `_support` existants (REST, PhpBrowser, WebDriver).
- Lancer la plus petite suite utile : `vendor/bin/codecept run Functional tests/Functional/FooCest.php`.

## Données

- Fixtures et dumps du repo (`tests/_data/dump.sql`, fixtures maison). Ne pas en introduire d'autres.
