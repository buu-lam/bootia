#!/usr/bin/env bash
# Installe PHPStan (+ extensions symfony, doctrine, phpunit) et Symfony AI Mate si la version le permet.
# Usage : install-quality.sh <projet>
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../lib/install-quality-lib.sh
source "$HERE/../lib/install-quality-lib.sh"

quality_enter "${1:?Usage: install-quality.sh <projet>}"

major="$(installed_major symfony/framework-bundle)"
log "Symfony ${major:-?}"

allow_plugin phpstan/extension-installer
require_dev phpstan/phpstan phpstan/extension-installer phpstan/phpstan-symfony
if composer_json_has doctrine/orm || composer_json_has doctrine/doctrine-bundle; then
  try_require_dev phpstan/phpstan-doctrine || true
fi

ensure_unit_runner
if composer_json_has phpunit/phpunit || composer_json_has symfony/phpunit-bridge; then
  try_require_dev phpstan/phpstan-phpunit || true
fi

if [[ -d src ]]; then
  write_phpstan_if_missing src
fi

# Symfony AI Mate : versions récentes seulement ; un échec n'est pas bloquant.
if [[ -n "$major" && "$major" -ge 6 ]]; then
  allow_plugin symfony/ai-mate-composer-plugin
  if try_require_dev symfony/ai-mate && [[ -x vendor/bin/mate ]]; then
    if vendor/bin/mate init --no-interaction && composer dump-autoload --no-interaction && vendor/bin/mate discover; then
      log "ok    mate init / discover"
    else
      log "warn  mate a échoué, lancer : vendor/bin/mate init && composer dump-autoload && vendor/bin/mate discover"
    fi
  fi
else
  log "skip  symfony/ai-mate (Symfony ${major:-?})"
fi

log
log "Fini. Pour que phpstan-symfony voie le container : bin/console cache:warmup --env=dev, puis containerXmlPath dans phpstan.neon."
log "Mate peut avoir écrit un bloc dans AGENTS.md : le garder avec les règles bootia."
