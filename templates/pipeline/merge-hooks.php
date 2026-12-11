<?php
// Fusionne un fragment .cursor/hooks.json, sans doublon de commande.
// Usage : php merge-hooks.php <hooks.json du projet> <fragment> [--remove]

declare(strict_types=1);

[$target, $fragment] = [$argv[1] ?? '', $argv[2] ?? ''];
$remove = ($argv[3] ?? '') === '--remove';

$read = static function (string $path): array {
    if (!is_file($path)) {
        return ['version' => 1, 'hooks' => []];
    }
    $data = json_decode((string) file_get_contents($path), true);
    if (!is_array($data)) {
        fwrite(STDERR, "JSON invalide : $path\n");
        exit(1);
    }
    $data['version'] = $data['version'] ?? 1;
    $data['hooks'] = is_array($data['hooks'] ?? null) ? $data['hooks'] : [];
    return $data;
};

$settings = $read($target);
$add = $read($fragment);

foreach ($add['hooks'] as $event => $entries) {
    if (!is_array($entries)) {
        continue;
    }
    $current = is_array($settings['hooks'][$event] ?? null) ? $settings['hooks'][$event] : [];
    if ($remove) {
        $drop = array_column($entries, 'command');
        $current = array_values(array_filter(
            $current,
            static fn ($hook): bool => !in_array(is_array($hook) ? ($hook['command'] ?? '') : '', $drop, true)
        ));
        if ($current === []) {
            unset($settings['hooks'][$event]);
        } else {
            $settings['hooks'][$event] = $current;
        }
        continue;
    }
    $known = [];
    foreach ($current as $hook) {
        if (is_array($hook)) {
            $known[] = $hook['command'] ?? '';
        }
    }
    foreach ($entries as $entry) {
        if (!is_array($entry)) {
            continue;
        }
        $command = $entry['command'] ?? '';
        if (!in_array($command, $known, true)) {
            $current[] = $entry;
            $known[] = $command;
        }
    }
    $settings['hooks'][$event] = $current;
}

file_put_contents(
    $target,
    json_encode($settings, JSON_PRETTY_PRINT | JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_UNICODE) . "\n"
);
