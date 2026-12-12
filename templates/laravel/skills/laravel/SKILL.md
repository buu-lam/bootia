---
name: laravel
description: Développe dans un projet Laravel 8 à 13, avec ou sans Filament, Livewire ou NativePHP Mobile (Eloquent, migrations, Form Requests, policies, Resources Filament, artisan, tests). Utiliser pour toute feature, CRUD, écran admin ou correction dans un projet qui contient `artisan`.
---

# Laravel

## 1. Situer la version

```bash
composer show laravel/framework filament/filament livewire/livewire nativephp/mobile pestphp/pest phpunit/phpunit 2>/dev/null | grep -E '^(name|versions)'
php -v | head -1
```

Puis lire **seulement** la section utile de :

- [references/laravel-versions.md](references/laravel-versions.md) : structure, routing, casts, middleware selon 8 → 13.
- [references/filament-livewire.md](references/filament-livewire.md) : si Filament ou Livewire est installé.
- [references/nativephp.md](references/nativephp.md) : si `nativephp/mobile` est installé (écrans natifs, ni Blade ni Livewire).
- [references/tests.md](references/tests.md) : avant d'écrire un test.

Si Laravel Boost est installé (`laravel/boost`), utiliser sa recherche de doc : elle interroge la doc de la version installée.

## 2. Repérer le style local

- Une Resource, un controller, un Form Request et un test existants du même domaine : les copier.
- Panels Filament : `app/Providers/Filament/*PanelProvider.php`.
- Middleware et exceptions : `app/Http/Kernel.php` (≤ 10) ou `bootstrap/app.php` (≥ 11). Un projet mis à jour peut garder l'ancienne structure.

## 3. Ordre

1. Migration + model (relations, casts, `$fillable`).
2. Policy si l'accès est restreint.
3. Form Request ou validation de la Resource.
4. Controller, composant Livewire, Resource Filament (panel cible) ou écran `NativeComponent`, selon le projet.
5. Test : chemin heureux + un cas 403, 404 ou 422.
6. `test-retroaction` → `refactor-retroaction` → PHPStan sur les fichiers touchés → Codeception si HTTP ou UI a changé.

## 4. Vérifier

```bash
php artisan route:list --path=<prefixe>
php artisan migrate --pretend
php artisan test --filter=<NomDuTest>
vendor/bin/phpstan analyse --memory-limit=1G <paths>
```

`php artisan test` marche avec Pest et PHPUnit. Avec Codeception : `vendor/bin/codecept run Unit`.

## Ajouts du projet

Si le fichier `.bootia/local/skills/laravel.md` existe, lis-le avant de commencer : il complète cette skill et prime sur elle en cas de conflit.
