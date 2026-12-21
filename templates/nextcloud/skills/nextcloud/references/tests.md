# Tests

- L'app doit être dans `<serveur>/apps/<id>` (ou `apps-extra/`, en adaptant le chemin de `tests/bootstrap.php`), sur un serveur installé. En local, `nextcloud-docker-dev` ; lancer alors les commandes dans le conteneur.
- Commande : `composer run test:unit`, ou `vendor/bin/phpunit -c tests/phpunit.xml --filter <NomDuTest>`.
- Unitaire : `PHPUnit\Framework\TestCase` avec des mocks des interfaces `OCP`. Pas de base, pas de `Server::get()`.
- Intégration : `Test\TestCase` du serveur, `#[Group('DB')]` (ou `@group DB`) pour la base. Nettoyer les données créées.
- Ne pas mocker les classes `OC\`.
- Bout en bout : Playwright avec `@nextcloud/e2e-test-server`, seulement si le projet l'a (Cypress dans les apps plus anciennes).
