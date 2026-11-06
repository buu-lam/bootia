# Symfony 5.4 → 8.x : ce qui change pour écrire du code

Règle : suivre la version de `composer.lock`. Les LTS sont 5.4, 6.4 et 7.4. En cas de doute, regarder comment le repo fait déjà, puis le `UPGRADE-x.y.md` de la version suivante.

| | 5.4 | 6.x | 7.x | 8.x |
|---|---|---|---|---|
| PHP min | 7.2.5 | 8.1 | 8.2 | 8.4 |
| Annotations (`@Route`) | oui | dépréciées | retirées | retirées |
| Attributs PHP | oui avec PHP 8 | standard | seuls | seuls |
| SensioFrameworkExtraBundle | courant | déprécié | incompatible | incompatible |

La colonne 8.x est à confirmer dans `UPGRADE-8.0.md`.

## Routing et controllers

- `#[Route]` : 5.2 et + avec PHP 8. En 5.4 sous PHP 7 : annotations `@Route`.
- `@ParamConverter`, `@IsGranted`, `@Template` (Sensio) : 5.4 seulement. Ne pas les écrire en 6.2 et +.
- `#[IsGranted]`, `#[MapEntity]`, `#[Template]` natifs : 6.2 et +.
- `#[MapRequestPayload]`, `#[MapQueryString]`, `#[MapQueryParameter]` : 6.3 et +.
- `$this->get()` ou `$this->container->get()` pour un service applicatif : interdit (retiré en 6).

## Sécurité

- 5.4 : nouveau système d'authentification via `enable_authenticator_manager: true`. Les anciens guards ne sont pas à étendre.
- 6 et + : authenticators seulement (`AbstractAuthenticator`, `#[CurrentUser]`). `UserPasswordHasherInterface`, pas `UserPasswordEncoderInterface` (retiré en 6).
- Voters : `Voter` avec `supports()` et `voteOnAttribute()`. En 7.3 et +, `voteOnAttribute()` reçoit en plus un `?Vote $vote`.

## Console

- `#[AsCommand(name: ..., description: ...)]` : 5.3 et +. Avant : `protected static $defaultName`.
- 7.3 et + : commandes invocables (`__invoke` avec `#[Argument]`, `#[Option]`), sans hériter de `Command`. Suivre le repo.

## Services et événements

- Autowiring et autoconfigure par défaut.
- `#[AsEventListener]` : 5.3 et +. `#[Autowire]` : 6.1 et +. `#[AutowireIterator]`, `#[AutowireLocator]` : 6.4 et +.
- `#[AsMessageHandler]` : 5.4 et +. Avant : `MessageHandlerInterface`, retiré en 7.

## Front

- Webpack Encore : toutes versions. AssetMapper + importmap : 6.3 et +. Suivre `assets/` et `importmap.php`.
- Stimulus via `symfony/stimulus-bundle` (6.x et +) ; avant, via `symfony/webpack-encore-bundle`.

## Composants récents

- Scheduler (`#[AsSchedule]`, `#[AsCronTask]`) : 6.3 et +. En 5.4 : cron + commande.
- Clock, HtmlSanitizer : 6.2 et +. TypeInfo, ObjectMapper, JsonStreamer : 7.x. Vérifier la version mineure avant de les utiliser.

## Configuration

- YAML est le plus courant ; PHP (`config/packages/*.php`) est supporté aussi. Suivre le repo.
- XML : en voie de retrait (déprécié en 7.4, à confirmer pour 8.0). Ne pas en introduire.
- `.env`, `.env.local`, `.env.test` : ne pas créer de nouveau fichier d'env.
