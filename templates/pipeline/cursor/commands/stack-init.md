---
name: stack-init
description: Détecte la stack PHP du projet et remplit .cursor/stack.md pour le pipeline /story. À invoquer explicitement avec /stack-init.
disable-model-invocation: true
---

Tu prépares ce projet PHP pour le pipeline `/story`. Les agents, scripts et hooks sont déjà installés dans `.cursor/` ; ton seul travail est de remplir `.cursor/stack.md`, qui est la source de vérité de tous les agents et des hooks. Une valeur fausse dans ce fichier fait échouer tout le pipeline, donc détecte, et quand tu ne peux pas trancher, demande au lieu de deviner.

## 1. Détecter

Lis ce qui existe parmi :

- `composer.json` et `composer.lock` : version de PHP (`require.php`, `config.platform.php`), framework, `require-dev`, `scripts`, `autoload` et `autoload-dev` ;
- framework : `artisan` (Laravel), `bin/console` et `symfony.lock` (Symfony), `ext-phalcon` ou `phalcon/phalcon` (Phalcon) ;
- tests : `phpunit.xml(.dist)`, `tests/Pest.php`, `codeception.yml`, `behat.yml` ;
- qualité : `phpstan.neon(.dist)`, `psalm.xml(.dist)`, `.php-cs-fixer(.dist).php`, `pint.json`, `phpcs.xml(.dist)`, `rector.php` ;
- hook et mutation : `grumphp.yml(.dist)` (liste ses `tasks` pour bâtir `QUALITY_CMD` sans doublon), `infection.json5` ou `infection.json(.dist)` et la version d'Infection dans `composer.lock` (`--git-diff-base` exige la 0.25 ou plus ; en dessous, demande) ;
- exécution : `Makefile`, `Dockerfile`, `docker-compose.yml`, `.ddev/`, Sail, CI (`.github/workflows`, `.gitlab-ci.yml`) ;
- user stories : fichiers Markdown dont le nom ou les titres parlent de stories (`docs/*stor*.md`, `docs/stories/`, titres comme `### US-01 · …`). Propose les sources trouvées pour `STORIES_SOURCE` et déduis `STORIES_ID` du format des identifiants (`US-[0-9]+`) ; rien trouvé : demande, ou laisse vide.

Déduis-en tout ce que demande `.cursor/stack.md`. Pour les commandes, vérifie que le binaire existe (`vendor/bin/...`) et, si le projet tourne dans un conteneur, préfixe-les (`docker compose exec app ...`, `ddev exec ...`, `./vendor/bin/sail ...`). `SECURITY_CMD` : `psalm.xml(.dist)` présent et binaire `vendor/bin/psalm` (ou `vendor/bin/psalm.phar`) : `vendor/bin/psalm --taint-analysis --no-progress` ; sinon vide. Lance-la une fois : des trouvailles sur du code existant sont normales, signale-les à l'utilisateur (baseline : `--set-baseline=psalm-baseline.xml`) plutôt que de les laisser bloquer `/story`. Lance `TEST_CMD` une fois pour confirmer qu'elle fonctionne.

## 2. Choisir le reviewer

Vérifie que `OPENROUTER_API_KEY` est définie et que `jq` et `curl` sont installés.

- Tout est là : `REVIEW_MODE: openrouter`.
- Sinon, demande : « OpenRouter n'est pas disponible (raison : …). Prendre le reviewer Cursor par défaut pour la review ? 1. Oui, le reviewer Cursor (moins de diversité, mais ça marche tout de suite) 2. Non, je configure OpenRouter maintenant ». Réponse 1 : `REVIEW_MODE: cursor`. Réponse 2 : indique quoi installer ou définir, puis revérifie.

## 3. Demander ce qui manque

Regroupe en une seule liste numérotée tous les points que tu n'as pas pu déterminer avec certitude (projet vide, plusieurs outils possibles), avec deux ou trois options courantes pour chacun (PHPUnit ou Pest, PHPStan ou Psalm, Pint ou PHP-CS-Fixer), plus la question du reviewer si elle se pose. Attends les réponses.

Si le projet est vide, propose la commande d'initialisation (`composer create-project` du framework choisi, puis `composer require --dev` des outils de test et de qualité) et lance-la seulement après accord.

## 4. Écrire `.cursor/stack.md`

Remplace chaque `À REMPLIR`. Garde le format `CLE: valeur` sur une ligne pour le bloc des commandes : les hooks et `review.sh` le lisent avec `grep`. Laisse la valeur vide quand l'outil n'existe pas (pas de formateur : `FORMAT_CMD:` seul).

## 5. Conclure

Récapitule la stack retenue, les prérequis manquants (dépendances `require-dev`, `jq`, `curl`, clé OpenRouter) et propose une petite user story d'exemple adaptée au framework, à lancer avec `/story`.
