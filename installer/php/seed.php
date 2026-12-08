<?php
/**
 * seed.php - Rellena la base de datos recien creada con los datos minimos para
 * que el panel arranque: usuario admin, grupo de administradores, servidor
 * principal, ajustes (settings) y tareas programadas.
 *
 * Se ejecuta desde install.sh con el PHP del sistema y las variables de entorno:
 *   XUI_HOME, XUI_DB_HOST, XUI_DB_PORT, XUI_DB_NAME, XUI_DB_USER, XUI_DB_PASS,
 *   XUI_ADMIN_USER, XUI_ADMIN_PASS, XUI_BRAND, XUI_TIMEZONE, XUI_SERVER_IP,
 *   XUI_HTTP_PORT, XUI_HTTPS_PORT, XUI_TYPE (main|lb)
 *
 * Uso: php seed.php
 */

declare(strict_types=1);

$home = rtrim((string)getenv('XUI_HOME'), '/') . '/';
$host = (string)(getenv('XUI_DB_HOST') ?: '127.0.0.1');
$port = (int)(getenv('XUI_DB_PORT') ?: 3306);
$name = (string)(getenv('XUI_DB_NAME') ?: 'xui');
$user = (string)(getenv('XUI_DB_USER') ?: 'xui');
$pass = (string)(getenv('XUI_DB_PASS') ?: '');
$adminUser = (string)(getenv('XUI_ADMIN_USER') ?: 'admin');
$adminPass = (string)(getenv('XUI_ADMIN_PASS') ?: 'admin');
$brand = (string)(getenv('XUI_BRAND') ?: 'XUI Panel');
$timezone = (string)(getenv('XUI_TIMEZONE') ?: 'UTC');
$serverIp = (string)(getenv('XUI_SERVER_IP') ?: '127.0.0.1');
$httpPort = (int)(getenv('XUI_HTTP_PORT') ?: 80);
$httpsPort = (int)(getenv('XUI_HTTPS_PORT') ?: 443);
$type = (string)(getenv('XUI_TYPE') ?: 'main');
$reset = (bool)getenv('XUI_SEED_RESET');

function out(string $msg): void
{
    fwrite(STDOUT, $msg . PHP_EOL);
}

try {
    $pdo = new PDO(
        sprintf('mysql:host=%s;port=%d;dbname=%s;charset=utf8mb4', $host, $port, $name),
        $user,
        $pass,
        [PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION, PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC]
    );
} catch (Throwable $e) {
    fwrite(STDERR, 'No se pudo conectar a MySQL: ' . $e->getMessage() . PHP_EOL);
    exit(2);
}

/** Columnas reales de una tabla */
function columns(PDO $pdo, string $table): array
{
    $stmt = $pdo->prepare(
        'SELECT `COLUMN_NAME` AS `name`, `DATA_TYPE` AS `type`, `IS_NULLABLE` AS `nullable`,
                `COLUMN_DEFAULT` AS `def`, `EXTRA` AS `extra`
           FROM `information_schema`.`COLUMNS`
          WHERE `TABLE_SCHEMA` = DATABASE() AND `TABLE_NAME` = ?'
    );
    $stmt->execute([$table]);
    return $stmt->fetchAll();
}

/** Valor por defecto segun el tipo declarado, para que el panel no reciba NULL */
function defaultValue(array $col): mixed
{
    $name = strtolower($col['name']);
    $type = strtolower($col['type']);

    // Ajustes con un valor por defecto util en XUI
    $known = [
        'server_name' => getenv('XUI_BRAND') ?: 'XUI Panel',
        'default_timezone' => getenv('XUI_TIMEZONE') ?: 'UTC',
        'language' => 'en',
        'date_format' => 'Y-m-d',
        'datetime_format' => 'Y-m-d H:i:s',
        'allowed_stb_types' => '[]',
        'allowed_stb_types_for_local_recording' => '[]',
        'mag_container' => 'ts',
        'api_container' => 'ts',
        'split_clients' => 'equal',
        'split_by' => 'conn',
        'allowed_ips_admin' => '',
        'api_ips' => '',
        'message_of_day' => '',
        'test_download_url' => 'https://speed.hetzner.de/100MB.bin',
        'flood_ips_exclude' => '127.0.0.1,::1',
        'seg_time' => 10,
        'seg_list_size' => 6,
        'seg_delete_threshold' => 10,
        'client_prebuffer' => 10,
        'stream_max_analyze' => 5000000,
        'probesize' => 5000000,
        'read_buffer_size' => 8192,
        'thread_count' => 2,
        'login_flood' => 3,
        'ffmpeg_cpu' => '4.3',
        'ffmpeg_gpu' => '4.0',
        'update_version' => '1.5.13',
        'recaptcha_enable' => 0,
        'enable_cache' => 0,
        'total_users' => 0,
        'keep_activity' => 30,
        'keep_client' => 30,
        'keep_login' => 30,
        'keep_errors' => 30,
        'keep_restarts' => 30,
        'dashboard_stats' => 1,
        'show_tickets' => 1,
        'default_entries' => 20,
        'search_items' => 20,
        'cache_thread_count' => 4,
        'redis_handler' => 0,
        'playback_limit' => 0,
        'verify_host' => 1,
        'disallow_empty_user_agents' => 0,
        'allow_countries' => '["ALL"]',
        'save_login_logs' => 1,
        'stream_logs_save' => 1,
        'client_logs_save' => 1,
        'encrypt_hls' => 0,
    ];
    if (array_key_exists($name, $known)) {
        return $known[$name];
    }
    if (str_contains($name, 'pass') || str_contains($name, 'uuid') || str_contains($name, 'token')) {
        return bin2hex(random_bytes(16));
    }
    if (str_contains($name, 'license')) {
        return '';
    }
    if (in_array($type, ['int', 'bigint', 'smallint', 'mediumint', 'tinyint', 'decimal', 'float', 'double'], true)) {
        return 0;
    }
    if (in_array($type, ['json', 'text', 'mediumtext', 'longtext', 'blob'], true)) {
        return '';
    }
    return '';
}

function upsertRow(PDO $pdo, string $table, array $where, array $values): void
{
    $cols = columns($pdo, $table);
    if (!$cols) {
        return;
    }
    $available = array_column($cols, 'name');
    $values = array_intersect_key($values, array_flip($available));
    $where = array_intersect_key($where, array_flip($available));
    if (!$where) {
        return;
    }

    $cond = implode(' AND ', array_map(fn($c) => sprintf('`%s` = ?', $c), array_keys($where)));
    $stmt = $pdo->prepare(sprintf('SELECT COUNT(*) FROM `%s` WHERE %s', $table, $cond));
    $stmt->execute(array_values($where));
    $exists = (int)$stmt->fetchColumn() > 0;

    if ($exists) {
        $sets = implode(', ', array_map(fn($c) => sprintf('`%s` = ?', $c), array_keys($values)));
        $stmt = $pdo->prepare(sprintf('UPDATE `%s` SET %s WHERE %s', $table, $sets, $cond));
        $stmt->execute(array_merge(array_values($values), array_values($where)));
        return;
    }

    $colsSql = implode(', ', array_map(fn($c) => sprintf('`%s`', $c), array_keys($values)));
    $ph = implode(', ', array_fill(0, count($values), '?'));
    $stmt = $pdo->prepare(sprintf('INSERT INTO `%s` (%s) VALUES (%s)', $table, $colsSql, $ph));
    $stmt->execute(array_values($values));
}

// ---------------------------------------------------------------------------
// 1. Ajustes del panel (settings, fila unica)
// ---------------------------------------------------------------------------
$settings = [];
foreach (columns($pdo, 'settings') as $col) {
    if ($col['name'] === 'id') {
        continue;
    }
    $settings[$col['name']] = defaultValue($col);
}
$settings['id'] = 1;
$settings['server_name'] = $brand;
$settings['default_timezone'] = $timezone;
$settings['live_streaming_pass'] = $settings['live_streaming_pass'] ?? bin2hex(random_bytes(16));
$settings['status_uuid'] = $settings['status_uuid'] ?? bin2hex(random_bytes(16));
$settings['license'] = '';
$settings['update_version'] = '1.5.13';
foreach (['backups_pid', 'stats_pid', 'tmdb_pid', 'watch_pid', 'monitor_pid'] as $pid) {
    if (array_key_exists($pid, $settings)) {
        $settings[$pid] = 0;
    }
}
if ($reset) {
    $pdo->exec('DELETE FROM `settings`');
}
upsertRow($pdo, 'settings', ['id' => 1], $settings);
out('  settings: fila 1 creada/actualizada');

// ---------------------------------------------------------------------------
// 2. Grupos de usuarios
// ---------------------------------------------------------------------------
$groupCols = array_column(columns($pdo, 'users_groups'), 'name');
$groupValues = [];
foreach ($groupCols as $c) {
    $groupValues[$c] = in_array($c, ['group_id', 'id'], true) ? 1 : defaultValue(['name' => $c, 'type' => 'int']);
}
$groupValues = array_merge($groupValues, [
    'group_id' => 1,
    'group_name' => 'Administrators',
    'is_admin' => 1,
    'is_reseller' => 0,
    'allowed_pages' => '["adv","bouquets","created_channels","enigma2","epg","groups","hmac","ips","isps","lines","live_connections","mag","movies","packages","providers","radio","recordings","resellers","series","servers","settings","streams","tickets","users","vod"]',
    'can_delete' => 1,
    'can_view_vod' => 1,
    'allow_download' => 1,
    'allow_change_password' => 1,
    'allow_change_bouquets' => 1,
    'delete_users' => 1,
    'reseller_client_connection_logs' => 1,
    'minimum_username_length' => 4,
    'minimum_password_length' => 4,
]);
upsertRow($pdo, 'users_groups', ['group_id' => 1], $groupValues);

$reseller = $groupValues;
$reseller = array_merge($reseller, [
    'group_id' => 2,
    'group_name' => 'Resellers',
    'is_admin' => 0,
    'is_reseller' => 1,
    'credits' => 0,
    'allowed_pages' => '["lines","mag","users","tickets"]',
    'can_delete' => 0,
    'can_view_vod' => 1,
    'delete_users' => 0,
    'total_allowed_gen_trials' => 1000,
    'total_allowed_gen_in' => 'day',
]);
if (in_array('subresellers', $groupCols, true)) {
    $reseller['subresellers'] = 0;
}
upsertRow($pdo, 'users_groups', ['group_id' => 2], $reseller);
out('  users_groups: Administrators + Resellers');

// ---------------------------------------------------------------------------
// 3. Usuario administrador
// ---------------------------------------------------------------------------
// El panel valida con crypt() SHA-512 de 20000 rondas: guardamos el hash final.
$hash = crypt($adminPass, sprintf('$6$rounds=%d$%s$', 20000, bin2hex(random_bytes(8))));
$userValues = [];
foreach (columns($pdo, 'users') as $col) {
    $userValues[$col['name']] = defaultValue($col);
}
$userValues = array_merge($userValues, [
    'username' => $adminUser,
    'password' => $hash,
    'email' => '',
    'member_group_id' => 1,
    'credits' => 0,
    'status' => 1,
    'owner_id' => 0,
    'date_registered' => time(),
    'last_login' => null,
    'theme' => 0,
]);
upsertRow($pdo, 'users', ['username' => $adminUser], $userValues);
out(sprintf('  users: %s creado', $adminUser));

// ---------------------------------------------------------------------------
// 4. Servidor principal
// ---------------------------------------------------------------------------
$serverValues = [];
foreach (columns($pdo, 'servers') as $col) {
    $serverValues[$col['name']] = defaultValue($col);
}
$serverValues = array_merge($serverValues, [
    'id' => 1,
    'server_type' => $type === 'lb' ? 'lb' : 'main',
    'server_name' => $brand,
    'server_ip' => $serverIp,
    'private_ip' => $serverIp,
    'domain_name' => '',
    'is_main' => 1,
    'enabled' => 1,
    'status' => 1,
    'http_broadcast_port' => $httpPort,
    'https_broadcast_port' => $httpsPort,
    'total_clients' => 0,
    'network_interface' => 'eth0',
    'enable_https' => 0,
    'enable_geoip' => 0,
    'enable_isp' => 0,
    'enable_proxy' => 0,
    'enable_gzip' => 0,
    'connections' => 0,
    'cpu' => 0,
    'cpu_load' => 0,
    'mem_total' => 0,
    'mem_free' => 0,
    'mem_used' => 0,
    'network_in' => 0,
    'network_out' => 0,
    'uptime' => 0,
    'last_check_ago' => time(),
]);
if (in_array('xui_version', array_column(columns($pdo, 'servers'), 'name'), true)) {
    $serverValues['xui_version'] = '1.5.13';
}
if (in_array('xc_vm_version', array_column(columns($pdo, 'servers'), 'name'), true)) {
    $serverValues['xc_vm_version'] = '1.5.13';
}
if ($reset) {
    $pdo->exec('DELETE FROM `servers`');
}
upsertRow($pdo, 'servers', ['id' => 1], $serverValues);
out('  servers: servidor principal creado');

// ---------------------------------------------------------------------------
// 5. Acceso de rescate y tareas programadas
// ---------------------------------------------------------------------------
upsertRow($pdo, 'access_codes', ['code' => 'rescue'], [
    'code' => 'rescue',
    'type' => 0,
    'enabled' => 1,
    'groups' => '[1]',
    'whitelist' => '',
]);
out('  access_codes: codigo "rescue" activo');

$crons = [
    ['activity.php', '* * * * *'],
    ['cache.php', '* * * * *'],
    ['cache_engine.php', '*/5 * * * *'],
    ['cleanup.php', '0 0 * * *'],
    ['epg.php', '0 0 * * *'],
    ['errors.php', '*/5 * * * *'],
    ['lines_logs.php', '*/5 * * * *'],
    ['servers.php', '* * * * *'],
    ['stats.php', '* * * * *'],
    ['streams.php', '* * * * *'],
    ['streams_logs.php', '*/5 * * * *'],
    ['users.php', '*/5 * * * *'],
    ['watchdog.php', '* * * * *'],
    ['license.php', '0 0 * * *'],
];
$cronCols = array_column(columns($pdo, 'crontab'), 'name');
foreach ($crons as [$file, $time]) {
    $row = ['filename' => $file, 'time' => $time, 'enabled' => 1];
    if (in_array('role', $cronCols, true)) {
        $row['role'] = 0;
    }
    upsertRow($pdo, 'crontab', ['filename' => $file], $row);
}
out('  crontab: ' . count($crons) . ' tareas registradas');

// ---------------------------------------------------------------------------
// 6. Credenciales para el instalador (se leen y se borra el fichero)
// ---------------------------------------------------------------------------
$creds = [
    'username' => $adminUser,
    'password' => $adminPass,
    'brand' => $brand,
    'time' => date('c'),
];
@file_put_contents($home . 'config/.seed.json', json_encode($creds, JSON_PRETTY_PRINT));
@chmod($home . 'config/.seed.json', 0640);
out('  config/.seed.json escrito');

out('Semilla completada.');
