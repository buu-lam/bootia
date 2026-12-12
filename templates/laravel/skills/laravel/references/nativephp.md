# NativePHP Mobile

Lire la version dans `composer.lock` (`nativephp/mobile`). La v4 est 100 % native (SwiftUI / Jetpack Compose pilotés par Laravel) ; la v3 s'appuyait sur une WebView. Pour migrer, le paquet livre les skills `nativephp-v3-to-v4-upgrade` et `nativephp-webview-to-native`.

## Ce qui ne s'applique pas

Blade web, Livewire, Filament, Inertia, Alpine, navigateur (Dusk). Ne pas les ajouter, et ignorer leurs références.

## Écrans

- Un écran = classe `NativeComponent` dans `app/NativeComponents`, vue Blade d'éléments EDGE dans `resources/views/native/`, route `Route::native()` dans `routes/mobile.php`. `php artisan native:make Nom` crée classe et vue.
- Les éléments EDGE viennent du plugin `nativephp/mobile-ui`. Sans lui (`php artisan native:plugin:register nativephp/mobile-ui`), les éléments disparaissent de l'écran.
- `php artisan native:validate` échoue si `app/NativeComponents` contient autre chose que des écrans.
- Style : classes Tailwind via `class="..."` seulement. Une classe inconnue du `TailwindParser` du paquet est ignorée sans erreur : vérifier dans `vendor/nativephp/mobile/src/Edge/TailwindParser.php`. Pas de couleur codée en dur : jetons du thème de `config/native-ui.php`.

## Tests

- `Native\Mobile\Testing\Native::test(Ecran::class)` : sans appareil, en quelques secondes. Il vérifie l'arbre envoyé au téléphone (`->tree()`), pas ce qu'affichent Android ou iOS.
- Fonctions de l'appareil (caméra, géolocalisation, notifications, biométrie) : non testables en automatique, les isoler derrière une classe qu'on remplace dans les tests.
- Toute modification d'écran se termine par une vérification sur Jump ou un émulateur (`native:jump`, `native:run`) ; sinon la signaler comme point ouvert.

## Ressources du paquet

Skills livrées dans `vendor/nativephp/mobile/resources/boost/skills/` : `nativephp-mobile` (écrans, EDGE, API appareil, commandes), `nativephp-agent-loop` (construire, lancer et vérifier sur émulateur). Documentation : https://nativephp.com/docs/mobile/4/
