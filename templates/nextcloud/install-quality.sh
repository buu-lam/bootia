#!/usr/bin/env bash
# Outils qualité d'une app Nextcloud, comme dans nextcloud/app_template : nextcloud/ocp,
# nextcloud/coding-standard, Psalm, PHPUnit, et les outils PHP isolés dans vendor-bin/.
# Ajoutés par bootia : PHPStan, et PHPMD (codesize + design, not Nextcloud standard).
# Usage : install-quality.sh [--check | --plan | --yes] [app]   (défaut : dossier courant)
#   --check  inventaire seulement, rien n'est installé
#   --plan   inventaire + questions avec leur réponse par défaut, rien n'est installé (tests)
#   --yes    installe la sélection recommandée sans poser de question
# Les fichiers de config existants ne sont jamais écrasés.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../lib/install-quality-lib.sh
source "$HERE/../lib/install-quality-lib.sh"
# shellcheck source=../lib/detect.sh
source "$HERE/../lib/detect.sh"

MODE=ask; TARGET=""
for a in "$@"; do
  case "$a" in
    --check) MODE=check ;;
    -y|--yes) MODE=yes ;;
    --plan) MODE=plan ;;
    -h|--help) sed -n '2,9p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 0 ;;
    -*) die "Option inconnue : $a" ;;
    *) TARGET="$a" ;;
  esac
done

QUALITY_NO_COMPOSER_OK=1 quality_enter "${TARGET:-$PWD}"
is_nextcloud_app "$DEST" || die "Pas une app Nextcloud : appinfo/info.xml absent ou sans <nextcloud …/>"

# --- Ce que dit info.xml -------------------------------------------------------

APP_ID="$(nc_tag "$DEST" id)"
APP_NS="$(nc_tag "$DEST" namespace)"
if [[ -z "$APP_NS" ]]; then APP_NS="$(printf '%s' "$APP_ID" | awk -F_ '{ for (i = 1; i <= NF; i++) printf "%s%s", toupper(substr($i, 1, 1)), substr($i, 2) }')"; fi
NC_MIN="$(nc_attr "$DEST" nextcloud min-version)"
NC_MIN="${NC_MIN%%.*}"
[[ "$NC_MIN" =~ ^[0-9]+$ ]] || die "info.xml : <nextcloud min-version=\"…\"/> illisible"

# PHP minimal : info.xml, sinon celui de la version minimale de Nextcloud.
PHP_MIN="$(nc_attr "$DEST" php min-version)"
if [[ -z "$PHP_MIN" ]]; then
  if (( NC_MIN >= 35 )); then PHP_MIN=8.3; elif (( NC_MIN >= 33 )); then PHP_MIN=8.2; else PHP_MIN=8.1; fi
fi
PHP_MIN="$(printf '%s' "$PHP_MIN" | cut -d. -f1,2)"
PHP_MIN_ID="${PHP_MIN%.*}0${PHP_MIN#*.}00"
# PHPUnit suit celui du serveur : 10.5 jusqu'à Nextcloud 32, 11.5 ensuite.
if (( NC_MIN >= 33 )); then PHPUNIT_C='~11.5'; else PHPUNIT_C='~10.5'; fi

# --- Helpers -------------------------------------------------------------------

# Paquet déclaré à la racine ou dans un vendor-bin/*.
has() {
  local f
  for f in composer.json vendor-bin/*/composer.json; do
    [[ -f "$f" ]] && grep -q "\"$1\"[[:space:]]*:" "$f" && return 0
  done
  return 1
}
npm_has() { [[ -f package.json ]] && grep -q "\"$1\"[[:space:]]*:" package.json; }
first_file() { local f; for f in "$@"; do [[ -f "$f" ]] && { printf '%s\n' "$f"; return 0; }; done; return 0; }
uses_ocs() { [[ -d lib ]] && grep -rqs "OCSController" lib; }

# ask "question" O|N → 0 si oui. --yes et entrée vide : valeur par défaut.
ask() {
  local q="$1" def="$2" r="" hint="[o/N]"
  [[ "$def" == O ]] && hint="[O/n]"
  if [[ "$MODE" == yes || "$MODE" == plan ]]; then
    r="$def"
    [[ "$MODE" == plan ]] && log "  $q → $([[ "$def" == O ]] && echo oui || echo non)"
  else
    read -r -p "  $q $hint " r || true
    r="${r:-$def}"
  fi
  [[ "$r" =~ ^[oOyY] ]]
}

row() { printf '  %-7s %-18s %s\n' "$1" "$2" "${3:-}"; }

# line <libellé> <paquet> [config] [note]
line() {
  if has "$2"; then row ok "$1" "${3:-}"; else row manque "$1" "${4:-}"; fi
}

PHPUNIT_FILES=(tests/phpunit.xml phpunit.xml phpunit.xml.dist)
CS_FILES=(.php-cs-fixer.dist.php .php-cs-fixer.php)
PSALM_FILES=(psalm.xml psalm.xml.dist)
STAN_FILES=(phpstan.neon phpstan.neon.dist phpstan.dist.neon)
MD_FILES=(phpmd.xml phpmd.xml.dist phpmd.dist.xml)

inventory() {
  local v
  log
  log "Framework : $(describe_stack "$DEST" nextcloud)"
  log "PHP       : $(php -r 'echo PHP_VERSION;') local, $PHP_MIN minimum pour l'app"
  log
  log "Outils qualité :"
  line "nextcloud/ocp" nextcloud/ocp
  line "coding-standard" nextcloud/coding-standard "$(first_file "${CS_FILES[@]}")"
  line Psalm vimeo/psalm "$(first_file "${PSALM_FILES[@]}")" "(types + analyse taint)"
  line PHPUnit phpunit/phpunit "$(first_file "${PHPUNIT_FILES[@]}")"
  line PHPStan phpstan/phpstan "$(first_file "${STAN_FILES[@]}")"
  line PHPMD phpmd/phpmd "$(first_file "${MD_FILES[@]}")" "(not Nextcloud standard)"
  line Rector rector/rector "$(first_file rector.php)"
  line openapi-extractor nextcloud/openapi-extractor
  line Infection infection/infection "" "(not Nextcloud standard)"
  line GrumPHP phpro/grumphp "" "(not Nextcloud standard)"
  line Deptrac deptrac/deptrac "$(first_file deptrac.yaml deptrac.yml deptrac.yaml.dist)" "(déconseillé sur Nextcloud)"

  if [[ -f package.json ]]; then
    log
    log "Front :"
    for v in eslint-config stylelint-config vite-config; do
      if npm_has "@nextcloud/$v"; then row ok "$v"; else row manque "$v"; fi
    done
    if npm_has @playwright/test; then row ok Playwright; else row manque Playwright; fi
  fi

  log
  log "Conformité (signalé seulement, rien n'est installé) :"
  if command -v xmllint >/dev/null 2>&1; then row ok xmllint "info.xml à valider avec info.xsd de l'App Store"
  else row manque xmllint "(validation d'appinfo/info.xml : en CI)"; fi
  if [[ -f REUSE.toml || -d LICENSES ]]; then row ok REUSE; else row manque REUSE "(licences)"; fi
  if [[ -f krankerl.toml ]]; then row ok krankerl; else row manque krankerl "(empaquetage App Store)"; fi

  if [[ ! -f ../../occ ]]; then
    log
    log "  note    pas de serveur Nextcloud dans ../.. : les tests PHPUnit demandent l'app dans <serveur>/apps/$APP_ID"
  fi
}

inventory
[[ "$MODE" == check ]] && exit 0

# --- Choix ---------------------------------------------------------------------

log
log "Installation (Entrée = choix par défaut) :"

DO_OCP=0; DO_CS=0; DO_PSALM=0; DO_UNIT=0; DO_STAN=0; DO_MD=0; DO_RECTOR=0; DO_OPENAPI=0
DO_INF=0; DO_GRUMPHP=0; DO_DEPTRAC=0; DO_ESLINT=0; DO_STYLELINT=0; DO_PLAYWRIGHT=0

has nextcloud/ocp || { ask "nextcloud/ocp dev-stable$NC_MIN (API publique OCP) ?" O && DO_OCP=1; }
has nextcloud/coding-standard || { ask "nextcloud/coding-standard (PHP-CS-Fixer) ?" O && DO_CS=1; }
has vimeo/psalm || { ask "Psalm (types + analyse taint) ?" O && DO_PSALM=1; }
has phpunit/phpunit || { ask "PHPUnit $PHPUNIT_C ?" O && DO_UNIT=1; }
has phpstan/phpstan || { ask "PHPStan (seconde analyse statique) ?" O && DO_STAN=1; }
has phpmd/phpmd || { ask "PHPMD codesize + design (not Nextcloud standard) ?" O && DO_MD=1; }
has rector/rector || { ask "Rector (refactoring) ?" N && DO_RECTOR=1; }
if ! has nextcloud/openapi-extractor; then
  def=N; uses_ocs && def=O
  ask "nextcloud/openapi-extractor (openapi.json des routes OCS) ?" "$def" && DO_OPENAPI=1
fi
has infection/infection || { ask "Infection (not Nextcloud standard) ?" N && DO_INF=1; }
has phpro/grumphp || { ask "GrumPHP, hook pre-commit (not Nextcloud standard) ?" N && DO_GRUMPHP=1; }
has deptrac/deptrac || { ask "Deptrac, dépendances entre couches (déconseillé sur Nextcloud : couches hexagonales peu adaptées à une app) ?" N && DO_DEPTRAC=1; }
if [[ -f package.json ]]; then
  npm_has @nextcloud/eslint-config || { ask "@nextcloud/eslint-config ?" O && DO_ESLINT=1; }
  npm_has @nextcloud/stylelint-config || { ask "@nextcloud/stylelint-config ?" O && DO_STYLELINT=1; }
  npm_has @playwright/test || { ask "Playwright + @nextcloud/e2e-test-server (tests de bout en bout) ?" N && DO_PLAYWRIGHT=1; }
fi

[[ "$MODE" == plan ]] && exit 0

# --- Installation --------------------------------------------------------------

if [[ ! -f composer.json ]]; then
  cat > composer.json <<EOF
{
    "autoload": {
        "psr-4": {
            "OCA\\\\$APP_NS\\\\": "lib/"
        }
    },
    "require": {
        "php": ">=$PHP_MIN"
    },
    "config": {
        "optimize-autoloader": true,
        "platform": {
            "php": "$PHP_MIN"
        },
        "sort-packages": true
    }
}
EOF
  log "write composer.json"
fi

# add_script <nom> <commande en JSON> : ajoute un script composer s'il n'existe pas (les workflows CI les appellent).
add_script() {
  php -r '$j = json_decode(file_get_contents("composer.json")); $n = $argv[1]; if (!isset($j->scripts)) { $j->scripts = new stdClass(); } if (!isset($j->scripts->$n)) { $j->scripts->$n = json_decode($argv[2]); file_put_contents("composer.json", json_encode($j, JSON_PRETTY_PRINT | JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_UNICODE).PHP_EOL); }' "$1" "$2"
}

ensure_bin_plugin() {
  composer_json_has bamarni/composer-bin-plugin && return 0
  allow_plugin bamarni/composer-bin-plugin
  # bin-links : les binaires restent dans vendor/bin. forward-command : composer install installe aussi vendor-bin/*.
  composer config --no-interaction --json extra.bamarni-bin.bin-links true
  composer config --no-interaction --json extra.bamarni-bin.forward-command true
  composer require --no-interaction bamarni/composer-bin-plugin
}

# bin_require <dossier de vendor-bin> <paquet:contrainte>
# Contraintes en « ~ », jamais en « ^ » : composer.bat (Windows) supprime le « ^ » et fige la version exacte.
bin_require() {
  local ns="$1" pkg="$2"
  ensure_bin_plugin || { log "warn  composer-bin-plugin non installé : $pkg ignoré"; return 1; }
  if [[ ! -f "vendor-bin/$ns/composer.json" ]]; then
    mkdir -p "vendor-bin/$ns"
    cat > "vendor-bin/$ns/composer.json" <<EOF
{
    "config": {
        "allow-plugins": {
            "infection/extension-installer": true
        },
        "platform": {
            "php": "$PHP_MIN"
        }
    }
}
EOF
  fi
  log "composer bin $ns require --dev $pkg"
  composer bin "$ns" require --dev --no-interaction "$pkg" \
    || { log "warn  $pkg : installation échouée (version incompatible ?), ignoré"; return 1; }
}

if [[ $DO_OCP -eq 1 ]]; then
  try_require_dev "nextcloud/ocp:dev-stable$NC_MIN" || true
fi

if [[ $DO_CS -eq 1 ]] && bin_require cs-fixer 'nextcloud/coding-standard:~1.2'; then
  if [[ -z "$(first_file "${CS_FILES[@]}")" ]]; then
    cat > .php-cs-fixer.dist.php <<'EOF'
<?php

declare(strict_types=1);

require_once './vendor-bin/cs-fixer/vendor/autoload.php';

use Nextcloud\CodingStandard\Config;

$config = new Config();
$config
	->getFinder()
	->notPath('build')
	->notPath('l10n')
	->notPath('node_modules')
	->notPath('src')
	->notPath('vendor')
	->notPath('vendor-bin')
	->in(__DIR__);

return $config;
EOF
    log "write .php-cs-fixer.dist.php"
  fi
  add_script cs:check '"php-cs-fixer fix --dry-run --diff"'
  add_script cs:fix '"php-cs-fixer fix"'
fi

if [[ $DO_PSALM -eq 1 ]] && bin_require psalm 'vimeo/psalm:~5.23'; then
  if [[ -z "$(first_file "${PSALM_FILES[@]}")" ]]; then
    cat > psalm.xml <<EOF
<?xml version="1.0"?>
<psalm
    errorLevel="1"
    resolveFromConfigFile="true"
    findUnusedBaselineEntry="false"
    findUnusedCode="true"
    phpVersion="$PHP_MIN"
    xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"
    xmlns="https://getpsalm.org/schema/config"
    xsi:schemaLocation="https://getpsalm.org/schema/config vendor/vimeo/psalm/config.xsd"
>
    <projectFiles>
        <directory name="lib" />
        <ignoreFiles>
            <directory name="vendor" />
        </ignoreFiles>
    </projectFiles>
    <!-- nextcloud/ocp n'a pas d'autoload : Psalm lit ses types et annotations taint ici. -->
    <extraFiles>
        <directory name="vendor" />
    </extraFiles>
    <!-- Controllers, jobs, listeners… sont instanciés par Nextcloud : Psalm les croit inutilisés. -->
    <issueHandlers>
        <UnusedClass errorLevel="suppress" />
        <PossiblyUnusedMethod errorLevel="suppress" />
    </issueHandlers>
</psalm>
EOF
    log "write psalm.xml (errorLevel 1, comme app_template)"
    log "todo  code existant : vendor/bin/psalm --set-baseline=psalm-baseline.xml fige l'existant ; relire les <Tainted…>"
  fi
  add_script psalm '"psalm --no-cache"'
fi

if [[ $DO_UNIT -eq 1 ]] && bin_require phpunit "phpunit/phpunit:$PHPUNIT_C"; then
  if [[ -z "$(first_file "${PHPUNIT_FILES[@]}")" ]]; then
    mkdir -p tests/Unit
    cat > tests/phpunit.xml <<EOF
<?xml version="1.0" encoding="utf-8"?>
<phpunit xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"
         bootstrap="bootstrap.php"
         cacheDirectory=".phpunit.cache">
    <testsuite name="$APP_ID">
        <directory suffix="Test.php">.</directory>
    </testsuite>
    <source>
        <include>
            <directory suffix=".php">../lib</directory>
        </include>
    </source>
</phpunit>
EOF
    log "write tests/phpunit.xml"
    if [[ ! -f tests/bootstrap.php ]]; then
      cat > tests/bootstrap.php <<EOF
<?php

declare(strict_types=1);

require_once __DIR__ . '/../../../tests/bootstrap.php';
require_once __DIR__ . '/../vendor/autoload.php';

\\OCP\\Server::get(\\OCP\\App\\IAppManager::class)->loadApp('$APP_ID');
EOF
      log "write tests/bootstrap.php (charge le bootstrap du serveur)"
    fi
  fi
  add_script test:unit '"phpunit -c tests/phpunit.xml --colors=always --fail-on-warning --fail-on-risky"'
fi

if [[ $DO_STAN -eq 1 ]] && bin_require phpstan 'phpstan/phpstan:~2.0'; then
  if [[ -z "$(first_file "${STAN_FILES[@]}")" ]]; then
    cat > phpstan.neon <<EOF
parameters:
    level: 6
    paths:
        - lib
    phpVersion:
        min: $PHP_MIN_ID
        max: 80500
    scanDirectories:
        - vendor/nextcloud/ocp
EOF
    log "write phpstan.neon"
  fi
  add_script phpstan '"phpstan analyse --memory-limit=1G"'
fi

if [[ $DO_MD -eq 1 ]] && bin_require phpmd 'phpmd/phpmd:~2.15'; then
  if [[ -z "$(first_file "${MD_FILES[@]}")" ]]; then
    cat > phpmd.xml.dist <<'EOF'
<?xml version="1.0"?>
<ruleset name="App (not Nextcloud standard)"
         xmlns="http://pmd.sf.net/ruleset/1.0.0"
         xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"
         xsi:schemaLocation="http://pmd.sf.net/ruleset/1.0.0 http://pmd.sf.net/ruleset_xml_schema.xsd">
    <description>not Nextcloud standard : complexité, taille et conception, ce que Psalm ne mesure pas</description>
    <rule ref="rulesets/codesize.xml"/>
    <rule ref="rulesets/design.xml"/>
</ruleset>
EOF
    log "write phpmd.xml.dist (not Nextcloud standard)"
  fi
  # error_reporting=24575 : sans les « Deprecated » que PHPMD 2.15 émet sur les PHP récents.
  add_script phpmd "\"@php -d error_reporting=24575 vendor/bin/phpmd lib text $(first_file "${MD_FILES[@]}")\""
fi

if [[ $DO_RECTOR -eq 1 ]] && bin_require rector 'rector/rector:~2.1'; then
  if [[ ! -f rector.php ]]; then
    cat > rector.php <<EOF
<?php

declare(strict_types=1);

use Rector\\Config\\RectorConfig;

return RectorConfig::configure()
	->withPaths([__DIR__ . '/lib'])
	->withPhpSets(php${PHP_MIN/./}: true)
	->withPreparedSets(deadCode: true, codeQuality: true, typeDeclarations: true);
EOF
    log "write rector.php (à lancer d'abord en --dry-run)"
  fi
  add_script rector '"rector"'
fi

if [[ $DO_OPENAPI -eq 1 ]] && bin_require openapi-extractor 'nextcloud/openapi-extractor:~1.8'; then
  add_script openapi '"generate-spec"'
fi

if [[ $DO_INF -eq 1 ]] && bin_require infection 'infection/infection'; then
  if [[ -z "$(first_file infection.json5 infection.json)" ]]; then
    cat > infection.json5 <<'EOF'
{
    "source": { "directories": ["lib"] },
    "phpUnit": { "configDir": "tests" },
    "mutators": { "@default": true }
}
EOF
    log "write infection.json5"
  fi
fi

# « composer run analyse » : les analyses qui ne sont ni Psalm, ni les tests (QUALITY_CMD du pipeline).
analyse=""
has phpstan/phpstan && analyse+='"@phpstan"'
has phpmd/phpmd && analyse+="${analyse:+, }\"@phpmd\""
[[ -n "$analyse" ]] && add_script analyse "[$analyse]"
add_script lint '"find . -name \\*.php -not -path \"./vendor*\" -not -path \"./node_modules/*\" -print0 | xargs -0 -n1 php -l"'

if [[ $DO_GRUMPHP -eq 1 ]]; then
  if [[ -z "$(first_file grumphp.yml grumphp.yml.dist)" ]]; then
    {
      echo "grumphp:"
      echo "    tasks:"
      echo "        composer:"
      echo "            no_check_publish: true"
      has nextcloud/coding-standard && { echo "        phpcsfixer:"; echo "            config: $(first_file "${CS_FILES[@]}")"; echo "            config_contains_finder: true"; }
      has phpstan/phpstan && echo "        phpstan: ~"
      has phpmd/phpmd && { echo "        phpmd:"; echo "            ruleset: ['$(first_file "${MD_FILES[@]}")']"; echo "            whitelist_patterns: ['/^lib\\//']"; }
      true
    } > grumphp.yml
    log "write grumphp.yml"
  fi
  allow_plugin phpro/grumphp
  try_require_dev phpro/grumphp || true
fi

if [[ $DO_DEPTRAC -eq 1 ]]; then
  try_require_dev deptrac/deptrac || true
  if [[ -d lib ]]; then deptrac_write_config lib; else log "warn  pas de dossier lib/ : deptrac.yaml non écrit"; fi
  if [[ -n "$(first_file grumphp.yml grumphp.yml.dist)" ]]; then grumphp_add_deptrac || true
  else log "todo  GrumPHP absent : quand il sera installé, ajouter la tâche deptrac à grumphp.yml"; fi
fi

if [[ -f package.json ]] && (( DO_ESLINT + DO_STYLELINT + DO_PLAYWRIGHT )); then
  if ! command -v npm >/dev/null 2>&1; then
    log "warn  npm introuvable : outils front non installés"
  else
    if [[ $DO_ESLINT -eq 1 ]]; then
      # La 8.x (config .eslintrc) est celle d'app_template.
      if npm install --save-dev '@nextcloud/eslint-config@8' 'eslint@8'; then
        if [[ -z "$(first_file .eslintrc.cjs .eslintrc.js eslint.config.js eslint.config.mjs)" ]]; then
          printf "module.exports = {\n\textends: ['@nextcloud'],\n}\n" > .eslintrc.cjs
          log "write .eslintrc.cjs"
        fi
      else log "warn  installation d'ESLint échouée"; fi
    fi
    if [[ $DO_STYLELINT -eq 1 ]]; then
      if npm install --save-dev @nextcloud/stylelint-config stylelint; then
        if [[ -z "$(first_file stylelint.config.js stylelint.config.cjs .stylelintrc.json)" ]]; then
          printf "module.exports = {\n\textends: '@nextcloud/stylelint-config',\n}\n" > stylelint.config.cjs
          log "write stylelint.config.cjs"
        fi
      else log "warn  installation de Stylelint échouée"; fi
    fi
    if [[ $DO_PLAYWRIGHT -eq 1 ]]; then
      npm install --save-dev @playwright/test @nextcloud/e2e-test-server \
        && log "todo  Playwright : npx playwright install, puis écrire playwright.config.ts (voir @nextcloud/e2e-test-server)" \
        || log "warn  installation de Playwright échouée"
    fi
  fi
fi

touch .gitignore
[[ -s .gitignore && -n "$(tail -c 1 .gitignore)" ]] && echo >> .gitignore
for p in '/vendor/' '/vendor-bin/*/vendor/' '/.php-cs-fixer.cache' '/tests/.phpunit.cache'; do
  grep -qxF -- "$p" .gitignore || printf '%s\n' "$p" >> .gitignore
done

log
log "Bilan :"
inventory | sed -n '/^Outils qualité/,$p' | tail -n +2
log
log "Si la pipeline est installée, relancer /stack-init pour mettre à jour .claude/stack.md."
