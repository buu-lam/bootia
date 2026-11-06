#!/usr/bin/env bash
# Installe PHPStan, un runner de tests, et les stubs Phalcon de la bonne version (3.4, 4, 5).
# Phalcon 6 (paquet Composer) n'a pas besoin de stubs.
# Usage : install-quality.sh <projet>
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../lib/install-quality-lib.sh
source "$HERE/../lib/install-quality-lib.sh"

quality_enter "${1:?Usage: install-quality.sh <projet>}"

# Version majeure : paquet v6, sinon extension chargée, sinon contrainte ext-phalcon.
major="$(installed_major phalcon/phalcon)"
if [[ -z "$major" ]]; then
  major="$(php -r 'echo (int) phpversion("phalcon") ?: "";')"
fi
if [[ -z "$major" || "$major" == "0" ]]; then
  major="$(php -r '$c = json_decode(file_get_contents("composer.json"), true); $v = $c["require"]["ext-phalcon"] ?? ""; if (preg_match("/(\d+)/", $v, $m)) echo $m[1];')"
fi
log "Phalcon ${major:-?}"

allow_plugin phpstan/extension-installer
require_dev phpstan/phpstan phpstan/extension-installer

ensure_unit_runner
if composer_json_has phpunit/phpunit; then
  try_require_dev phpstan/phpstan-phpunit || true
fi

stubs=""
case "$major" in
  3) stubs="phalcon/ide-stubs:^3.4" ;;
  4) stubs="phalcon/ide-stubs:^4.0" ;;
  5) stubs="phalcon/ide-stubs:^5.0" ;;
  6) log "skip  phalcon/ide-stubs (Phalcon 6 : types dans vendor/phalcon/phalcon)" ;;
  *) log "warn  version Phalcon inconnue : stubs non installés" ;;
esac
if [[ -n "$stubs" ]] && ! composer_json_has phalcon/ide-stubs; then
  log "composer require --dev $stubs"
  composer require --dev --no-interaction "$stubs" || log "warn  $stubs a échoué"
fi

paths=()
[[ -d app ]] && paths+=(app)
[[ -d src ]] && paths+=(src)
if [[ ${#paths[@]} -gt 0 ]]; then
  if [[ -n "$stubs" ]]; then
    PHPSTAN_SCAN_DIRS=vendor/phalcon/ide-stubs/src write_phpstan_if_missing "${paths[@]}"
  else
    write_phpstan_if_missing "${paths[@]}"
  fi
fi

cfg="$(phpstan_config)"
if [[ -n "$stubs" && -n "$cfg" ]] && ! grep -q 'ide-stubs' "$cfg"; then
  log "todo  ajouter dans $cfg :"
  log "        parameters:"
  log "            scanDirectories:"
  log "                - vendor/phalcon/ide-stubs/src"
fi

log
log "Fini. Pas d'équivalent officiel à Laravel Boost pour Phalcon : les stubs sont la principale aide pour l'agent."
