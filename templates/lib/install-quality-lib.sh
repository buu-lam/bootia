#!/usr/bin/env bash
# Helpers pour templates/*/install-quality.sh (source uniquement).

log() { printf '%s\n' "$*"; }
die() { printf '%s\n' "$*" >&2; exit 1; }

quality_enter() {
  local dest="${1:-.}"
  [[ -d "$dest" ]] || die "Répertoire introuvable: $dest"
  cd "$dest"
  DEST="$(pwd)"
  [[ -f composer.json ]] || die "composer.json introuvable dans $DEST"
  # Windows (Git Bash) : php et composer existent parfois seulement en .bat.
  if ! command -v composer >/dev/null 2>&1 && command -v composer.bat >/dev/null 2>&1; then
    composer() { composer.bat "$@"; }
  fi
  if ! command -v php >/dev/null 2>&1 && command -v php.bat >/dev/null 2>&1; then
    php() { php.bat "$@"; }
  fi
  command -v composer >/dev/null 2>&1 || die "composer n'est pas dans le PATH"
  command -v php >/dev/null 2>&1 || die "php n'est pas dans le PATH"
  log "Qualité → $DEST"
}

# Le code PHP passé à php -r tient sur une ligne : un .bat Windows coupe au premier saut de ligne.
composer_json_has() {
  php -r '$c = json_decode(file_get_contents("composer.json"), true); $n = $argv[1]; exit((isset($c["require"][$n]) || isset($c["require-dev"][$n])) ? 0 : 1);' "$1"
}

allow_plugin() {
  composer config --no-interaction "allow-plugins.$1" true
}

require_dev() {
  local pkgs=() p
  for p in "$@"; do
    if composer_json_has "$p"; then
      log "skip  $p"
    else
      pkgs+=("$p")
    fi
  done
  [[ ${#pkgs[@]} -eq 0 ]] && return 0
  log "composer require --dev ${pkgs[*]}"
  composer require --dev --no-interaction "${pkgs[@]}"
}

phpstan_config() {
  if [[ -f phpstan.neon ]]; then
    printf '%s\n' phpstan.neon
  elif [[ -f phpstan.neon.dist ]]; then
    printf '%s\n' phpstan.neon.dist
  elif [[ -f phpstan.dist.neon ]]; then
    printf '%s\n' phpstan.dist.neon
  fi
}

write_phpstan_if_missing() {
  local cfg extra=""
  cfg="$(phpstan_config)"
  if [[ -n "$cfg" ]]; then
    log "skip  $cfg (déjà présent, level inchangé)"
    return 0
  fi
  if [[ -n "${PHPSTAN_SCAN_DIRS:-}" ]]; then
    extra="$(printf '    scanDirectories:\n        - %s\n' "$PHPSTAN_SCAN_DIRS")"
  fi
  cat > phpstan.neon.dist <<EOF
parameters:
    paths:
$(printf '        - %s\n' "$@")
    level: 6
${extra}
EOF
  log "write phpstan.neon.dist"
}

ensure_unit_runner() {
  if composer_json_has phpunit/phpunit || composer_json_has pestphp/pest || composer_json_has codeception/codeception; then
    log "skip  runner unitaire (déjà présent)"
    return 0
  fi
  # Posé par templates/quality/install-quality.sh quand l'utilisateur a choisi « aucun » runner.
  if [[ "${QUALITY_NO_RUNNER:-}" == 1 ]]; then
    log "skip  runner unitaire (aucun choisi)"
    return 0
  fi
  require_dev phpunit/phpunit
}

# Comme require_dev, mais un échec (version incompatible…) n'arrête pas le script.
try_require_dev() {
  if ! ( require_dev "$@" ); then
    log "warn  composer require --dev $* a échoué (version incompatible ?), ignoré"
    return 1
  fi
}

# Version majeure installée d'un paquet (composer.lock), vide si absent.
installed_major() {
  [[ -f composer.lock ]] || return 0
  php -r '$l = json_decode(file_get_contents("composer.lock"), true); foreach (array_merge($l["packages"] ?? [], $l["packages-dev"] ?? []) as $p) { if ($p["name"] === $argv[1]) { echo (int) ltrim($p["version"], "v"); exit; } }' "$1"
}
