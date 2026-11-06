# Doctrine selon la version

| | ORM 2.x | ORM 3.x |
|---|---|---|
| Mapping | annotations ou attributs | attributs (ou XML) ; annotations retirées |
| DBAL | 2 ou 3 | 4 |
| Symfony | 5.4 à 7.x | 6.4 et + |

- Attributs : `#[ORM\Entity(repositoryClass: ...)]`, `#[ORM\Column(type: Types::STRING, length: 255)]`. En 5.4 sous PHP 7 : annotations `@ORM\...`. Suivre les entités voisines.
- ORM 3 : plus de `EntityManager::merge()`. Utiliser `Types::*` plutôt que des chaînes.
- DBAL 3 et + : `executeQuery()` / `executeStatement()`, pas `query()` / `exec()` ; `fetchAllAssociative()` plutôt que `fetchAll()`.
- Repositories : `ServiceEntityRepository` avec `parent::__construct($registry, Foo::class)`. Requêtes paramétrées (`setParameter()`).
- Migrations : `bin/console make:migration` ou `doctrine:migrations:diff`, relire, puis `doctrine:migrations:migrate`. Pas de migration écrite à la main si le repo les génère.
- Relations : `nullable`, `onDelete` et index explicites. Côté propriétaire correct (`inversedBy` / `mappedBy`).
