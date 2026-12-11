---
name: stack-init
description: Détecte la stack PHP du projet et remplit .cursor/stack.md pour le pipeline /story. À invoquer explicitement avec /stack-init.
disable-model-invocation: true
---

Tu prépares ce projet PHP pour le pipeline `/story`. Les agents, scripts et hooks sont déjà installés dans `.cursor/` ; ton seul travail est de remplir `.cursor/stack.md`, qui est la source de vérité de tous les agents et des hooks. Une valeur fausse dans ce fichier fait échouer tout le pipeline, donc détecte, et quand tu ne peux pas trancher, demande au lieu de deviner.

## 1. Partir de la détection automatique

Lance `bash .cursor/scripts/stack-detect.sh --write`. L'installeur l'a déjà fait ; le relancer ne touche que les lignes encore `À REMPLIR`. Le script lit `composer.json` et `composer.lock` (PHP, framework, paquets, autoload psr-4), `phpunit.xml(.dist)`, PHPStan, Psalm, PHP_CodeSniffer, PHP-CS-Fixer, Pint, les tâches de `grumphp.yml` et Infection, et écrit ce qui ne laisse aucun doute. Sa sortie a deux parties :

- **Détecté** : déjà écrit dans `.cursor/stack.md`. Ne reviens pas dessus sans preuve contraire (commande qui échoue, binaire absent, projet sous conteneur).
- **À trancher** : ta liste de travail, avec les lignes encore `À REMPLIR`. Formateurs en doublon (Pint et PHP-CS-Fixer, ou phpcbf et un autre), indices de conteneur, plusieurs sources de stories, `strict_types` partiel…

Si le script échoue (pas de PHP, pas de `composer.json`), détecte toi-même tout ce que demande `.cursor/stack.md`, en lisant les mêmes fichiers.

## 2. Compléter ce que le script ne sait pas trancher

Pour chaque point « À trancher » et chaque `À REMPLIR` restant, cherche la réponse dans le projet avant de la demander :

- exécution : `Makefile`, `Dockerfile`, `compose.yaml` ou `docker-compose.yml`, `.ddev/`, Sail, `Caddyfile` (FrankenPHP), CI (`.github/workflows`, `.gitlab-ci.yml`), consignes du projet (`CLAUDE.md`, `AGENTS.md`, `.cursor/rules/`, `.ai/rules/`). Si les commandes tournent dans un conteneur, préfixe **toutes** les commandes, détectées comprises (`docker compose exec app ...`, `ddev exec ...`, `./vendor/bin/sail ...`) ;
- formateurs en doublon : le formateur est celui que désignent la CI, les consignes ou un commentaire de configuration ; l'autre n'est qu'une vérification (GrumPHP, CI). Un seul va dans `FORMAT_CMD` ;
- tests : base de test (`phpunit.xml`, `.env.test`, `DATABASE_URL`, `DB_CONNECTION`), arborescence de `TEST_DIR`, fixtures, consignes sur les mocks ;
- user stories : fichiers Markdown dont le nom ou les titres parlent de stories (`docs/*stor*.md`, `docs/stories/`, titres comme `### US-01 · …`) ; `STORIES_ID` se déduit du format des identifiants (`US-[0-9]+`) ;
- conventions (`Autres`) : consignes du projet et code existant.

Vérifie que chaque binaire des commandes existe (`vendor/bin/...`). `SECURITY_CMD` rempli : lance-la une fois ; des trouvailles sur du code existant sont normales, signale-les à l'utilisateur (baseline : `--set-baseline=psalm-baseline.xml`) plutôt que de les laisser bloquer `/story`. Lance `TEST_CMD` une fois pour confirmer qu'elle fonctionne.

## 3. Choisir le reviewer

Vérifie que `OPENROUTER_API_KEY` est définie et que `jq` et `curl` sont installés.

- Tout est là : `REVIEW_MODE: openrouter`.
- Sinon, demande : « OpenRouter n'est pas disponible (raison : …). Prendre le reviewer Cursor par défaut pour la review ? 1. Oui, le reviewer Cursor (moins de diversité, mais ça marche tout de suite) 2. Non, je configure OpenRouter maintenant ». Réponse 1 : `REVIEW_MODE: cursor`. Réponse 2 : indique quoi installer ou définir, puis revérifie.

## 4. Demander ce qui manque

Regroupe en une seule liste numérotée les points « À trancher » que la lecture du projet n'a pas résolus (projet vide, plusieurs outils possibles), avec deux ou trois options courantes pour chacun (PHPUnit ou Pest, PHPStan ou Psalm, Pint ou PHP-CS-Fixer) et ton choix par défaut, plus la question du reviewer si elle se pose. Ne repose pas de question sur ce que le script a détecté. Attends les réponses.

Si le projet est vide, propose la commande d'initialisation (`composer create-project` du framework choisi, puis `composer require --dev` des outils de test et de qualité) et lance-la seulement après accord.

## 5. Écrire `.cursor/stack.md`

Remplace chaque `À REMPLIR` restant. Garde le format `CLE: valeur` sur une ligne pour le bloc des commandes : les hooks et `review.sh` le lisent avec `grep`. Laisse la valeur vide quand l'outil n'existe pas (pas de formateur : `FORMAT_CMD:` seul).

## 6. Conclure

Récapitule la stack retenue (en distinguant ce qui vient du script et ce que tu as tranché), les prérequis manquants (dépendances `require-dev`, `jq`, `curl`, clé OpenRouter) et propose une petite user story d'exemple adaptée au framework, à lancer avec `/story`.
