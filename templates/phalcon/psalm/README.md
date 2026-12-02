# Psalm taint analysis pour Phalcon

Phalcon n'a pas de plugin Psalm officiel. Ces stubs déclarent à la main les sources
(`@psalm-taint-source`), les sinks (`@psalm-taint-sink`) et les échappements
(`@psalm-taint-escape`) pour `vendor/bin/psalm --taint-analysis`.

## Quel fichier pour quelle version

| Fichier | Contenu | Versions |
|---|---|---|
| `phalcon-taint.phpstub` | sources, sinks, échappements | 3.4, 4, 5, 6 (un seul fichier) |
| `phalcon-taint-model-find.phpstub` | sink SQL sur `Model::find/findFirst/count/sum...` | optionnel, voir limites |

Un seul fichier suffit : il déclare les noms de classes de toutes les versions
(`Phalcon\Db\Adapter\Pdo`, `...\Pdo\AbstractPdo`, `Phalcon\Escaper`, `Phalcon\Html\Escaper`,
`Phalcon\Contracts\*`...). Celles qui n'existent pas dans la version installée sont ignorées.

## psalm.xml

Phalcon 3, 4, 5 (extension C : les types viennent de `phalcon/ide-stubs`) :

```xml
<extraFiles>
    <directory name="vendor/phalcon/ide-stubs/src"/>
</extraFiles>
<stubs>
    <file name="psalm/phalcon-taint.phpstub"/>
</stubs>
```

Phalcon 6 (package Composer `phalcon/phalcon`) : pas d'`extraFiles`, seulement `<stubs>`.

Puis : `vendor/bin/psalm --taint-analysis`.

## Comment les stubs se combinent avec ide-stubs / vendor (testé)

Psalm fusionne : une classe déclarée dans un stub ne remplace pas la classe d'origine.
Les méthodes non redéclarées, le parent et les interfaces sont conservés, les types de retour
aussi. Seules les méthodes redéclarées voient leurs types de paramètres remplacés par `mixed`
(les stubs sont volontairement sans types), ce qui supprime quelques `MixedArgument`.
Aucun `UndefinedMethod` supplémentaire n'a été observé.

## Couverture

- Sources : `Request` (get, getPost, getQuery, getPut, getPatch, getFiltered*, getRawBody,
  getJsonRawBody, getHeader(s), getServer, getURI, getHTTPReferer, getUserAgent, getHttpHost,
  getServerName, getClientAddress, getBasicAuth, getDigestAuth), `Request\File` (getName,
  getType, getExtension), `Cookie::getValue`, `Dispatcher::getParam(s)`, `Router::getParams`.
- Sinks SQL : adaptateurs Db (`query`, `execute`, `fetchOne/All/Column`, `delete/update` where),
  `Model\Manager::createQuery/executeQuery`, `Model\Query::__construct`, `Query\Builder` et
  `Criteria` (`where`, `andWhere`, `orWhere`, `having`, `columns`, `orderBy`, `groupBy`).
- Sinks HTML : `Response::setContent/appendContent`, `View::setContent`.
- Sinks header : `Response::redirect` (open redirect), `setHeader`, `setRawHeader`.
- Sinks file : `Response::setFileToSend`, `Request\File::moveTo`.
- Échappements : `Escaper` / `Html\Escaper` (html, attr, js, css, url : `html` + `has_quotes`),
  `escapeString` / `escapeIdentifier` (`sql`). `escapeHtml()` ne protège pas du SQL : la teinte
  `sql` est conservée.

## Limites connues

- Les templates Volt (`.volt`) ne sont pas analysés : un `{{ var|raw }}` ou un `autoescape`
  désactivé ne sera pas vu. Seuls les `setContent` en PHP sont couverts.
- Les paramètres d'actions de contrôleur (`public function viewAction($id)`) ne sont pas des
  sources : Psalm ne sait pas qu'ils viennent de la route. Passer par `$dispatcher->getParam()`.
- `getQuery('id', 'int')` et `Filter::sanitize($x, 'int')` restent teintés : Psalm ne sait pas
  conditionner un échappement sur un argument. Remède : cast `(int)`, ou bind (`:id:`), ou
  `@psalm-taint-escape sql` local. `sanitize` n'échappe volontairement rien ('string', 'striptags',
  'email' ne protègent pas du SQL).
- `Model::find(['conditions' => 'id = :id:', 'bind' => [...]])` : Psalm teinte le tableau entier,
  d'où le fichier `phalcon-taint-model-find.phpstub` en option (faux positif sur le bind).
- Phalcon 6 : `Injectable` ne déclare plus `$dispatcher`, `$modelsManager`, `$view` en
  `@property` ; si ces services sont lus via `$this->xxx`, ajouter un `@property` sur le contrôleur
  (sinon type `mixed`, aucune analyse).
- Phalcon 3.x : les ide-stubs n'ont pas de types de retour (`createBuilder()`, `cookies->get()`
  sont `mixed`), donc la chaîne s'arrête avant le sink.
- Psalm n'affiche qu'une fois un même couple source/sink : corriger puis relancer pour voir la suite.
- Sans ide-stubs ni vendor (extension seule), les stubs fonctionnent mais sans aucun type.
- Les accès `$_GET`, `$_POST`... directs sont déjà gérés par Psalm.
