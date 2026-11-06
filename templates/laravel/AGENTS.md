# Laravel

- **Version d'abord.** Avant d'écrire, lire dans `composer.lock` les versions de `laravel/framework`, `filament/filament`, `livewire/livewire`, `pestphp/pest` et `phpunit/phpunit`, puis les noter dans « Projet ». L'API change d'une version majeure à l'autre : suivre la version installée, pas la plus récente. Détails : skill `laravel`.
- Copier un fichier voisin du même type (Resource, Form Request, test) plutôt qu'écrire de mémoire.
- Eloquent + Form Requests + Policies. Controllers et composants Livewire fins. Effets de bord dans des jobs, listeners ou actions, pas dans un `mutateFormData*`.
- Migrations réversibles (`down()` réel), index sur les FK. `$fillable` explicite, jamais `$guarded = []`.
- Blade, Livewire, Alpine et Tailwind du projet. Pas de SPA ni de CSS ad hoc sans demande. Textes via `__()`.
- Tests : Pest si `tests/Pest.php` existe, sinon PHPUnit ou la suite Codeception `Unit` en place. Un seul style de feature test : celui du repo. `RefreshDatabase` seulement si c'est déjà le pattern.
- PHPStan avec Larastan. Ne pas baisser le `level`, pas de baseline ni d'`ignoreErrors` pour faire passer un diff.
- Codeception : suites existantes seulement. Lancer la plus petite qui couvre le changement.
- `artisan make:*` si le repo l'utilise. Pas de `composer require` sans demande : passer par `install-quality.sh`.
- Interdits : `dd()`, `dump()`, `ray()` laissés dans le code ; SQL brut sans binding.
- Si Laravel Boost est installé, ses outils MCP (doc versionnée, schéma, `tinker`, logs) passent avant la mémoire du modèle.
