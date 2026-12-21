#!/usr/bin/env bash
# Détection de la stack d'un projet PHP, sans dépendre de php (source uniquement).
# detect_stack <projet>  → affiche "nextcloud", "laravel", "symfony", "phalcon" ou rien.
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

# Paquet installé : déclaré dans composer.json ou présent dans composer.lock.
has_pkg() {
  json_has "$1" "$2" || [[ -n "$(lock_version "$1" "$2")" ]]
}

# appinfo/info.xml d'une app Nextcloud.
# nc_tag <projet> <balise>              → contenu de <balise>…</balise> (id, namespace)
# nc_attr <projet> <balise> <attribut>  → attribut d'une balise de <dependencies> (nextcloud, php)
nc_tag() {
  [[ -f "$1/appinfo/info.xml" ]] || return 0
  sed -n "s:.*<$2>\([^<]*\)</$2>.*:\1:p" "$1/appinfo/info.xml" | head -n 1
}

nc_attr() {
  [[ -f "$1/appinfo/info.xml" ]] || return 0
  grep -o "<$2 [^>]*>" "$1/appinfo/info.xml" | head -n 1 | sed -n "s/.*$3=\"\([^\"]*\)\".*/\1/p"
}

is_nextcloud_app() {
  [[ -f "$1/appinfo/info.xml" ]] && grep -q '<nextcloud ' "$1/appinfo/info.xml"
}

# detect_ui <projet> <stack> → web | nativephp | nativephp-hybrid | nativephp-webview
#   nativephp         v4 avec écrans natifs (NativeComponent, EDGE), sans web
#   nativephp-hybrid  écrans natifs + écrans web (Livewire, Inertia, élément native:web-view)
#   nativephp-webview v3, ou v4 sans écran natif mais avec une interface web : appli web dans une WebView
# NativePHP Desktop reste "web" : son interface est du Blade/Livewire.
detect_ui() {
  local d="$1" v native=0 web=0
  if [[ "$2" != laravel ]] || ! has_pkg "$d" nativephp/mobile; then echo web; return; fi
  v="$(lock_version "$d" nativephp/mobile)"; v="${v%%.*}"
  if [[ -z "$v" && -f "$d/composer.json" ]]; then
    v="$(grep -o '"nativephp/mobile"[^,}]*' "$d/composer.json" | grep -o '[0-9]\+' | head -1)"
  fi
  if has_pkg "$d" nativephp/mobile-ui || [[ -d "$d/app/NativeComponents" || -f "$d/routes/mobile.php" ]]; then native=1; fi
  if has_pkg "$d" livewire/livewire || has_pkg "$d" inertiajs/inertia-laravel \
     || grep -rqs "native:web-view" "$d/resources/views" 2>/dev/null; then web=1; fi
  if (( ${v:-4} < 4 )); then echo nativephp-webview
  elif (( native && web )); then echo nativephp-hybrid
  elif (( web )); then echo nativephp-webview
  else echo nativephp
  fi
}

detect_stack() {
  local d="$1"
  if is_nextcloud_app "$d"; then
    echo nextcloud
  elif [[ -f "$d/artisan" ]] || json_has "$d" laravel/framework; then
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
  if [[ "$st" == nextcloud ]]; then
    v="$(nc_attr "$d" nextcloud min-version)"; p="$(nc_attr "$d" nextcloud max-version)"
    out="Nextcloud ${v:-?} → ${p:-?} · app $(nc_tag "$d" id)"
    v="$([[ -f "$d/composer.json" ]] && grep -o '"nextcloud/ocp"[^,}]*' "$d/composer.json" | sed 's/.*: *"\(.*\)"/\1/' || true)"
    echo "$out${v:+ · OCP $v}"
    return 0
  fi
  case "$st" in
    laravel) set -- "laravel/framework:Laravel" "filament/filament:Filament" "livewire/livewire:Livewire" "inertiajs/inertia-laravel:Inertia" "nativephp/mobile:NativePHP Mobile" "nativephp/desktop:NativePHP Desktop" "pestphp/pest:Pest" "phpunit/phpunit:PHPUnit" "laravel/boost:Boost" ;;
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
