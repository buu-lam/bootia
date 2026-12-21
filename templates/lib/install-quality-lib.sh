#!/usr/bin/env bash
# Helpers pour templates/*/install-quality.sh (source uniquement).
#
# Sommaire :
#   - helpers génériques : log, die, quality_enter, composer_json_has, require_dev, try_require_dev, installed_major
#   - PHPStan : phpstan_config, write_phpstan_if_missing
#   - runner de tests unitaires : ensure_unit_runner (PHPUnit par défaut)
#   - Psalm (analyse taint) : psalm_* et install_psalm_taint, détaillés ci-dessous
#
# Psalm (analyse taint) :
#
# Analyse taint : Psalm suit une donnée non fiable depuis une source (saisie utilisateur : $_GET,
# Request…) jusqu'à un puits (sink) : requête SQL, sortie HTML, shell, fichier, en-tête HTTP.
# Il signale alors TaintedSql, TaintedHtml, TaintedShell, etc., sauf si la donnée est passée par
# une fonction d'échappement reconnue.
#
# Rôle : PHPStan reste l'outil de typage, Psalm ne sert qu'à la sécurité. psalm.xml est généré à
# errorLevel 8 (le moins strict) avec findUnusedCode désactivé.
#
# Plugins framework : Psalm n'analyse pas le corps du code de vendor/. Sans plugin, $request->get()
# n'est pas reconnu comme source et l'analyse ne trouve presque rien.
#   - Symfony : psalm/plugin-symfony (+ weirdan/doctrine-psalm-plugin avec Doctrine).
#   - Laravel : psalm/plugin-laravel (démarre l'application).
#   - Psalm 7 et plus : plugins embarqués, activés d'après composer.json, rien à installer.
#   - Psalm avant 7 : plugin installé (require) puis activé (psalm-plugin enable).
#   - Phalcon : pas de plugin ; stubs écrits à la main dans templates/phalcon/psalm/ (voir son README).
#
# install_psalm_taint, étapes :
#   1. vimeo/psalm en require-dev.
#   2. Si Composer retient une Psalm < 4 (dépendances en conflit) ou si le require échoue (souvent
#      nikic/php-parser), repli sur psalm/phar (vendor/bin/psalm.phar). Sans plugins avant la 7,
#      les sources du framework ne sont pas vues.
#   3. Plugins du framework, comme ci-dessus.
#   4. psalm.xml jamais écrasé. Sinon généré par `psalm --init <dossier> 8` (attributs conformes à
#      la version installée), puis ajusté par psalm_tune_config : findUnusedCode=false,
#      findUnusedBaselineEntry=false (le dev ne peut pas modifier la baseline), autres dossiers de
#      code ajoutés, MissingOverrideAttribute désactivé avec Psalm 7.
#
# Comportement : avec Psalm <= 6, --taint-analysis remplace l'analyse de types. Avec Psalm 7, il s'y
# ajoute : SECURITY_CMD peut donc aussi échouer sur des erreurs de types.
#
# Hors GrumPHP : trop lent pour un pre-commit. Utilisé par le pipeline via SECURITY_CMD dans
# .claude/stack.md.
#
# Code existant : --set-baseline=psalm-baseline.xml fige les trouvailles actuelles. Les entrées
# Tainted* de cette baseline sont des failles connues masquées : à relire. --report=psalm.sarif
# produit un rapport pour GitHub code scanning.
#
# Helpers :
#   psalm_package         paquet Psalm installé (vimeo/psalm ou psalm/phar)
#   psalm_bin             binaire dans vendor/bin
#   psalm_config          psalm.xml ou psalm.xml.dist
#   psalm_plugin_class    classe de plugin d'un paquet
#   psalm_plugin_enabled  plugin déjà déclaré dans psalm.xml
#   psalm_plugins         plugins du projet (ou « inclus » avec Psalm 7+)
#   psalm_plugin_missing  plugin framework à ajouter (Psalm < 7 seulement)
#   psalm_tune_config     ajuste le psalm.xml généré
#   install_psalm_taint   installation et configuration complètes

log() { printf '%s\n' "$*"; }
die() { printf '%s\n' "$*" >&2; exit 1; }

quality_enter() {
  local dest="${1:-.}"
  [[ -d "$dest" ]] || die "Répertoire introuvable: $dest"
  cd "$dest"
  DEST="$(pwd)"
  # QUALITY_NO_COMPOSER_OK=1 : l'appelant sait créer composer.json (app Nextcloud).
  [[ -f composer.json || "${QUALITY_NO_COMPOSER_OK:-}" == 1 ]] || die "composer.json introuvable dans $DEST"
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

# --- Deptrac (dépendances entre couches) --------------------------------------
# deptrac_write_config <dossier de code>... : deptrac.yaml de base, couches hexagonales
# (Domain, Application, Infrastructure). Jamais écrasé. Les couches visent tout dossier nommé
# Domain/Application/Infrastructure : à régler selon la structure du projet.
deptrac_write_config() {
  local d paths=""
  if [[ -n "$(first_file deptrac.yaml deptrac.yml deptrac.yaml.dist)" ]]; then
    log "skip  deptrac.yaml (déjà présent)"; return 0
  fi
  for d in "$@"; do paths+="
        - ./$d"; done
  cat > deptrac.yaml <<EOF
# Règles de dépendances entre couches (architecture hexagonale). À ajuster selon le projet.
deptrac:
    paths:${paths}
    layers:
        - name: Domain
          collectors:
              - type: directory
                value: '.*/Domain/.*'
        - name: Application
          collectors:
              - type: directory
                value: '.*/Application/.*'
        - name: Infrastructure
          collectors:
              - type: directory
                value: '.*/Infrastructure/.*'
    ruleset:
        Domain: []
        Application: [Domain]
        Infrastructure: [Domain, Application]
EOF
  log "write deptrac.yaml"
}

# grumphp_add_deptrac [grumphp.yml] : ajoute la tâche deptrac (shell, comme Pint) dans la section tasks.
# Fichier déjà éditable ; si la structure n'est pas reconnue, affiche le bloc à coller à la main.
grumphp_add_deptrac() {
  local f="${1:-$(first_file grumphp.yml grumphp.yaml grumphp.yml.dist grumphp.yaml.dist grumphp.dist.yml)}"
  local cmd="['-c', 'vendor/bin/deptrac analyse --no-progress']" mode tmp
  [[ -n "$f" ]] || { log "todo  grumphp.yml absent : ajouter la tâche deptrac à la main"; return 1; }
  if grep -q 'deptrac analyse' "$f"; then log "skip  deptrac dans $f (déjà présent)"; return 0; fi
  if ! grep -Eq '^[[:space:]]*tasks:[[:space:]]*$' "$f"; then
    log "warn  $f : pas de section « tasks: » en bloc. Ajouter à la main sous tasks: :"
    log "        shell:"; log "            scripts:"; log "                - $cmd"
    return 1
  fi
  if grep -Eq '^[[:space:]]*shell:' "$f"; then mode=scripts; else mode=tasks; fi
  tmp="$f.tmp.$$"
  # Insère dans la liste scripts du bloc shell existant, ou crée le bloc shell juste sous tasks:.
  awk -v cmd="$cmd" -v mode="$mode" '
    function ind(s) { match(s, /^ */); return RLENGTH }
    function sp(n,  s) { s = ""; while (n-- > 0) s = s " "; return s }
    /^[ ]*tasks:[ ]*$/ && !t {
      t = 1; tind = ind($0); print
      if (mode == "tasks") {
        print sp(tind + 4) "shell:"; print sp(tind + 8) "scripts:"
        print sp(tind + 12) "- " cmd; done = 1
      }
      next
    }
    t && !sh && /^[ ]*shell:[ ]*$/ && ind($0) > tind { sh = 1; sind = ind($0); inshell = 1; print; next }
    inshell && /^[ ]*scripts:[ ]*$/ && ind($0) > sind {
      print; print sp(ind($0) + 4) "- " cmd; done = 1; inshell = 0; next
    }
    inshell && /[^ ]/ && ind($0) <= sind { inshell = 0 }
    { print }
    END { if (!done) exit 3 }
  ' "$f" > "$tmp" || { rm -f "$tmp"; log "warn  $f : structure non reconnue. Ajouter à la main sous tasks: shell → scripts → - $cmd"; return 1; }
  mv "$tmp" "$f"
  log "ok    tâche deptrac ajoutée à $f"
}

# Version majeure installée d'un paquet (composer.lock), vide si absent.
installed_major() {
  [[ -f composer.lock ]] || return 0
  php -r '$l = json_decode(file_get_contents("composer.lock"), true); foreach (array_merge($l["packages"] ?? [], $l["packages-dev"] ?? []) as $p) { if ($p["name"] === $argv[1]) { echo (int) ltrim($p["version"], "v"); exit; } }' "$1"
}

# --- Psalm (analyse taint) -----------------------------------------------------
# Voir l'explication en tête de fichier.

# Paquet Psalm du projet : vimeo/psalm ou psalm/phar, vide si aucun.
psalm_package() {
  local p
  for p in vimeo/psalm psalm/phar; do
    composer_json_has "$p" && { printf '%s\n' "$p"; return 0; }
  done
  return 0
}

# Binaire dans vendor/bin : psalm (vimeo/psalm) ou psalm.phar (psalm/phar), vide si absent.
psalm_bin() {
  local f
  for f in vendor/bin/psalm vendor/bin/psalm.phar; do
    [[ -f "$f" ]] && { printf '%s\n' "$f"; return 0; }
  done
  return 0
}

psalm_config() {
  local f
  for f in psalm.xml psalm.xml.dist; do
    [[ -f "$f" ]] && { printf '%s\n' "$f"; return 0; }
  done
  return 0
}

psalm_plugin_class() {
  case "$1" in
    psalm/plugin-symfony) echo 'Psalm\SymfonyPsalmPlugin\Plugin' ;;
    psalm/plugin-laravel) echo 'Psalm\LaravelPlugin\Plugin' ;;
    weirdan/doctrine-psalm-plugin) echo 'Weirdan\DoctrinePsalmPlugin\Plugin' ;;
  esac
}

psalm_plugin_enabled() {
  local cfg; cfg="$(psalm_config)"
  [[ -n "$cfg" ]] && grep -qF "$(psalm_plugin_class "$1")" "$cfg"
}

# Plugins Psalm du projet (noms courts) d'après composer.json, ou « inclus » avec Psalm 7+
# (les plugins Symfony, Laravel et Doctrine y sont embarqués et activés selon les dépendances du projet).
psalm_plugins() {
  local pkg major out="" p
  pkg="$(psalm_package)"; [[ -n "$pkg" ]] || return 0
  major="$(installed_major "$pkg")"
  if [[ -n "$major" && "$major" -ge 7 ]]; then printf '%s\n' "inclus (Psalm $major)"; return 0; fi
  for p in psalm/plugin-symfony psalm/plugin-laravel weirdan/doctrine-psalm-plugin; do
    composer_json_has "$p" && out+="${out:+, }${p#*/}"
  done
  printf '%s\n' "$out"
}

# 0 si le plugin du framework manque et peut être ajouté (vimeo/psalm avant la 7, jamais le phar).
psalm_plugin_missing() {
  local plugin major
  case "$1" in symfony) plugin=psalm/plugin-symfony ;; laravel) plugin=psalm/plugin-laravel ;; *) return 1 ;; esac
  [[ "$(psalm_package)" == vimeo/psalm ]] || return 1
  major="$(installed_major vimeo/psalm)"
  [[ -z "$major" || "$major" -lt 7 ]] || return 1
  ! composer_json_has "$plugin"
}

# Ajuste le psalm.xml généré par --init : findUnusedCode coupé (bruit pour de la sécurité, actif par défaut
# depuis Psalm 6), entrée de baseline inutilisée tolérée (le dev ne peut pas toucher à la baseline), autres
# dossiers de code ajoutés à <projectFiles>. Avec Psalm 7, --taint-analysis lance aussi l'analyse de types (avant,
# il la remplace) : MissingOverrideAttribute, purement stylistique, est coupé pour ne pas faire échouer SECURITY_CMD
# sur un projet neuf. Le code de php -r tient sur une ligne (un .bat coupe au saut de ligne).
# psalm_tune_config <version majeure de Psalm, vide si inconnue> <dossier>...
psalm_tune_config() {
  local cfg major="$1"; cfg="$(psalm_config)"
  if [[ -n "$major" && "$major" -ge 7 ]]; then
    php -r '$f = $argv[1]; $x = file_get_contents($f); $x = preg_replace("#</psalm>#", "    <issueHandlers>\n        <MissingOverrideAttribute errorLevel=\"suppress\" />\n    </issueHandlers>\n</psalm>", $x, 1); file_put_contents($f, $x);' "$cfg"
  fi
  php -r '$f = $argv[1]; $x = file_get_contents($f); $x = preg_replace("#findUnusedBaselineEntry=\"true\"#", "findUnusedBaselineEntry=\"false\"", $x); $x = preg_match("#findUnusedCode=#", $x) ? preg_replace("#findUnusedCode=\"[a-z]+\"#", "findUnusedCode=\"false\"", $x) : preg_replace("#(\n[ \t]*)(errorLevel=\"\d\")#", "$1$2$1findUnusedCode=\"false\"", $x, 1); foreach (array_slice($argv, 2) as $d) { $x = preg_replace("#^([ \t]*)<directory name=\"[^\"]+\"[ ]*/>#m", "$0\n$1<directory name=\"" . $d . "\" />", $x, 1); } file_put_contents($f, $x);' "$cfg" "${@:2}"
}

# install_psalm_taint <stack> : Psalm pour l'analyse taint (injections SQL, XSS, shell…). Pas dans GrumPHP :
# trop lent pour un pre-commit. Idempotent, ne réécrit jamais une config existante.
# Psalm 7 embarque et active seul les plugins Symfony, Laravel et Doctrine ; avant, ils sont installés puis activés ici.
# Repli si vimeo/psalm est en conflit (souvent nikic/php-parser) : psalm/phar, sans plugins avant la 7.
install_psalm_taint() {
  local stack="${1:-}" plugin="" pkg bin major d p dirs=()
  case "$stack" in symfony) plugin=psalm/plugin-symfony ;; laravel) plugin=psalm/plugin-laravel ;; esac
  for d in src app lib; do [[ -d "$d" ]] && dirs+=("$d"); done

  pkg="$(psalm_package)"
  if [[ -z "$pkg" ]]; then
    if try_require_dev vimeo/psalm; then
      pkg=vimeo/psalm
      # Sur des dépendances en conflit, Composer peut remonter jusqu'à une Psalm 0.x ou 3.x sans taint utilisable.
      major="$(installed_major vimeo/psalm)"
      if [[ -n "$major" && "$major" -lt 4 ]]; then
        log "warn  vimeo/psalm $major trop ancien (dépendances en conflit) : retiré, essai de psalm/phar"
        composer remove --dev --no-interaction vimeo/psalm >/dev/null 2>&1 || true
        pkg=""
        try_require_dev psalm/phar && pkg=psalm/phar
      fi
    else
      log "warn  vimeo/psalm en conflit de dépendances : essai de psalm/phar"
      if try_require_dev psalm/phar; then pkg=psalm/phar; fi
    fi
  fi
  bin="$(psalm_bin)"
  if [[ -z "$pkg" || -z "$bin" ]]; then
    log "warn  Psalm n'a pas pu être installé : analyse taint ignorée"
    return 1
  fi
  major="$(installed_major "$pkg")"

  if [[ -n "$major" && "$major" -ge 7 ]]; then
    log "ok    Psalm $major ($pkg) : plugins Symfony, Laravel et Doctrine inclus, activés d'après composer.json"
  elif [[ "$pkg" == psalm/phar ]]; then
    if [[ -n "$plugin" ]]; then
      log "warn  psalm/phar ${major:-?} : pas de plugin $stack, le taint ne verra pas les sources du framework (Request…)"
    fi
  else
    if [[ -n "$plugin" ]] && ! composer_json_has "$plugin"; then
      try_require_dev "$plugin" || log "warn  plugin $plugin incompatible : taint dégradé, les sources du framework (Request…) ne seront pas vues"
    fi
    if [[ "$stack" == symfony ]] && { composer_json_has doctrine/orm || composer_json_has doctrine/doctrine-bundle; }; then
      try_require_dev weirdan/doctrine-psalm-plugin || true
    fi
  fi

  if [[ -z "$(psalm_config)" ]]; then
    if [[ ${#dirs[@]} -eq 0 ]]; then
      log "warn  pas de dossier src/, app/ ou lib/ : psalm.xml non écrit"
    elif php "$bin" --init "${dirs[0]}" 8 >/dev/null; then
      psalm_tune_config "$major" "${dirs[@]}"
      log "write psalm.xml (errorLevel 8 : PHPStan garde le typage, Psalm sert à la sécurité)"
    else
      log "warn  psalm --init a échoué, lancer : php $bin --init src 8"
    fi
  else
    log "skip  $(psalm_config) (déjà présent)"
  fi

  # Avant Psalm 7 : activer les plugins installés (impossible avec le phar, qui n'a pas psalm-plugin).
  if [[ "$pkg" == vimeo/psalm && ( -z "$major" || "$major" -lt 7 ) && -n "$(psalm_config)" && -f vendor/bin/psalm-plugin ]]; then
    for p in "$plugin" weirdan/doctrine-psalm-plugin; do
      if [[ -z "$p" ]] || ! composer_json_has "$p"; then
        continue
      elif psalm_plugin_enabled "$p"; then
        log "skip  plugin $p (déjà activé)"
      elif php vendor/bin/psalm-plugin enable "$p" >/dev/null; then
        log "ok    plugin $p activé"
      else
        log "warn  psalm-plugin enable $p a échoué, lancer : php vendor/bin/psalm-plugin enable $p"
      fi
    done
  fi

  case "$stack" in
    symfony)
      log "todo  Symfony : le containerXml est facultatif pour le taint (il sert aux types des services). Pour l'ajouter : bin/console cache:warmup --env=dev,"
      log "      puis sous <plugins> de psalm.xml : <pluginClass class=\"Psalm\\SymfonyPsalmPlugin\\Plugin\"><containerXml>var/cache/dev/App_KernelDevDebugContainer.xml</containerXml></pluginClass> (chemin selon la version)"
      log "todo  Symfony : le taint des templates Twig est expérimental dans le plugin (chemins simples seulement), non activé : dans psalm.xml,"
      log "      <fileExtensions><extension name=\".php\" /><extension name=\".twig\" checker=\"./vendor/psalm/plugin-symfony/src/Twig/TemplateFileAnalyzer.php\"/></fileExtensions>"
      ;;
    laravel)
      log "todo  Laravel : le plugin démarre l'application (providers exécutés, comme artisan) : elle doit pouvoir démarrer (.env). Avant Psalm 7, ne pas mettre runTaintAnalysis dans psalm.xml"
      ;;
    phalcon)
      log "todo  Phalcon : pas de plugin, les sources taint de Phalcon sont dans les stubs de templates/phalcon/psalm/README.md (bootia)"
      ;;
  esac
  log "todo  lancer une fois : php $bin --taint-analysis --no-progress (Psalm 7 y ajoute l'analyse de types ; GitHub code scanning : --report=psalm.sarif)"
  log "      code existant : php $bin --taint-analysis --set-baseline=psalm-baseline.xml (déclaré ensuite dans psalm.xml) fige les trouvailles ; relire le fichier, les <Tainted…> sont des failles connues masquées"
}
