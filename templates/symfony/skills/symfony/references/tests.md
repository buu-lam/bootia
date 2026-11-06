# Tests Symfony selon la version

- Runner : PHPUnit (`bin/phpunit` via `symfony/phpunit-bridge` en 5.x, sinon `vendor/bin/phpunit`), ou Codeception si `codeception.yml` existe (suites existantes seulement).

## PHPUnit

- **9** (Symfony 5.4 à 6.x) : annotations `/** @test */`, `@dataProvider`.
- **10 et +** : attributs `#[Test]`, `#[DataProvider('name')]` ; data providers `public static`. Annotations dépréciées en 11, retirées en 12.

## Types de tests

- Unitaire pur : `TestCase`, sans kernel.
- Services : `KernelTestCase`, puis `static::getContainer()->get(Foo::class)` (5.3 et + ; avant : `self::$container`).
- HTTP : `WebTestCase`, `static::createClient()`, `$client->loginUser($user)`. Assertions `assertResponseIsSuccessful()`, `assertSelectorTextContains()`.
- Si Codeception couvre déjà le HTTP : y ajouter le test plutôt qu'un nouveau `WebTestCase`.

## Données

- Fixtures du repo : Foundry (`Factory::createOne()`, `ResetDatabase`), Alice, DoctrineFixturesBundle ou dump Codeception. Ne pas en ajouter une autre.
- Base de test : celle de `.env.test` et `phpunit.xml.dist`. Ne pas créer de second `.env`.
