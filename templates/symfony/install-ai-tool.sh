#!/usr/bin/env bash
# Installe Symfony AI Mate (outil IA de la stack Symfony) : appelé par templates/user/install-ai.sh.
# Versions récentes de Symfony seulement ; un échec n'est pas bloquant.
# Usage : install-ai-tool.sh [projet]   (défaut : dossier courant)
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../lib/install-quality-lib.sh
source "$HERE/../lib/install-quality-lib.sh"

quality_enter "${1:-$PWD}"

major="$(installed_major symfony/framework-bundle)"
log "Symfony ${major:-?}"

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
log "Mate peut avoir écrit un bloc dans AGENTS.md : le garder avec les règles bootia."
