# Front

- **Vérifier la version** : `@nextcloud/vue` 8 = Vue 2.7 ; 9 = Vue 3. Les props et les imports changent : copier un composant voisin, ne pas mélanger les deux.
- Composants `@nextcloud/vue` (`NcContent`, `NcButton`, `NcModal`…) avant tout composant maison.
- Requêtes : `@nextcloud/axios` (jeton CSRF déjà posé). URL : `generateUrl`, `generateOcsUrl` (`@nextcloud/router`), jamais de chemin en dur.
- Données initiales : `IInitialState` en PHP, `loadState` (`@nextcloud/initial-state`) en JS.
- Messages : `@nextcloud/dialogs`. Traductions : `t()`, `n()` (`@nextcloud/l10n`), sans concaténer de phrases.
- Couleurs et espacements par variables CSS Nextcloud (`var(--color-main-text)`) : thème sombre et thème de l'instance.
- Build : celui du repo (`@nextcloud/vite-config`, ou `@nextcloud/webpack-vue-config` dans les apps plus anciennes). Ne pas en changer pour une feature. `js/` et `css/` générés : ne pas les modifier.
