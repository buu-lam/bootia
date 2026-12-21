#!/usr/bin/env bash
# Installe PHPStan (+ extensions symfony, doctrine, phpunit). Symfony AI Mate : voir install-ai-tool.sh (entrée « ai »).
# Usage : install-quality.sh [projet]   (défaut : dossier courant)
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../lib/install-quality-lib.sh
source "$HERE/../lib/install-quality-lib.sh"

quality_enter "${1:-$PWD}"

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

log
log "Fini. Pour que phpstan-symfony voie le container : bin/console cache:warmup --env=dev, puis containerXmlPath dans phpstan.neon."
