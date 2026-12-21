#!/usr/bin/env bash
# Détecte le framework et les outils qualité d'un projet PHP, puis propose d'installer ce qui manque :
# socle de la stack (PHPStan, stubs), runner de tests (PHPUnit, Pest, Codeception),
# Psalm (analyse taint : failles de sécurité), PHP-CS-Fixer, PHPMD, Rector, Infection, GrumPHP (hook pre-commit),
# Deptrac en option (dépendances entre couches, tâche ajoutée à grumphp.yml) et le binaire Cribelo.
# Usage : install-quality.sh [--check | --plan | --yes] [projet]   (défaut : dossier courant)
#   --check  inventaire seulement, rien n'est installé
#   --plan   inventaire + questions avec leur réponse par défaut, rien n'est installé (tests/run.sh)
#   --yes    installe la sélection recommandée sans poser de question
# Les fichiers de config existants ne sont jamais écrasés.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TEMPLATES="$(dirname "$HERE")"
# shellcheck source=../lib/install-quality-lib.sh
source "$TEMPLATES/lib/install-quality-lib.sh"
# shellcheck source=../lib/detect.sh
source "$TEMPLATES/lib/detect.sh"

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

# Apps Nextcloud : outils isolés dans vendor-bin/ et inventaire propre, tout est dans leur script.
if [[ "$(detect_stack "${TARGET:-$PWD}")" == nextcloud ]]; then
  args=()
  case "$MODE" in check) args=(--check) ;; plan) args=(--plan) ;; yes) args=(--yes) ;; esac
  exec bash "$TEMPLATES/nextcloud/install-quality.sh" "${args[@]+"${args[@]}"}" "${TARGET:-$PWD}"
fi

quality_enter "${TARGET:-$PWD}"

# --- Helpers -------------------------------------------------------------------

has_any() { local p; for p in "$@"; do composer_json_has "$p" && return 0; done; return 1; }

first_file() { local f; for f in "$@"; do [[ -f "$f" ]] && { printf '%s\n' "$f"; return 0; }; done; return 0; }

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

row() {
  # « ≈ » fait 3 octets : printf compterait mal sa largeur, on l'aligne à la main.
  if [[ "$1" == "≈" ]]; then printf '  ≈       %-14s %s\n' "$2" "${3:-}"
  else printf '  %-7s %-14s %s\n' "$1" "$2" "${3:-}"; fi
}

STACK="$(detect_stack "$DEST")"
CODE_DIRS=(); for d in src app lib; do [[ -d "$d" ]] && CODE_DIRS+=("$d"); done
TEST_DIRS=(); [[ -d tests ]] && TEST_DIRS+=(tests)

# Outils qui font à peu près le même travail qu'un outil du catalogue : s'il y en a un, on le signale
# et la question passe à « non » par défaut. Format : paquet Composer ou fichier/dossier, puis libellé.
EQUIV_CS=("squizlabs/php_codesniffer:PHP_CodeSniffer" "symplify/easy-coding-standard:Easy Coding Standard" "laravel/pint:Pint")
EQUIV_MD=("nunomaduro/phpinsights:PHP Insights")
EQUIV_HOOKS=("captainhook/captainhook:CaptainHook" "brainmaestro/composer-git-hooks:composer-git-hooks" "file:lefthook.yml:Lefthook" "file:.husky:Husky" "file:.pre-commit-config.yaml:pre-commit")

# equivalent EQUIV_XXX → libellés des équivalents présents, séparés par « , » (vide sinon).
equivalent() {
  local -n list="$1"; local e out="" key label
  for e in "${list[@]}"; do
    if [[ "$e" == file:* ]]; then
      e="${e#file:}"; key="${e%%:*}"; label="${e#*:}"
      [[ -e "$key" ]] && out+="${out:+, }$label"
    else
      key="${e%%:*}"; label="${e#*:}"
      composer_json_has "$key" && out+="${out:+, }$label"
    fi
  done
  printf '%s' "$out"
}

runner() {
  if composer_json_has pestphp/pest; then echo Pest
  elif composer_json_has codeception/codeception; then echo Codeception
  elif composer_json_has phpunit/phpunit; then echo PHPUnit
  fi
}

# --- Inventaire ----------------------------------------------------------------

inventory() {
  local r cs cfg pkg pl
  log
  if [[ -n "$STACK" ]]; then
    log "Framework : $(describe_stack "$DEST" "$STACK")"
  else
    log "Framework : aucun reconnu (Laravel, Symfony, Phalcon), PHP seul"
  fi
  log "PHP       : $(php -r 'echo PHP_VERSION;')"
  log "Code      : ${CODE_DIRS[*]:-aucun dossier src/, app/ ou lib/}${TEST_DIRS:+ · tests : ${TEST_DIRS[*]}}"
  log
  log "Outils qualité :"

  cfg="$(phpstan_config)"
  if composer_json_has phpstan/phpstan; then row ok PHPStan "${cfg:-sans config}"; else row manque PHPStan; fi

  pkg="$(psalm_package)"
  if [[ -n "$pkg" ]]; then
    cfg="$(psalm_config)"; pl="$(psalm_plugins)"
    row ok Psalm "${cfg:-sans config} · plugins : ${pl:-aucun}"
  else
    row manque Psalm "(analyse taint : sécurité)"
  fi

  r="$(runner)"
  if [[ -n "$r" ]]; then
    case "$r" in
      Pest) cfg="$(first_file tests/Pest.php)" ;;
      Codeception) cfg="$(first_file codeception.yml codeception.dist.yml)" ;;
      PHPUnit) cfg="$(first_file phpunit.xml phpunit.xml.dist phpunit.dist.xml)" ;;
    esac
    row ok "$r" "${cfg:-sans config}"
  else
    row manque "Tests" "(PHPUnit, Pest ou Codeception)"
  fi

  cs="$(first_file .php-cs-fixer.dist.php .php-cs-fixer.php .php_cs.dist .php_cs)"
  if has_any friendsofphp/php-cs-fixer php-cs-fixer/shim; then row ok PHP-CS-Fixer "${cs:-sans config}"
  elif [[ -n "$(equivalent EQUIV_CS)" ]]; then row "≈" PHP-CS-Fixer "absent, mais déjà : $(equivalent EQUIV_CS)"
  else row manque PHP-CS-Fixer; fi
  if composer_json_has laravel/pint; then row ok Pint "$(first_file pint.json)"; fi
  if composer_json_has squizlabs/php_codesniffer; then row ok PHPCS "$(first_file phpcs.xml phpcs.xml.dist .phpcs.xml .phpcs.xml.dist)"; fi

  cfg="$(first_file phpmd.xml phpmd.xml.dist phpmd.dist.xml)"
  if composer_json_has phpmd/phpmd; then row ok PHPMD "${cfg:-sans config}"
  elif [[ -n "$(equivalent EQUIV_MD)" ]]; then row "≈" PHPMD "absent, mais déjà : $(equivalent EQUIV_MD)"
  else row manque PHPMD; fi

  cfg="$(first_file rector.php)"
  if composer_json_has rector/rector; then row ok Rector "${cfg:-sans config}"; else row manque Rector; fi

  cfg="$(first_file infection.json5 infection.json infection.json.dist infection.json5.dist)"
  if composer_json_has infection/infection; then row ok Infection "${cfg:-sans config}"; else row manque Infection; fi

  cfg="$(first_file deptrac.yaml deptrac.yml deptrac.yaml.dist)"
  if composer_json_has deptrac/deptrac; then row ok Deptrac "${cfg:-sans config}"; else row manque Deptrac "(dépendances entre couches)"; fi

  cfg="$(first_file grumphp.yml grumphp.yaml grumphp.yml.dist grumphp.yaml.dist grumphp.dist.yml)"
  if has_any phpro/grumphp phpro/grumphp-shim; then row ok GrumPHP "${cfg:-sans config}"
  elif [[ -n "$(equivalent EQUIV_HOOKS)" ]]; then row "≈" GrumPHP "absent, mais hooks git déjà gérés par : $(equivalent EQUIV_HOOKS)"
  else row manque GrumPHP; fi

  if command -v cribelo >/dev/null 2>&1; then row ok Cribelo "$(cribelo --version 2>/dev/null | head -n 1)"; else row manque Cribelo "(binaire, hors Composer)"; fi

  if ! php -m 2>/dev/null | grep -Eiq '^(xdebug|pcov)$'; then
    log
    log "  note    ni Xdebug ni PCOV : Infection et la couverture de code ne fonctionneront pas"
  fi
}

inventory
[[ "$MODE" == check ]] && exit 0

# --- Choix ---------------------------------------------------------------------

log
log "Installation (Entrée = choix par défaut) :"

DO_SOCLE=0; DO_PSALM=0; DO_RUNNER=""; DO_CS=0; DO_MD=0; DO_RECTOR=0; DO_INF=0; DO_DEPTRAC=0; DO_GRUMPHP=0; DO_CRIBELO=0

# Socle de la stack : PHPStan + extensions, stubs Phalcon (script de la stack). Boost/Mate : entrée « ai ».
if [[ -n "$STACK" ]]; then
  def=O; composer_json_has phpstan/phpstan && def=N
  case "$STACK" in
    laravel) what="PHPStan + Larastan, Pint" ;;
    symfony) what="PHPStan + extensions symfony/doctrine/phpunit" ;;
    phalcon) what="PHPStan, stubs Phalcon" ;;
  esac
  ask "Socle $STACK ($what) ?" "$def" && DO_SOCLE=1
elif ! composer_json_has phpstan/phpstan; then
  ask "PHPStan ?" O && DO_SOCLE=1
fi

# Psalm : taint seulement (le typage reste à PHPStan). Présent sans le plugin du framework : proposer le plugin.
if [[ -z "$(psalm_package)" ]]; then
  ask "Psalm taint (analyse de sécurité : injections SQL, XSS, shell…) ?" O && DO_PSALM=1
elif psalm_plugin_missing "$STACK"; then
  ask "Psalm : ajouter le plugin $STACK (sources taint du framework : Request…) ?" O && DO_PSALM=1
fi

if [[ -z "$(runner)" ]]; then
  def_runner=1; [[ "$STACK" == laravel && -f tests/Pest.php ]] && def_runner=2
  if [[ "$MODE" == yes || "$MODE" == plan ]]; then
    choice="$def_runner"
    [[ "$MODE" == plan ]] && log "  Runner de tests → $(case "$choice" in 1) echo PHPUnit ;; 2) echo Pest ;; 3) echo Codeception ;; *) echo aucun ;; esac)"
  else
    log "  Runner de tests : 1) PHPUnit  2) Pest  3) Codeception  0) aucun"
    read -r -p "  Choix [$def_runner] " choice || true
    choice="${choice:-$def_runner}"
  fi
  case "$choice" in 1) DO_RUNNER=phpunit ;; 2) DO_RUNNER=pest ;; 3) DO_RUNNER=codeception ;; *) DO_RUNNER=none ;; esac
fi
HAS_TESTS=1; [[ -z "$(runner)" && ( -z "$DO_RUNNER" || "$DO_RUNNER" == none ) ]] && HAS_TESTS=0

if ! has_any friendsofphp/php-cs-fixer php-cs-fixer/shim; then
  eq="$(equivalent EQUIV_CS)"
  if composer_json_has laravel/pint || [[ "$STACK" == laravel ]]; then
    ask "PHP-CS-Fixer ? (Pint fait déjà le formatage sous Laravel)" N && DO_CS=1
  elif [[ -n "$eq" ]]; then
    ask "PHP-CS-Fixer ? (tu as déjà $eq, qui fait à peu près la même chose)" N && DO_CS=1
  elif [[ "$STACK" == symfony ]]; then
    ask "PHP-CS-Fixer (règles @Symfony, l'outil de formatage du framework) ?" O && DO_CS=1
  else
    ask "PHP-CS-Fixer ?" O && DO_CS=1
  fi
fi
if ! composer_json_has phpmd/phpmd; then
  eq="$(equivalent EQUIV_MD)"
  if [[ -n "$eq" ]]; then ask "PHPMD ? (tu as déjà $eq, qui fait à peu près la même chose)" N && DO_MD=1
  else ask "PHPMD ?" O && DO_MD=1; fi
fi
composer_json_has rector/rector || { ask "Rector (refactoring et montées de version PHP) ?" N && DO_RECTOR=1; }
if ! composer_json_has infection/infection; then
  if [[ $HAS_TESTS -eq 0 ]]; then
    ask "Infection ? (aucun runner de tests : inutile tant qu'il n'y a pas de tests)" N && DO_INF=1
  elif [[ "$DO_RUNNER" == pest || "$(runner)" == Pest ]]; then
    ask "Infection ? (Pest 3 a aussi son mode mutation : pest --mutate)" N && DO_INF=1
  else
    ask "Infection (tests de mutation, utilisé par /story) ?" O && DO_INF=1
  fi
fi
if ! composer_json_has deptrac/deptrac; then
  ask "Deptrac (dépendances entre couches : Domain, Application, Infrastructure ; règles dans deptrac.yaml) ?" N && DO_DEPTRAC=1
fi
if ! has_any phpro/grumphp phpro/grumphp-shim; then
  eq="$(equivalent EQUIV_HOOKS)"
  if [[ -n "$eq" ]]; then ask "GrumPHP ? (tes hooks git sont déjà gérés par $eq : deux gestionnaires se marcheraient dessus)" N && DO_GRUMPHP=1
  else ask "GrumPHP (hook pre-commit qui lance les outils ci-dessus) ?" O && DO_GRUMPHP=1; fi
fi
command -v cribelo >/dev/null 2>&1 || { ask "Cribelo (temps de relecture des diffs, binaire externe) ?" N && DO_CRIBELO=1; }

[[ "$MODE" == plan ]] && exit 0

# --- Installation --------------------------------------------------------------

paths_php() { # liste PHP des dossiers : __DIR__ . '/src', ...
  local out="" d
  for d in "${CODE_DIRS[@]}" "${TEST_DIRS[@]}"; do out+="${out:+, }__DIR__ . '/$d'"; done
  printf '%s' "$out"
}

need_dirs() {
  [[ ${#CODE_DIRS[@]} -gt 0 ]] && return 0
  log "warn  pas de dossier src/, app/ ou lib/ : $1 non écrit"
  return 1
}

# Runner d'abord : le script de la stack n'ajoute PHPUnit que si aucun runner n'est là.
case "$DO_RUNNER" in
  phpunit)
    try_require_dev phpunit/phpunit || true
    [[ -n "$(first_file phpunit.xml phpunit.xml.dist phpunit.dist.xml)" ]] \
      || log "todo  créer phpunit.xml.dist : vendor/bin/phpunit --generate-configuration"
    ;;
  pest)
    allow_plugin pestphp/pest-plugin
    pkgs=(pestphp/pest); [[ "$STACK" == laravel ]] && pkgs+=(pestphp/pest-plugin-laravel)
    if try_require_dev "${pkgs[@]}" && [[ ! -f tests/Pest.php ]]; then
      php vendor/bin/pest --init || log "warn  pest --init a échoué, lancer : vendor/bin/pest --init"
    fi
    ;;
  codeception)
    if try_require_dev codeception/codeception codeception/module-asserts && [[ -z "$(first_file codeception.yml codeception.dist.yml)" ]]; then
      php vendor/bin/codecept bootstrap || log "warn  codecept bootstrap a échoué, lancer : vendor/bin/codecept bootstrap"
    fi
    ;;
esac

if [[ $DO_SOCLE -eq 1 ]]; then
  if [[ -n "$STACK" ]]; then
    log; log "--- socle $STACK ---"
    no_runner=0; [[ "$DO_RUNNER" == none ]] && no_runner=1
    QUALITY_NO_RUNNER="$no_runner" bash "$TEMPLATES/$STACK/install-quality.sh" "$DEST" || log "warn  socle $STACK : échec, voir ci-dessus"
    log "--- fin socle ---"; log
  else
    allow_plugin phpstan/extension-installer
    require_dev phpstan/phpstan phpstan/extension-installer
    need_dirs phpstan.neon.dist && write_phpstan_if_missing "${CODE_DIRS[@]}"
  fi
fi

# Psalm après le socle : même framework, même dossiers de code. Pas dans grumphp.yml (trop lent pour un pre-commit).
if [[ $DO_PSALM -eq 1 ]]; then
  log; log "--- psalm taint ---"
  install_psalm_taint "$STACK" || true
  log "--- fin psalm ---"; log
fi

if [[ $DO_CS -eq 1 ]]; then
  try_require_dev friendsofphp/php-cs-fixer || try_require_dev php-cs-fixer/shim || true
  if [[ -z "$(first_file .php-cs-fixer.dist.php .php-cs-fixer.php .php_cs.dist .php_cs)" ]] && need_dirs .php-cs-fixer.dist.php; then
    rules="'@PSR12' => true"; [[ "$STACK" == symfony ]] && rules="'@Symfony' => true"
    cat > .php-cs-fixer.dist.php <<EOF
<?php

\$finder = (new PhpCsFixer\Finder())
    ->in([$(paths_php)]);

return (new PhpCsFixer\Config())
    ->setRules([$rules])
    ->setFinder(\$finder);
EOF
    log "write .php-cs-fixer.dist.php"
  fi
fi

if [[ $DO_MD -eq 1 ]]; then
  try_require_dev phpmd/phpmd || true
  if [[ -z "$(first_file phpmd.xml phpmd.xml.dist phpmd.dist.xml)" ]]; then
    # StaticAccess et ElseExpression : trop bruyants sur du code framework (façades, helpers).
    cat > phpmd.xml.dist <<'EOF'
<?xml version="1.0"?>
<ruleset name="Projet"
         xmlns="http://pmd.sf.net/ruleset/1.0.0"
         xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"
         xsi:schemaLocation="http://pmd.sf.net/ruleset/1.0.0 http://pmd.sf.net/ruleset_xml_schema.xsd">
    <description>Règles PHPMD du projet</description>
    <rule ref="rulesets/cleancode.xml">
        <exclude name="StaticAccess"/>
        <exclude name="ElseExpression"/>
    </rule>
    <rule ref="rulesets/codesize.xml"/>
    <rule ref="rulesets/design.xml"/>
    <rule ref="rulesets/naming.xml">
        <exclude name="ShortVariable"/>
    </rule>
    <rule ref="rulesets/unusedcode.xml"/>
</ruleset>
EOF
    log "write phpmd.xml.dist"
  fi
fi

if [[ $DO_RECTOR -eq 1 ]]; then
  try_require_dev rector/rector || true
  rmaj="$(installed_major rector/rector)"
  if [[ ! -f rector.php && -n "$rmaj" && "$rmaj" -ge 1 ]] && need_dirs rector.php; then
    cat > rector.php <<EOF
<?php

use Rector\Config\RectorConfig;

return RectorConfig::configure()
    ->withPaths([$(paths_php)])
    ->withPhpSets()
    ->withPreparedSets(deadCode: true, codeQuality: true);
EOF
    log "write rector.php (à lancer d'abord en --dry-run)"
  elif [[ ! -f rector.php && -n "$rmaj" ]]; then
    log "todo  Rector $rmaj : créer rector.php, voir vendor/bin/rector init"
  fi
fi

if [[ $DO_INF -eq 1 ]]; then
  allow_plugin infection/extension-installer
  pkgs=(infection/infection); [[ "$(runner)" == Codeception ]] && pkgs+=(infection/codeception-adapter)
  try_require_dev "${pkgs[@]}" || true
  if [[ -z "$(first_file infection.json5 infection.json infection.json.dist infection.json5.dist)" ]] && need_dirs infection.json5; then
    dirs=""; for d in "${CODE_DIRS[@]}"; do dirs+="${dirs:+, }\"$d\""; done
    tf=""; [[ "$(runner)" == Codeception ]] && tf=$'\n    "testFramework": "codeception",'
    cat > infection.json5 <<EOF
{
    "\$schema": "vendor/infection/infection/resources/schema.json",${tf}
    "source": {
        "directories": [$dirs]
    },
    "mutators": {
        "@default": true
    }
}
EOF
    log "write infection.json5"
  fi
fi

# Deptrac : installé et configuré avant GrumPHP, dont la tâche est ajoutée plus bas.
if [[ $DO_DEPTRAC -eq 1 ]]; then
  try_require_dev deptrac/deptrac || true
  need_dirs deptrac.yaml && deptrac_write_config "${CODE_DIRS[@]}"
fi

# GrumPHP en dernier : sa config liste les outils présents. Elle est écrite avant le require,
# sinon le plugin Composer en génère une par défaut.
if [[ $DO_GRUMPHP -eq 1 ]]; then
  if [[ -z "$(first_file grumphp.yml grumphp.yaml grumphp.yml.dist grumphp.yaml.dist grumphp.dist.yml)" ]]; then
    {
      echo "grumphp:"
      echo "    tasks:"
      echo "        composer:"
      echo "            no_check_publish: true"
      if has_any friendsofphp/php-cs-fixer php-cs-fixer/shim; then
        cs="$(first_file .php-cs-fixer.dist.php .php-cs-fixer.php)"
        echo "        phpcsfixer:"
        [[ -n "$cs" ]] && echo "            config: $cs"
        echo "            config_contains_finder: true"
      fi
      if composer_json_has phpmd/phpmd; then
        md="$(first_file phpmd.xml phpmd.xml.dist phpmd.dist.xml)"
        echo "        phpmd:"
        [[ -n "$md" ]] && echo "            ruleset: ['$md']"
        if [[ ${#CODE_DIRS[@]} -gt 0 ]]; then
          pat=""; for d in "${CODE_DIRS[@]}"; do pat+="${pat:+, }'/^$d\\//'"; done
          echo "            whitelist_patterns: [$pat]"
        fi
      fi
      composer_json_has phpstan/phpstan && echo "        phpstan: ~"
      if composer_json_has laravel/pint; then
        echo "        shell:"
        echo "            scripts:"
        echo "                - ['-c', 'vendor/bin/pint --test']"
      fi
    } > grumphp.yml
    log "write grumphp.yml (tests, Infection et Psalm non inclus : trop lents pour un pre-commit)"
  fi
  allow_plugin phpro/grumphp
  allow_plugin phpro/grumphp-shim
  if ! try_require_dev phpro/grumphp; then
    try_require_dev phpro/grumphp-shim || true
  fi
  if has_any phpro/grumphp phpro/grumphp-shim; then
    if [[ -d .git ]] || git rev-parse --git-dir >/dev/null 2>&1; then
      php vendor/bin/grumphp git:init >/dev/null 2>&1 && log "ok    hook git pre-commit (grumphp git:init)" \
        || log "warn  grumphp git:init a échoué, lancer : vendor/bin/grumphp git:init"
    else
      log "warn  pas de dépôt git : hook non installé (vendor/bin/grumphp git:init plus tard)"
    fi
  fi
fi

if [[ $DO_DEPTRAC -eq 1 ]]; then
  if [[ -n "$(first_file grumphp.yml grumphp.yaml grumphp.yml.dist grumphp.yaml.dist grumphp.dist.yml)" ]]; then
    grumphp_add_deptrac || true
  else
    log "todo  GrumPHP absent : quand il sera installé, ajouter la tâche deptrac à grumphp.yml (voir deptrac.yaml)"
  fi
fi

if [[ $DO_CRIBELO -eq 1 ]]; then
  if command -v brew >/dev/null 2>&1; then how="brew install cribelo/tap/cribelo"
  elif [[ "$(uname -s)" == MINGW* || "$(uname -s)" == MSYS* ]]; then how=""
  else how="curl -fsSL https://raw.githubusercontent.com/cribelo/cribelo/main/install.sh | sh"
  fi
  if [[ -z "$how" ]]; then
    log "todo  Cribelo : télécharger le binaire Windows sur https://github.com/cribelo/cribelo/releases et le mettre dans le PATH"
  elif bash -c "$how"; then
    log "ok    cribelo installé"
  else
    log "warn  installation de cribelo échouée : $how"
  fi
  log "note  le garde-fou Cribelo de la pipeline s'installe avec : templates/pipeline/install-pipeline.sh --cribelo"
fi

# --- Bilan ---------------------------------------------------------------------
log
log "Bilan :"
inventory | sed -n '/^Outils qualité/,$p' | tail -n +2
log
log "Si la pipeline est installée, relancer /stack-init pour mettre à jour .claude/stack.md."
