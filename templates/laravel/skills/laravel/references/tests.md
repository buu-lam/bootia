# Tests Laravel selon la version

- Runner : Pest si `tests/Pest.php` existe, sinon PHPUnit. Codeception si `codeception.yml` existe : suites existantes seulement.
- Lancer : `php artisan test --filter=X` (Pest et PHPUnit), ou le script `composer test` s'il existe.

## PHPUnit

- **9** (Laravel 8–9) : annotations `/** @test */`, `@dataProvider`.
- **10 et +** : attributs `#[Test]`, `#[DataProvider('name')]` ; data providers `public static`. Les annotations sont dépréciées en 11 et retirées en 12.
- Suivre les tests voisins tant que la version le permet.

## Pest

- **1** : `test()`, `it()`, `expect()` ; `uses(TestCase::class)->in('Feature')` dans `tests/Pest.php`.
- **2 et +** : tests d'architecture `arch()`. En 3 et + : `pest()->extend(TestCase::class)->in('Feature')`.

## Filament et Livewire

- `Livewire::test(Component::class)`, ou `livewire(Component::class)` avec le plugin Pest.
- Resources Filament : tester les pages (`ListRecords`, `CreateRecord`…) via Livewire, après `actingAs($user)`. Panel non par défaut : `Filament::setCurrentPanel()`.

## Base de données

- `RefreshDatabase` ou `LazilyRefreshDatabase` seulement si le repo le fait.
- Factories : `Model::factory()->create()` (8 et +).

## NativePHP Mobile

- `Native\Mobile\Testing\Native::test(Ecran::class)` pour un écran, pas de test HTTP ni Livewire. Détails : [nativephp.md](nativephp.md).
