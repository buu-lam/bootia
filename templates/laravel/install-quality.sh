#!/usr/bin/env bash
# Installe PHPStan + Larastan, Pint, Pest ou PHPUnit. Laravel Boost : voir install-ai-tool.sh (entrée « ai »).
# Usage : install-quality.sh [projet]   (défaut : dossier courant)
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../lib/install-quality-lib.sh
source "$HERE/../lib/install-quality-lib.sh"

quality_enter "${1:-$PWD}"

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

log
log "Fini."
