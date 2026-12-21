#!/usr/bin/env bash
# Préremplit stack.md à partir des fichiers du projet, sans rien deviner.
#
# Usage : stack-detect.sh [--write] [projet]
#   sans option : affiche ce qui est détecté et ce qui reste à trancher, ne modifie rien ;
#   --write     : écrit les valeurs détectées dans stack.md (dossier parent de ce script),
#                 seulement sur les lignes qui valent encore « À REMPLIR » ;
#   projet      : racine du projet, par défaut le dossier parent du dossier du harness (.opencode/..).
#
# Lu : composer.json et composer.lock (PHP, framework, paquets, autoload psr-4), phpunit.xml(.dist),
# phpstan, psalm, phpcs, PHP-CS-Fixer, Pint, grumphp.yml (tâches), infection, sources des stories.
# Ce qui n'est pas certain (deux formateurs, projet sous conteneur, plusieurs sources de stories…)
# est listé sous « À trancher » et laissé à « À REMPLIR » : c'est le travail de /stack-init.
set -uo pipefail

HDIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
STACK="$HDIR/stack.md"
WRITE=0
ROOT=""
for a in "$@"; do
  case "$a" in
    --write) WRITE=1 ;;
    -h|--help) awk 'NR == 1 { next } /^#/ { sub(/^# ?/, ""); print; next } { exit }' "${BASH_SOURCE[0]}"; exit 0 ;;
    -*) echo "Option inconnue : $a" >&2; exit 1 ;;
    *) ROOT="$a" ;;
  esac
done
ROOT="${ROOT:-$HDIR/..}"
[[ -d "$ROOT" ]] || { echo "Répertoire introuvable : $ROOT" >&2; exit 1; }
cd "$ROOT" || exit 1
ROOT="$(pwd)"

# Windows (Git Bash) : php existe parfois seulement en .bat.
if ! command -v php >/dev/null 2>&1 && command -v php.bat >/dev/null 2>&1; then
  php() { php.bat "$@"; }
fi
if ! command -v php >/dev/null 2>&1 && ! declare -F php >/dev/null; then
  echo "php introuvable : stack-detect ne peut pas lire composer.json. Remplir stack.md avec stack-init." >&2
  exit 1
fi
[[ -f composer.json ]] || { echo "Pas de composer.json dans $ROOT : projet vide ou non PHP, voir stack-init." >&2; exit 1; }

# composer.json et composer.lock aplatis en lignes séparées par des tabulations :
#   req <contrainte php> | plat <php de la plateforme> | pkg <nom> <contrainte> | lock <nom> <version>
#   psr4 prod|dev <namespace> <dossier>
COMPOSER="$(php -r '
$j = json_decode((string) file_get_contents("composer.json"), true) ?: [];
echo "req\t", $j["require"]["php"] ?? "", "\n";
echo "plat\t", $j["config"]["platform"]["php"] ?? "", "\n";
foreach (array_merge(["composer.json"], glob("vendor-bin/*/composer.json") ?: []) as $f) {
  $c2 = json_decode((string) file_get_contents($f), true) ?: [];
  foreach (["require", "require-dev"] as $s) { foreach ($c2[$s] ?? [] as $n => $c) { echo "pkg\t$n\t$c\n"; } }
}
foreach (["autoload" => "prod", "autoload-dev" => "dev"] as $k => $t) {
  foreach ($j[$k]["psr-4"] ?? [] as $ns => $dirs) { foreach ((array) $dirs as $d) { echo "psr4\t$t\t$ns\t$d\n"; } }
}
foreach (array_merge(glob("composer.lock") ?: [], glob("vendor-bin/*/composer.lock") ?: []) as $f) {
  $l = json_decode((string) file_get_contents($f), true) ?: [];
  foreach (array_merge($l["packages"] ?? [], $l["packages-dev"] ?? []) as $p) { echo "lock\t", $p["name"], "\t", ltrim($p["version"], "v"), "\n"; }
}
')" || { echo "composer.json illisible." >&2; exit 1; }

field() { printf '%s\n' "$COMPOSER" | awk -F'\t' -v k="$1" '$1 == k { print $2; exit }'; }
has_pkg() { printf '%s\n' "$COMPOSER" | awk -F'\t' -v n="$1" '$1 == "pkg" && $2 == n { f = 1 } END { exit !f }'; }
lock_v() { printf '%s\n' "$COMPOSER" | awk -F'\t' -v n="$1" '$1 == "lock" && $2 == n { print $3; exit }'; }
# Version installée, sinon contrainte de composer.json.
pkg_v() {
  local v; v="$(lock_v "$1")"
  [[ -n "$v" ]] && { echo "$v"; return; }
  printf '%s\n' "$COMPOSER" | awk -F'\t' -v n="$1" '$1 == "pkg" && $2 == n { print $3; exit }'
}
first_file() { local f; for f in "$@"; do [[ -f "$f" ]] && { echo "$f"; return 0; }; done; return 1; }
# 1 si la version $1 est au moins $2 (comparaison numérique point par point).
version_ge() { [[ "$(printf '%s\n%s\n' "$2" "$1" | sort -t. -k1,1n -k2,2n -k3,3n | head -n 1)" == "$2" ]]; }
join_by() { local s="$1"; shift; local out="" x; for x in "$@"; do out+="${out:+$s}$x"; done; printf '%s' "$out"; }

VALUES=""   # lignes « préfixe<TAB>valeur » à écrire dans stack.md
ASKS=""     # points à trancher par stack-init
set_val() { VALUES+="$1"$'\t'"$2"$'\n'; }
ask() { ASKS+="- $1"$'\n'; }

# --- Environnement ---------------------------------------------------------------------------
req_php="$(field req)"; plat_php="$(field plat)"
if [[ -n "$req_php" ]]; then
  set_val "- PHP :" "\`$req_php\` (\`require.php\`)${plat_php:+, plateforme $plat_php (\`config.platform.php\`)}"
else
  ask "PHP : aucune contrainte \`require.php\` dans composer.json, version à confirmer."
fi

FRAMEWORK=""
nc_attr() { grep -o "<$1 [^>]*>" appinfo/info.xml 2>/dev/null | head -n 1 | sed -n "s/.*$2=\"\([^\"]*\)\".*/\1/p"; }
if [[ -f appinfo/info.xml ]] && grep -q '<nextcloud ' appinfo/info.xml; then
  FRAMEWORK=nextcloud; fw="Nextcloud $(nc_attr nextcloud min-version) → $(nc_attr nextcloud max-version) (app)"
elif [[ -f artisan ]] || has_pkg laravel/framework; then FRAMEWORK=laravel; fw="Laravel $(pkg_v laravel/framework)"
elif [[ -f bin/console ]] || has_pkg symfony/framework-bundle; then FRAMEWORK=symfony; fw="Symfony $(pkg_v symfony/framework-bundle)"
elif has_pkg phalcon/phalcon || has_pkg ext-phalcon; then FRAMEWORK=phalcon; fw="Phalcon $(pkg_v phalcon/phalcon)$(pkg_v ext-phalcon)"
fi
if [[ -n "$FRAMEWORK" ]]; then
  extras=()
  for p in "doctrine/orm:Doctrine ORM" "api-platform/core:API Platform" "symfony/messenger:Messenger" \
           "livewire/livewire:Livewire" "filament/filament:Filament" "inertiajs/inertia-laravel:Inertia" \
           "nativephp/mobile:NativePHP Mobile" "nativephp/desktop:NativePHP Desktop" "nativephp/electron:NativePHP Desktop" \
           "laravel/boost:Laravel Boost" "symfony/ai-mate:Symfony AI Mate"; do
    has_pkg "${p%%:*}" && extras+=("${p#*:} $(pkg_v "${p%%:*}")")
  done
  set_val "- Framework :" "$(join_by ' · ' "${fw% }" "${extras[@]+"${extras[@]}"}")"
else
  ask "Framework : ni Nextcloud, ni Laravel, ni Symfony, ni Phalcon reconnu (appinfo/info.xml, artisan, bin/console, composer.json)."
fi

# Exécution : un indice de conteneur ne dit pas si les commandes y tournent ; on demande.
hints=()
first_file compose.yaml compose.yml docker-compose.yml docker-compose.yaml >/dev/null && hints+=("Docker Compose")
[[ -f Dockerfile ]] && hints+=("Dockerfile")
[[ -d .ddev ]] && hints+=("DDEV (.ddev/)")
has_pkg laravel/sail && hints+=("Laravel Sail")
{ [[ -f Caddyfile ]] || grep -qsi frankenphp Dockerfile; } && hints+=("FrankenPHP")
first_file Procfile app.json CHECKS >/dev/null && hints+=("déploiement Dokku/Heroku (Procfile, app.json)")
if [[ "$FRAMEWORK" == nextcloud ]]; then
  ask "Exécution : les tests d'une app Nextcloud demandent un serveur, l'app étant dans <serveur>/apps/<id>. En local ou dans un conteneur (nextcloud-docker-dev) ? Préfixer les commandes en conséquence."
elif (( ${#hints[@]} )); then
  ask "Exécution : indices $(join_by ', ' "${hints[@]}"). Les commandes ci-dessus sont écrites pour une exécution locale : les préfixer (\`docker compose exec app\`, \`ddev exec\`, \`./vendor/bin/sail\`) si le projet tourne dans un conteneur."
else
  set_val "- Exécution (local, Docker, DDEV, Sail) :" "local (ni conteneur, ni DDEV, ni Sail détecté)"
fi

# --- Tests ---------------------------------------------------------------------------------
PHPUNIT_XML="$(first_file phpunit.xml phpunit.xml.dist phpunit.dist.xml tests/phpunit.xml || true)"
tf=()
has_pkg pestphp/pest && tf+=("Pest $(pkg_v pestphp/pest)")
has_pkg phpunit/phpunit && tf+=("PHPUnit $(pkg_v phpunit/phpunit)")
has_pkg symfony/phpunit-bridge && ! has_pkg phpunit/phpunit && tf+=("PHPUnit Bridge $(pkg_v symfony/phpunit-bridge)")
has_pkg codeception/codeception && tf+=("Codeception $(pkg_v codeception/codeception)")
has_pkg behat/behat && tf+=("Behat $(pkg_v behat/behat)")
(( ${#tf[@]} )) && set_val "- Framework de tests :" "$(join_by ' + ' "${tf[@]}")${PHPUNIT_XML:+ (\`$PHPUNIT_XML\`)}"
has_pkg mockery/mockery && set_val "- Mocks :" "Mockery $(pkg_v mockery/mockery) (et doubles PHPUnit)"

TEST_CMD=""
if has_pkg codeception/codeception && ! has_pkg phpunit/phpunit && ! has_pkg pestphp/pest; then
  ask "TEST_CMD : Codeception seul ; quelle suite lancer (\`vendor/bin/codecept run\`, \`run unit\`…) ?"
elif [[ "$FRAMEWORK" == laravel ]] && { has_pkg pestphp/pest || has_pkg phpunit/phpunit; }; then
  TEST_CMD="php artisan test"
elif has_pkg pestphp/pest; then
  TEST_CMD="vendor/bin/pest"
elif has_pkg phpunit/phpunit; then
  TEST_CMD="vendor/bin/phpunit"
elif has_pkg symfony/phpunit-bridge; then
  ask "TEST_CMD : PHPUnit Bridge sans phpunit/phpunit : \`vendor/bin/simple-phpunit\` ou \`bin/phpunit\` ?"
else
  ask "TEST_CMD : aucun outil de test dans composer.json (PHPUnit ou Pest à installer ?)."
fi
[[ "$PHPUNIT_XML" == tests/phpunit.xml && "$TEST_CMD" == vendor/bin/phpunit ]] && TEST_CMD+=" -c tests/phpunit.xml"
# Rapports de couverture dans la config : la suite lancée par le pipeline s'en passe (plus rapide, sans pilote).
if [[ "$TEST_CMD" == vendor/bin/* && -n "$PHPUNIT_XML" ]] && grep -q '<report' "$PHPUNIT_XML"; then
  TEST_CMD+=" --no-coverage"
fi
if [[ -n "$TEST_CMD" ]]; then set_val "TEST_CMD:" "$TEST_CMD"; set_val "TEST_FILE_CMD:" "$TEST_CMD"; fi

# Dossier des tests : dossiers des testsuites de PHPUnit, réduits à leur racine commune ; sinon autoload-dev.
TEST_DIR=""
if [[ -n "$PHPUNIT_XML" && "$PHPUNIT_XML" != tests/phpunit.xml ]]; then
  dirs="$(sed -n '/<testsuites/,/<\/testsuites>/s#.*<directory[^>]*>[[:space:]]*\([^<]*[^<[:space:]]\)[[:space:]]*</directory>.*#\1#p' "$PHPUNIT_XML" \
          | sed 's#^\./##; s#/*$##' | sort -u)"
  [[ -n "$dirs" ]] && TEST_DIR="$(printf '%s\n' "$dirs" | awk -F/ '
    NR == 1 { n = split($0, c, "/"); next }
    { m = split($0, d, "/"); k = 0; while (k < n && k < m && c[k + 1] == d[k + 1]) k++; n = k }
    END { s = ""; for (i = 1; i <= n; i++) s = s (i > 1 ? "/" : "") c[i]; print s }')"
fi
if [[ -z "$TEST_DIR" ]]; then
  TEST_DIR="$(printf '%s\n' "$COMPOSER" | awk -F'\t' '$1 == "psr4" && $2 == "dev" && tolower($4) ~ /test/ { print $4; exit }' | sed 's#^\./##; s#/*$##')"
fi
[[ -z "$TEST_DIR" && -d tests ]] && TEST_DIR=tests
if [[ -n "$TEST_DIR" ]]; then set_val "TEST_DIR:" "$TEST_DIR"; else ask "TEST_DIR : aucun dossier de tests trouvé (phpunit.xml, autoload-dev, tests/)."; fi

if has_pkg zenstruck/foundry; then set_val "- Factories / fixtures :" "Foundry $(pkg_v zenstruck/foundry)"
elif has_pkg doctrine/doctrine-fixtures-bundle; then set_val "- Factories / fixtures :" "DoctrineFixturesBundle $(pkg_v doctrine/doctrine-fixtures-bundle)"
elif [[ "$FRAMEWORK" == laravel && -d database/factories ]]; then set_val "- Factories / fixtures :" "factories Eloquent (\`database/factories/\`)$(has_pkg fakerphp/faker && echo ', Faker')"
fi

# --- Analyse statique et sécurité --------------------------------------------------------------
# Tâches GrumPHP : clés directes du bloc « tasks: » de premier niveau sous « grumphp: ».
GRUMPHP_YML="$(first_file grumphp.yml grumphp.yml.dist grumphp.dist.yml || true)"
grumphp_tasks() {
  awk '
    /^[[:space:]]*(#.*)?$/ { next }
    { match($0, /^ */); ind = RLENGTH }
    !in_tasks && /^[[:space:]]*tasks:[[:space:]]*(#.*)?$/ && ind <= 4 { in_tasks = 1; tind = ind; child = -1; next }
    in_tasks {
      if (ind <= tind) exit
      if (child < 0) child = ind
      if (ind == child && match($0, /[A-Za-z0-9_]+:/)) { t = substr($0, RSTART, RLENGTH - 1); print t }
    }' "$GRUMPHP_YML"
}
# Option d'une tâche GrumPHP (ex. memory_limit de phpstan).
grumphp_opt() {
  awk -v task="$1" -v key="$2" '
    { match($0, /^ */); ind = RLENGTH }
    $0 ~ "^[[:space:]]*" task ":" { in_t = 1; tind = ind; next }
    in_t && /^[[:space:]]*[^[:space:]#]/ && ind <= tind { exit }
    in_t && $0 ~ "^[[:space:]]*" key ":" { sub("^[[:space:]]*" key ":[[:space:]]*", ""); gsub(/["'\'']/, ""); print; exit }' "$GRUMPHP_YML"
}
TASKS=""
[[ -n "$GRUMPHP_YML" ]] && TASKS="$(grumphp_tasks)"

PHPSTAN_NEON="$(first_file phpstan.neon phpstan.neon.dist phpstan.dist.neon || true)"
PSALM_XML="$(first_file psalm.xml psalm.xml.dist || true)"
PSALM_BIN=""
has_pkg vimeo/psalm && PSALM_BIN=vendor/bin/psalm
has_pkg psalm/phar && PSALM_BIN=vendor/bin/psalm.phar
static_desc=()
# Nextcloud : Psalm est l'analyse de référence, PHPStan passe en second (script composer « analyse »).
NC_PSALM=0
[[ "$FRAMEWORK" == nextcloud && -n "$PSALM_BIN" && -n "$PSALM_XML" ]] && NC_PSALM=1
(( NC_PSALM )) && has_pkg phpstan/phpstan && static_desc+=("PHPStan $(lock_v phpstan/phpstan)")
if (( ! NC_PSALM )) && { has_pkg phpstan/phpstan || has_pkg larastan/larastan || has_pkg nunomaduro/larastan; }; then
  cmd="vendor/bin/phpstan analyse --no-progress"
  mem=""; [[ -n "$TASKS" ]] && mem="$(grumphp_opt phpstan memory_limit)"
  [[ -n "$mem" ]] && cmd+=" --memory-limit=$mem"
  set_val "STATIC_CMD:" "$cmd"
  d="PHPStan $(lock_v phpstan/phpstan)"
  has_pkg larastan/larastan && d="Larastan $(pkg_v larastan/larastan) ($d)"
  if [[ -n "$PHPSTAN_NEON" ]]; then
    lvl="$(sed -n 's/^[[:space:]]*level:[[:space:]]*\([^[:space:]#]*\).*/\1/p' "$PHPSTAN_NEON" | head -n 1)"
    paths="$(awk '/^[[:space:]]*paths:/ { p = 1; next } p && /^[[:space:]]*-/ { sub(/^[[:space:]]*-[[:space:]]*/, ""); printf "%s%s", (n++ ? ", " : ""), $0; next } p { exit }' "$PHPSTAN_NEON")"
    d+="${lvl:+, niveau $lvl}${paths:+, chemins $paths} (\`$PHPSTAN_NEON\`)"
  else
    d+=", sans fichier de configuration"
    ask "STATIC_CMD : PHPStan installé sans phpstan.neon(.dist) ; niveau et chemins à passer en option ?"
  fi
  static_desc+=("${d// ,/,}")
elif [[ -n "$PSALM_BIN" && -n "$PSALM_XML" ]]; then
  set_val "STATIC_CMD:" "$PSALM_BIN --no-progress"
else
  set_val "STATIC_CMD:" ""
fi
if [[ -n "$PSALM_BIN" && -n "$PSALM_XML" ]]; then
  set_val "SECURITY_CMD:" "$PSALM_BIN --taint-analysis --no-progress"
  lvl="$(sed -n 's/.*errorLevel="\([0-9]*\)".*/\1/p' "$PSALM_XML" | head -n 1)"
  static_desc+=("Psalm $(pkg_v vimeo/psalm)$(pkg_v psalm/phar)${lvl:+, errorLevel $lvl} (\`$PSALM_XML\`)")
else
  set_val "SECURITY_CMD:" ""
  [[ -n "$PSALM_BIN" ]] && ask "SECURITY_CMD : Psalm installé sans psalm.xml(.dist) ; le configurer (\`$PSALM_BIN --init\`) ou laisser vide ?"
fi
has_pkg phpmd/phpmd && static_desc+=("PHPMD $(pkg_v phpmd/phpmd)$(first_file phpmd.xml phpmd.xml.dist >/dev/null && echo " (\`$(first_file phpmd.xml phpmd.xml.dist)\`)")")
has_pkg rector/rector && static_desc+=("Rector $(pkg_v rector/rector)")
if (( ${#static_desc[@]} )); then set_val "- Analyse statique et niveau :" "$(join_by ' ; ' "${static_desc[@]}")"
else set_val "- Analyse statique et niveau :" "aucune (ni PHPStan, ni Psalm)"; fi

# --- Formateur : un seul doit tourner dans le hook ----------------------------------------------
PHPCS_XML="$(first_file phpcs.xml phpcs.xml.dist .phpcs.xml .phpcs.xml.dist || true)"
FIXER_CONF="$(first_file .php-cs-fixer.php .php-cs-fixer.dist.php .php_cs .php_cs.dist || true)"
fmt_name=(); fmt_cmd=(); fmt_desc=()
if has_pkg laravel/pint; then
  fmt_name+=("Pint"); fmt_cmd+=("vendor/bin/pint")
  fmt_desc+=("Laravel Pint $(pkg_v laravel/pint)$([[ -f pint.json ]] && echo ' (`pint.json`)' || echo ', preset laravel')")
fi
if has_pkg friendsofphp/php-cs-fixer || has_pkg php-cs-fixer/shim || has_pkg nextcloud/coding-standard; then
  fmt_name+=("PHP-CS-Fixer"); fmt_cmd+=("vendor/bin/php-cs-fixer fix")
  fmt_desc+=("PHP-CS-Fixer $(pkg_v friendsofphp/php-cs-fixer)$(pkg_v php-cs-fixer/shim)$(has_pkg nextcloud/coding-standard && echo " nextcloud/coding-standard $(pkg_v nextcloud/coding-standard)")${FIXER_CONF:+ (\`$FIXER_CONF\`)}")
fi
if has_pkg squizlabs/php_codesniffer; then
  if [[ -n "$PHPCS_XML" ]]; then
    std="$(sed -n 's/.*<rule ref="\([^"/]*\)".*/\1/p' "$PHPCS_XML" | head -n 1)"
    fmt_name+=("PHP_CodeSniffer"); fmt_cmd+=("vendor/bin/phpcbf")
    fmt_desc+=("PHP_CodeSniffer $(pkg_v squizlabs/php_codesniffer)${std:+, standard $std} (\`$PHPCS_XML\`), correction via phpcbf")
  else
    ask "FORMAT_CMD : PHP_CodeSniffer installé sans phpcs.xml(.dist) : phpcbf appliquerait le standard PEAR. Ajouter un ruleset (PSR12 ?) ou ne pas l'utiliser comme formateur ?"
  fi
fi
case "${#fmt_name[@]}" in
  0) [[ "$ASKS" == *"FORMAT_CMD :"* ]] || { set_val "FORMAT_CMD:" ""; set_val "- Formateur :" "aucun"; } ;;
  1) set_val "FORMAT_CMD:" "${fmt_cmd[0]}"; set_val "- Formateur :" "${fmt_desc[0]}" ;;
  *)
    sugg="${fmt_name[0]}"
    [[ "$FRAMEWORK" == laravel && " ${fmt_name[*]} " == *" Pint "* ]] && sugg="Pint"
    ask "FORMAT_CMD : formateurs en doublon, $(join_by ' + ' "${fmt_name[@]}"). Le hook ne doit en lancer qu'un, sinon chacun défait le travail de l'autre si leurs règles divergent. Lequel formate (par défaut : $sugg) ? L'autre reste, au mieux, en vérification dans GrumPHP ou la CI, avec des règles alignées. Détail : $(join_by ' ; ' "${fmt_desc[@]}")."
    ;;
esac

set_val "SYNTAX_CMD:" "php -l"

# --- Mutation -----------------------------------------------------------------------------------
INFECTION_CONF="$(first_file infection.json5 infection.json infection.json.dist infection.json5.dist || true)"
MUTATION=0
if has_pkg infection/infection; then
  iv="$(lock_v infection/infection)"
  if [[ -z "$INFECTION_CONF" ]]; then
    ask "MUTATION_CMD : Infection installé sans infection.json5 ; le configurer (\`vendor/bin/infection --init\`) ou laisser vide ?"
  elif [[ -z "$iv" ]]; then
    ask "MUTATION_CMD : version d'Infection inconnue (pas de composer.lock) ; \`--git-diff-base\` exige la 0.25 ou plus."
  elif version_ge "$iv" 0.25; then
    set_val "MUTATION_CMD:" "vendor/bin/infection --git-diff-filter=AM --git-diff-base=HEAD --threads=max --show-mutations --no-progress"
    MUTATION=1
  else
    ask "MUTATION_CMD : Infection $iv ne connaît pas \`--git-diff-base\` (0.25 ou plus) : mettre à jour, ou lancer Infection sur tout le projet ?"
  fi
else
  set_val "MUTATION_CMD:" ""
fi

# --- GrumPHP : contrôles qui ne doublonnent pas TEST_CMD, STATIC_CMD, SECURITY_CMD, MUTATION_CMD --
if [[ -n "$GRUMPHP_YML" ]] && { has_pkg phpro/grumphp || has_pkg phpro/grumphp-shim; }; then
  keep=(); dropped=()
  while IFS= read -r t; do
    [[ -n "$t" ]] || continue
    case "$t" in
      phpunit|phpunitbridge|pest|paratest|codeception|atoum|phpspec|clover_coverage|phpstan|psalm) dropped+=("$t") ;;
      infection) if (( MUTATION )); then dropped+=("$t"); else keep+=("$t"); fi ;;
      *) keep+=("$t") ;;
    esac
  done <<< "$TASKS"
  if (( ${#keep[@]} )); then
    set_val "QUALITY_CMD:" "vendor/bin/grumphp run --tasks=$(join_by , "${keep[@]}")"
  else
    set_val "QUALITY_CMD:" ""
  fi
  [[ -z "$TASKS" ]] && ask "QUALITY_CMD : aucune tâche lue dans $GRUMPHP_YML (imports ?) ; liste à vérifier."
  GRUMPHP_NOTE="tâches $(join_by ', ' $TASKS)${dropped[*]+ ; exclues car déjà lancées ailleurs : $(join_by ', ' "${dropped[@]}")}"
else
  if [[ "$FRAMEWORK" == nextcloud ]] && grep -q '"analyse"' composer.json; then
    set_val "QUALITY_CMD:" "composer run analyse"
  else
    set_val "QUALITY_CMD:" ""
  fi
  GRUMPHP_NOTE=""
  [[ -n "$GRUMPHP_YML" ]] && ask "QUALITY_CMD : $GRUMPHP_YML présent mais phpro/grumphp absent de composer.json."
fi

# --- Revue -------------------------------------------------------------------------------------
if [[ -n "${OPENROUTER_API_KEY:-}" ]] && command -v jq >/dev/null 2>&1 && command -v curl >/dev/null 2>&1; then
  set_val "REVIEW_MODE:" "openrouter"
fi

# --- User stories ------------------------------------------------------------------------------
stories=()
while IFS= read -r f; do [[ -n "$f" ]] && stories+=("$f"); done < <(
  { find . -maxdepth 1 -type f -iname '*stor*.md'
    [[ -d docs ]] && find docs -maxdepth 2 \( -type f -iname '*stor*.md' -o -type d -iname '*stor*' \) ; } 2>/dev/null \
  | sed 's#^\./##' | sort)
if (( ${#stories[@]} == 1 )); then
  s="${stories[0]}"; [[ -d "$s" ]] && s="$s/"
  set_val "STORIES_SOURCE:" "$s"
  prefixes="$(grep -rhoE '^#+ .*\b[A-Z]+-[0-9]+' "${stories[0]}" 2>/dev/null | grep -oE '\b[A-Z]+-[0-9]+' | sed 's/-[0-9]*$//' | sort -u)"
  if [[ -n "$prefixes" && "$(printf '%s\n' "$prefixes" | wc -l | tr -d ' ')" == 1 ]]; then
    set_val "STORIES_ID:" "$prefixes-[0-9]+"
  else
    ask "STORIES_ID : format d'identifiant non déduit de $s${prefixes:+ (préfixes : $(join_by ', ' $prefixes))} ; défaut \`[A-Z]+-[0-9]+\`."
  fi
elif (( ${#stories[@]} > 1 )); then
  ask "STORIES_SOURCE : plusieurs sources possibles ($(join_by ', ' "${stories[@]}")) ; lesquelles garder ?"
else
  ask "STORIES_SOURCE : aucun fichier de stories trouvé ; demander où elles sont (fichier, dossier, \`mcp:<outil>:<référence>\`) ou laisser vide."
fi

# --- Conventions -------------------------------------------------------------------------------
psr4_list() {
  printf '%s\n' "$COMPOSER" | awk -F'\t' -v t="$1" '$1 == "psr4" && $2 == t { ns = $3; gsub(/\\\\/, "\\", ns); printf "%s`%s` → `%s`", (n++ ? ", " : ""), ns, $4 }'
}
prod="$(psr4_list prod)"; dev="$(psr4_list dev)"
if [[ -n "$prod$dev" ]]; then
  set_val "- Namespaces PSR-4 (\`autoload\`, \`autoload-dev\`) :" "${prod:-aucun}${dev:+ ; dev : $dev}"
else
  ask "Namespaces PSR-4 : aucun \`autoload.psr-4\` dans composer.json (classmap ?)."
fi

# strict_types : compté sur les dossiers psr-4 de production.
src_dirs=()
while IFS= read -r d; do [[ -n "$d" && -d "$d" ]] && src_dirs+=("$d"); done < <(printf '%s\n' "$COMPOSER" | awk -F'\t' '$1 == "psr4" && $2 == "prod" { print $4 }')
if (( ${#src_dirs[@]} )); then
  total="$(find "${src_dirs[@]}" -name '*.php' -type f 2>/dev/null | wc -l | tr -d ' ')"
  strict="$(find "${src_dirs[@]}" -name '*.php' -type f -exec grep -lE 'declare\(strict_types=1\)' {} + 2>/dev/null | wc -l | tr -d ' ')"
  if (( total == 0 )); then :
  elif (( strict == total )); then set_val "- \`declare(strict_types=1)\` :" "oui ($strict/$total fichiers de $(join_by ', ' "${src_dirs[@]}"))"
  elif (( strict == 0 )); then set_val "- \`declare(strict_types=1)\` :" "non (0/$total fichiers de $(join_by ', ' "${src_dirs[@]}"))"
  else ask "\`declare(strict_types=1)\` : présent dans $strict fichiers sur $total ($(join_by ', ' "${src_dirs[@]}")) ; l'exiger pour le nouveau code ?"
  fi
fi

# --- Sortie ------------------------------------------------------------------------------------
echo "stack-detect : $ROOT"
echo
echo "Détecté :"
printf '%s' "$VALUES" | awk -F'\t' 'NF { print "  " $1 " " $2 }'
[[ -n "$GRUMPHP_NOTE" ]] && echo "  (GrumPHP : $GRUMPHP_NOTE)"
echo
if [[ -n "$ASKS" ]]; then
  echo "À trancher par stack-init :"
  printf '%s' "$ASKS" | sed 's/^/  /'
else
  echo "Rien d'ambigu détecté."
fi

(( WRITE )) || exit 0
[[ -f "$STACK" ]] || { echo "stack.md introuvable : $STACK" >&2; exit 1; }
# Remplacement en PHP : les valeurs contiennent des \ (namespaces), / et & que sed interpréterait.
printf '%s' "$VALUES" | php -r '
$file = $argv[1];
$pairs = [];
foreach (explode("\n", stream_get_contents(STDIN)) as $l) {
  if ($l === "") { continue; }
  [$prefix, $value] = array_pad(explode("\t", $l, 2), 2, "");
  $pairs[$prefix] = $value;
}
$lines = preg_split("/(?<=\n)/", (string) file_get_contents($file));
$n = 0; $kept = [];
foreach ($lines as $i => $line) {
  $eol = preg_match("/\r?\n$/", $line, $m) ? $m[0] : "";
  $body = substr($line, 0, strlen($line) - strlen($eol));
  foreach ($pairs as $prefix => $value) {
    if (strpos($body, $prefix) !== 0) { continue; }
    if (trim(substr($body, strlen($prefix))) === "À REMPLIR") {
      $lines[$i] = $prefix . ($value === "" ? "" : " " . $value) . $eol;
      $n++;
    } elseif (preg_match("/^[A-Z_]+:$/", $prefix) && trim(substr($body, strlen($prefix))) !== $value) {
      $kept[] = "  " . $body . "  (détecté : " . ($value === "" ? "vide" : $value) . ")";
    }
    break;
  }
}
file_put_contents($file, implode("", $lines));
$left = preg_match_all("/À REMPLIR/u", implode("", $lines));
echo "\nstack.md : $n ligne(s) remplie(s).\n";
if ($kept) { echo "Commandes déjà présentes, différentes de la détection, conservées :\n", implode("\n", $kept), "\n"; }
echo $left ? "Reste $left « À REMPLIR » : lancer stack-init.\n" : "Plus aucun « À REMPLIR ». stack-init reste utile pour vérifier les commandes et choisir le reviewer.\n";
' "$STACK"
