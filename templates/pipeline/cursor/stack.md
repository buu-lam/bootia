# Stack du projet

Source de vérité pour l'orchestrateur, les sous-agents et les hooks. Prérempli à l'installation par `scripts/stack-detect.sh`, complété par `/stack-init`.
Les lignes `CLE: valeur` sont lues par des scripts : une clé par ligne, valeur sur la même ligne, vide si sans objet.

## Commandes (lues par les scripts)

REVIEW_MODE: À REMPLIR
TEST_CMD: À REMPLIR
TEST_FILE_CMD: À REMPLIR
STATIC_CMD: À REMPLIR
SECURITY_CMD: À REMPLIR
FORMAT_CMD: À REMPLIR
SYNTAX_CMD: À REMPLIR
QUALITY_CMD: À REMPLIR
MUTATION_CMD: À REMPLIR
TEST_DIR: À REMPLIR
STORIES_SOURCE: À REMPLIR
STORIES_ID: À REMPLIR

- `REVIEW_MODE` : `openrouter` (modèle externe) ou `cursor` (le sous-agent `reviewer` relit lui-même le diff).
- `TEST_CMD` : toute la suite. `TEST_FILE_CMD` : un seul fichier, le chemin est ajouté à la fin.
- `STATIC_CMD` : analyse statique (PHPStan, Psalm).
- `SECURITY_CMD` : analyse de sécurité par taint, en général `vendor/bin/psalm --taint-analysis --no-progress` (`vendor/bin/psalm.phar` avec `psalm/phar`). Vide sans Psalm configuré. Psalm 7 y ajoute l'analyse de types.
- `FORMAT_CMD` : formateur, le chemin du fichier (relatif à la racine) est ajouté à la fin.
- `SYNTAX_CMD` : en général `php -l`, le chemin du fichier est ajouté à la fin.
- `QUALITY_CMD` : contrôles du hook pre-commit lancés à la demande, en général `vendor/bin/grumphp run`. Exclure avec `--tasks=` ce que `TEST_CMD`, `STATIC_CMD` ou `MUTATION_CMD` font déjà. Vide sans GrumPHP.
- `MUTATION_CMD` : Infection limité aux fichiers modifiés depuis le dernier commit, par exemple `vendor/bin/infection --git-diff-filter=AM --git-diff-base=HEAD --threads=max --show-mutations --no-progress`. Vide sans Infection.
- `TEST_DIR` : dossier des tests, relatif à la racine.
- `STORIES_SOURCE` : sources des user stories pour `/backlog`, séparées par des virgules : fichier (plusieurs stories), dossier ou motif (une story par fichier), ou `mcp:<outil>:<référence>`. Vide si les stories sont seulement données à `/story`.
- `STORIES_ID` : expression régulière d'un identifiant de story, par exemple `US-[0-9]+`. Défaut `[A-Z]+-[0-9]+`.
- Projet sous Docker, DDEV ou Sail : mettre le préfixe dans chaque commande.

## Environnement

- PHP : À REMPLIR
- Framework : À REMPLIR
- Exécution (local, Docker, DDEV, Sail) : À REMPLIR

## Tests

- Framework de tests : À REMPLIR
- Mocks : À REMPLIR
- Factories / fixtures : À REMPLIR
- Base de données de test : À REMPLIR
- Arborescence (unitaires, fonctionnels) : À REMPLIR

## Qualité

- Analyse statique et niveau : À REMPLIR
- Formateur : À REMPLIR

## Conventions

- Namespaces PSR-4 (`autoload`, `autoload-dev`) : À REMPLIR
- `declare(strict_types=1)` : À REMPLIR
- Autres : À REMPLIR
