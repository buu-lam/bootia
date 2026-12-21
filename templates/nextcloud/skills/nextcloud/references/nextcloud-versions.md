# Versions

Relevé en décembre 2026 sur les branches `stable*` de `nextcloud/server`.

| Nextcloud | PHP | PHPUnit du serveur |
|---|---|---|
| 32 | 8.1 à 8.4 | 10.5 |
| 33 | 8.2 à 8.5 | 11.5 |
| 34 | 8.2 à 8.5 | 11.5 |
| 35 | 8.3 à 8.5 | 11.5 |

## Écrire pour plusieurs versions

- La syntaxe PHP autorisée est celle du PHP **minimal** de l'app.
- `nextcloud/ocp` est installé à la version **minimale** (`dev-stableNN`) : une API absente y est signalée par Psalm. La CI vérifie les autres versions avec une matrice.
- `#[\Override]`, constantes typées, etc. : seulement si le PHP minimal les permet.
- Avant d'utiliser une API, lire son `@since` dans `vendor/nextcloud/ocp` ; avant de garder une API, chercher `@deprecated`.
- Attributs de sécurité (`OCP\AppFramework\Http\Attribute`) plutôt que les annotations `@NoAdminRequired` des vieux controllers.
- Changement de `max-version` : lire la page « Upgrade to Nextcloud NN » du manuel développeur.
