# Laravel 8 → 13 : ce qui change pour écrire du code

Règle : suivre la version de `composer.lock`. En cas de doute, regarder comment le repo fait déjà, puis le guide d'upgrade officiel.

| | 8 | 9 | 10 | 11 | 12 | 13 |
|---|---|---|---|---|---|---|
| PHP min | 7.3 | 8.0 | 8.1 | 8.2 | 8.2 | 8.3 |
| PHPUnit | 9 | 9 | 10 | 10–11 | 11 | 11–12 |
| Pest | 1 | 1 | 2 | 2–3 | 3 | 3–4 |
| Assets | Mix | Mix puis Vite (9.19) | Vite | Vite | Vite | Vite |
| Larastan | 1 | 2 | 2 | 2–3 | 3 | 3 |

La colonne 13 est à confirmer dans le guide d'upgrade.

## Structure de l'application

- **8 à 10** : `app/Http/Kernel.php` (middleware), `app/Console/Kernel.php` (schedule, commandes), `app/Exceptions/Handler.php`, `RouteServiceProvider`, `routes/api.php` présent.
- **11 et +** : squelette allégé. Pas de Kernel ni de Handler : middleware, exceptions et routing se configurent dans `bootstrap/app.php` (`->withMiddleware()`, `->withExceptions()`, `->withRouting()`). Schedule dans `routes/console.php`. `routes/api.php` absent par défaut (`php artisan install:api`).
- Un projet **mis à jour** depuis ≤ 10 peut garder l'ancienne structure : regarder ce qui existe avant d'écrire.

## Eloquent

- Accessors et mutators : `getFooAttribute()` / `setFooAttribute()` en 8 ; `protected function foo(): Attribute` avec `Attribute::make(get:, set:)` en 9 et +. Les deux marchent ensuite : suivre le repo.
- Casts : propriété `$casts` jusqu'à 10 ; méthode `casts(): array` en 11 et + (la propriété marche encore).
- Enum casts natifs : 9 et + (PHP 8.1).
- Factories en classes avec `HasFactory` : 8 et +. Jamais `$factory->define()` (≤ 7).
- Models dans `App\Models` : 8 et +.

## Migrations

- Classes anonymes `return new class extends Migration` : défaut à partir de 9 (supporté depuis 8.37).
- `foreignId()->constrained()` : 8 et +.

## Routing et controllers

- Syntaxe `[Controller::class, 'method']`. Pas de `'Controller@method'` avec préfixe de namespace (retiré du squelette en 8).
- `Route::controller()->group()` : 9 et +.
- Route de santé `/up` : 11 et +.

## Validation

- Règle custom : `Rule` avec `passes()` / `message()` en 8–9 ; `ValidationRule` avec `validate(string $attribute, mixed $value, Closure $fail)` en 10 et +.

## Divers

- Facade `Process` : 10 et +. `Context`, `Concurrency`, rate limiting à la seconde : 11 et +.
- Starter kits : Breeze / Jetstream (8–11) ; kits React, Vue, Livewire (12 et +). Ne pas en ajouter sans demande.
- Larastan : paquet `nunomaduro/larastan` jusqu'au début de la 2.x, puis `larastan/larastan`. Garder celui du repo.
