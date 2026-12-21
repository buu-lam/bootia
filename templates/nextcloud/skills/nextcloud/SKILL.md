---
name: nextcloud
description: Développe une app Nextcloud (controllers, OCS, services, mappers, migrations, jobs, événements, Vue, occ, tests). Utiliser pour toute feature, endpoint ou correction dans un projet qui contient `appinfo/info.xml`.
---

# App Nextcloud

## 1. Situer la version

```bash
grep -E '<(id|namespace|nextcloud|php)[ >]' appinfo/info.xml
grep -E '"(@nextcloud/vue|vue)"' package.json 2>/dev/null
php -v | head -1
```

Puis lire **seulement** la section utile de :

- [references/nextcloud-versions.md](references/nextcloud-versions.md) : PHP, PHPUnit et API selon la version.
- [references/tests.md](references/tests.md) : avant d'écrire ou de lancer un test.
- [references/frontend.md](references/frontend.md) : avant de toucher `src/`.

## 2. Repérer le style local

- Un controller, service, mapper, composant et test existants : les copier.
- Routes : attributs (`FrontpageRoute`, `ApiRoute`) ou `appinfo/routes.php`, un seul style, celui du repo.

## 3. Ordre

1. Migration + entité + mapper.
2. Service métier, avec le contrôle d'accès à l'objet.
3. Controller + route + attributs de sécurité.
4. Vue : composants `@nextcloud/vue`, appels avec `@nextcloud/axios` et `generateUrl` ou `generateOcsUrl`.
5. Test : chemin heureux + un cas refusé (autre utilisateur, objet absent).
6. `test-retroaction` → `refactor-retroaction` → vérifications ci-dessous.

## 4. Vérifier

```bash
composer run cs:fix
composer run psalm
vendor/bin/psalm --taint-analysis --no-progress
composer run test:unit          # dans <serveur>/apps/<id>
composer run analyse            # PHPStan et PHPMD, s'ils sont installés
composer run openapi            # si un controller OCS a changé et que le script existe
npm run lint && npm run build   # si src/ a changé
```

Côté serveur, depuis la racine de Nextcloud :

```bash
./occ app:enable <id>
./occ router:list <id>          # Nextcloud récent ; sinon lire les routes du code
./occ log:tail
```

Une migration ne se rejoue que si la `<version>` de `info.xml` change.

## Ajouts du projet

Si le fichier `.bootia/local/skills/nextcloud.md` existe, lis-le avant de commencer : il complète cette skill et prime sur elle en cas de conflit.
