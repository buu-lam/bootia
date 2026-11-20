#!/usr/bin/env bash
# Détection de la stack d'un projet PHP, sans dépendre de php (source uniquement).
# detect_stack <projet>  → affiche "laravel", "symfony", "phalcon" ou rien.
# lock_version <projet> <paquet> → version installée d'après composer.lock (ex. 6.4.12), ou rien.

lock_version() {
  local lock="$1/composer.lock"
  [[ -f "$lock" ]] || return 0
  # Dans composer.lock, "version" suit "name" dans le même bloc de paquet.
  awk -v pkg="\"$2\"" '
    $0 ~ "\"name\": " pkg { found = 1; next }
    found && /"version":/ { gsub(/[",v ]/, "", $2); print $2; exit }
    found && /"name":/ { found = 0 }
  ' FS=': ' "$lock"
}

json_has() {
  [[ -f "$1/composer.json" ]] && grep -q "\"$2\"" "$1/composer.json"
}

detect_stack() {
  local d="$1"
  if [[ -f "$d/artisan" ]] || json_has "$d" laravel/framework; then
    echo laravel
  elif [[ -f "$d/bin/console" ]] || json_has "$d" symfony/framework-bundle; then
    echo symfony
  elif json_has "$d" phalcon/phalcon || json_has "$d" ext-phalcon; then
    echo phalcon
  fi
}

# Résumé lisible : "Symfony 6.4.12 · Doctrine ORM 2.19 · PHPUnit 9.6"
describe_stack() {
  local d="$1" st="$2" out="" v p label
  case "$st" in
    laravel) set -- "laravel/framework:Laravel" "filament/filament:Filament" "livewire/livewire:Livewire" "pestphp/pest:Pest" "phpunit/phpunit:PHPUnit" "laravel/boost:Boost" ;;
    symfony) set -- "symfony/framework-bundle:Symfony" "doctrine/orm:Doctrine ORM" "phpunit/phpunit:PHPUnit" "codeception/codeception:Codeception" "symfony/ai-mate:Mate" ;;
    phalcon) set -- "phalcon/phalcon:Phalcon" "phalcon/ide-stubs:ide-stubs" "phpunit/phpunit:PHPUnit" "codeception/codeception:Codeception" ;;
    *) return 0 ;;
  esac
  for p in "$@"; do
    label="${p#*:}"
    v="$(lock_version "$d" "${p%%:*}")"
    [[ -n "$v" ]] && out+="${out:+ · }$label $v"
  done
  if [[ "$st" == phalcon && "$out" != *"Phalcon "* ]] && [[ -f "$d/composer.json" ]]; then
    v="$(grep -o '"ext-phalcon"[^,}]*' "$d/composer.json" | sed 's/.*: *"\(.*\)"/\1/')"
    [[ -n "$v" ]] && out="Phalcon (extension) $v${out:+ · $out}"
  fi
  echo "${out:-$st (versions inconnues : pas de composer.lock)}"
}
