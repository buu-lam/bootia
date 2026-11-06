#!/usr/bin/env bash
# Installe PHPStan + Larastan, Pint, Pest ou PHPUnit, et Laravel Boost si la version le permet.
# Usage : install-quality.sh <projet>
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../lib/install-quality-lib.sh
source "$HERE/../lib/install-quality-lib.sh"

quality_enter "${1:?Usage: install-quality.sh <projet>}"

major="$(installed_major laravel/framework)"
log "Laravel ${major:-?}"

allow_plugin phpstan/extension-installer
require_dev phpstan/phpstan phpstan/extension-installer laravel/pint
# Composer choisit la version de Larastan compatible ; garder l'ancien paquet s'il est là.
if ! composer_json_has nunomaduro/larastan; then
  try_require_dev larastan/larastan || true
fi

if [[ -f tests/Pest.php ]]; then
  allow_plugin pestphp/pest-plugin
  try_require_dev pestphp/pest pestphp/pest-plugin-laravel || true
else
  ensure_unit_runner
fi

if [[ -d app ]]; then
  write_phpstan_if_missing app
fi

# Laravel Boost : Laravel 10 et +.
if [[ -n "$major" && "$major" -ge 10 ]]; then
  if try_require_dev laravel/boost; then
    if php artisan boost:install --no-interaction; then
      log "ok    boost:install (relancer sans --no-interaction pour choisir les agents)"
    else
      log "warn  boost:install a échoué, lancer : php artisan boost:install"
    fi
  fi
else
  log "skip  laravel/boost (Laravel ${major:-?} < 10)"
fi

log
log "Fini. Boost peut avoir écrit dans AGENTS.md ou CLAUDE.md : garder son bloc et les règles bootia."
