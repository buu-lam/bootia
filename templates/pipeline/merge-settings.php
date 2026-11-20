<?php
// Fusionne le fragment bootia dans le .claude/settings.json d'un projet, sans rien écraser.
// Usage : php merge-settings.php <settings.json du projet> <fragment> [--remove]
// Relançable : une règle deny ou un hook déjà présent n'est pas ajouté deux fois.

declare(strict_types=1);

[$target, $fragment] = [$argv[1] ?? '', $argv[2] ?? ''];

$read = static function (string $path): array {
    $data = json_decode((string) file_get_contents($path), true);
    if (!is_array($data)) {
        fwrite(STDERR, "JSON invalide : $path\n");
        exit(1);
    }
    return $data;
};

$settings = $read($target);
$add = $read($fragment);

// --remove : retire les hooks du fragment (même commande) ; les entrées et événements vidés disparaissent.
if (($argv[3] ?? '') === '--remove') {
    foreach ($add['hooks'] ?? [] as $event => $entries) {
        $drop = [];
        foreach ($entries as $entry) {
            $drop = array_merge($drop, array_column($entry['hooks'] ?? [], 'command'));
        }
        $kept = [];
        foreach ($settings['hooks'][$event] ?? [] as $entry) {
            $entry['hooks'] = array_values(array_filter(
                $entry['hooks'] ?? [],
                static fn (array $hook): bool => !in_array($hook['command'] ?? '', $drop, true)
            ));
            if ($entry['hooks'] !== []) {
                $kept[] = $entry;
            }
        }
        if ($kept === []) {
            unset($settings['hooks'][$event]);
        } else {
            $settings['hooks'][$event] = $kept;
        }
    }
    file_put_contents(
        $target,
        json_encode($settings, JSON_PRETTY_PRINT | JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_UNICODE) . "\n"
    );
    exit(0);
}

$deny = $settings['permissions']['deny'] ?? [];
foreach ($add['permissions']['deny'] ?? [] as $rule) {
    if (!in_array($rule, $deny, true)) {
        $deny[] = $rule;
    }
}
$settings['permissions']['deny'] = $deny;

foreach ($add['hooks'] ?? [] as $event => $entries) {
    $known = [];
    foreach ($settings['hooks'][$event] ?? [] as $entry) {
        foreach ($entry['hooks'] ?? [] as $hook) {
            $known[] = $hook['command'] ?? '';
        }
    }
    foreach ($entries as $entry) {
        $commands = array_column($entry['hooks'] ?? [], 'command');
        if (array_diff($commands, $known) !== []) {
            $settings['hooks'][$event][] = $entry;
        }
    }
}

file_put_contents(
    $target,
    json_encode($settings, JSON_PRETTY_PRINT | JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_UNICODE) . "\n"
);
