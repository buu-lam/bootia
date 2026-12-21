#!/usr/bin/env bash
# Installe Laravel Boost (outil IA de la stack Laravel) : appelé par templates/user/install-ai.sh.
# Laravel 10 et + ; un échec n'est pas bloquant.
# Usage : install-ai-tool.sh [projet]   (défaut : dossier courant)
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../lib/install-quality-lib.sh
source "$HERE/../lib/install-quality-lib.sh"

quality_enter "${1:-$PWD}"

major="$(installed_major laravel/framework)"
log "Laravel ${major:-?}"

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
log "Boost peut avoir écrit dans AGENTS.md ou CLAUDE.md : garder son bloc et les règles bootia."
