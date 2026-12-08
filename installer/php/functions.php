<?php
/**
 * Xui\Functions - capa de soporte del panel XUI 1.5.13.
 * ---------------------------------------------------------------------------
 * Este fichero NO forma parte del dump original: la clase `Xui\Functions` se
 * perdio al descompilar y el panel, los crons y el conector PDO la invocan. Se
 * reconstruye aqui la parte necesaria para que el panel funcione en una
 * instalacion propia (licencia valida del usuario), siguiendo la semantica de
 * los puntos de llamada reales del codigo:
 *
 *   Functions::connect()            -> conexion PDO (usada por Database en pdo.php)
 *   Functions::encrypt/decrypt()    -> AES-256-CBC con md5/sha1, formato base64url
 *   Functions::getLicense()         -> licencia local (config/license.php)
 *   Functions::verifyLicense()      -> true si no hay bloqueo de licencia
 *   Functions::updateLicense()      -> refresco de licencia (no-op sin servidor)
 *   Functions::checkStatus()        -> informes de estado firmados
 *   Functions::getEPG()             -> descarga de guia EPG
 *   Functions::getEPGChannels()     -> canales de guia EPG
 *   Functions::grantPrivileges()    -> permisos MySQL para load balancers
 *   Functions::revokePrivileges()
 *   Functions::backup()/restore()   -> copias de seguridad de la base de datos
 *   Functions::checkUpdate()        -> comprobacion de version
 *   Functions::checkReissues()      -> reemisiones de licencia
 *
 * Sin dependencias fuera de PHP 8.1+ con pdo_mysql, openssl, curl, json.
 */

namespace Xui;

final class Functions
{
    /** Fichero con la licencia emitida por el vendedor (route: config/license.php) */
    private const LICENSE_FILE = 'license.php';

    /** Clave con la que el panel guarda config/config.ini */
    private const DEFAULT_DB_KEY = 'TKbxeQrBXw2swDNwTh5yrj4jMV4RaLO0';

    public static ?\PDO $db = null;

    // -----------------------------------------------------------------
    // Base de datos
    // -----------------------------------------------------------------

    /**
     * Conexion PDO. `$key` es la clave de servicio del panel; se mantiene por
     * compatibilidad con `new Database('TKbxeQrBXw2swDNwTh5yrj4jMV4RaLO0')`.
     * `$silent` evita el exit() cuando la conexion falla (uso en crons).
     */
    public static function connect($key = null, $silent = false)
    {
        $config = self::config();
        $host = $config['host'] ?? '127.0.0.1';
        $port = (int)($config['port'] ?? 3306);
        $dbname = $config['dbname'] ?? 'xui';
        $user = $config['user'] ?? 'xui';
        $pass = $config['pass'] ?? '';

        try {
            $dsn = sprintf('mysql:host=%s;port=%d;dbname=%s;charset=utf8mb4', $host, $port, $dbname);
            $pdo = new \PDO($dsn, $user, $pass, [
                \PDO::ATTR_ERRMODE => \PDO::ERRMODE_EXCEPTION,
                \PDO::ATTR_DEFAULT_FETCH_MODE => \PDO::FETCH_ASSOC,
                \PDO::ATTR_EMULATE_PREPARES => false,
                \PDO::MYSQL_ATTR_INIT_COMMAND => "SET NAMES utf8mb4, sql_mode='NO_ENGINE_SUBSTITUTION'",
            ]);
            self::$db = $pdo;
            return $pdo;
        } catch (\Throwable $e) {
            if ($silent) {
                return false;
            }
            if (PHP_SAPI === 'cli') {
                fwrite(STDERR, 'MySQL: ' . $e->getMessage() . PHP_EOL);
                return false;
            }
            header('Content-Type: application/json');
            exit(json_encode(['error' => 'MySQL: ' . $e->getMessage()]));
        }
    }

    /**
     * Lee config/config.ini. Acepta tanto el formato propio del panel
     * ([database] / [redis]) como el formato heredado (host, db_user, db_pass).
     */
    private static function config(): array
    {
        $path = self::home() . 'config/config.ini';
        $ini = is_file($path) ? (parse_ini_file($path, true) ?: []) : [];
        $db = $ini['database'] ?? [];
        return [
            'host' => $db['host'] ?? $ini['host'] ?? '127.0.0.1',
            'port' => (int)($db['port'] ?? $ini['db_port'] ?? 3306),
            'dbname' => $db['dbname'] ?? $db['database'] ?? $ini['db_name'] ?? 'xui',
            'user' => $db['username'] ?? $db['user'] ?? $ini['db_user'] ?? 'xui',
            'pass' => $db['password'] ?? $db['pass'] ?? $ini['db_pass'] ?? '',
        ];
    }

    public static function home(): string
    {
        return defined('XUI_HOME') ? XUI_HOME : '/home/xui/';
    }

    // -----------------------------------------------------------------
    // Cifrado (mismo formato que usa el panel)
    // -----------------------------------------------------------------

    public static function encrypt($plain, $key = '', $extra = '')
    {
        $iv = substr(md5(sha1((string)$key)), 0, 16);
        $derived = md5(sha1((string)$extra) . (string)$key);
        $raw = openssl_encrypt((string)$plain, 'aes-256-cbc', $derived, OPENSSL_RAW_DATA, $iv);
        return self::base64urlEncode($raw);
    }

    public static function decrypt($encoded, $key = '', $extra = '')
    {
        $iv = substr(md5(sha1((string)$key)), 0, 16);
        $derived = md5(sha1((string)$extra) . (string)$key);
        return openssl_decrypt(self::base64urlDecode((string)$encoded), 'aes-256-cbc', $derived, OPENSSL_RAW_DATA, $iv);
    }

    private static function base64urlEncode($data)
    {
        return rtrim(strtr(base64_encode((string)$data), '+/', '-_'), '=');
    }

    private static function base64urlDecode($data)
    {
        return base64_decode(strtr((string)$data, '-_', '+/'));
    }

    // -----------------------------------------------------------------
    // Licencia
    // -----------------------------------------------------------------

    /**
     * Devuelve la licencia local como array [clave, ...] o NULL.
     * Se lee config/license.php:  <?php $rLicenseEnc = "...";
     */
    public static function getLicense($key = null)
    {
        $file = self::home() . 'config/' . self::LICENSE_FILE;
        if (!is_file($file)) {
            return null;
        }
        $rLicenseEnc = null;
        include $file;
        if (empty($rLicenseEnc)) {
            return null;
        }
        $plain = self::decrypt($rLicenseEnc, '0d01d1dc470b0b3a4d676ec49fb42261', 'faa33a7d87219846e40b75dbf5bc7932');
        return $plain ? explode('::', $plain) : null;
    }

    /**
     * Sin fichero de licencia se considera instalacion propia y el panel
     * arranca. Si existe licencia, se comprueba la caducidad (indice 3).
     */
    public static function verifyLicense($key = null)
    {
        $license = self::getLicense($key);
        if (!$license) {
            return true;
        }
        if (isset($license[3]) && (int)$license[3] > 0 && (int)$license[3] < time()) {
            return false;
        }
        return true;
    }

    public static function updateLicense($key = null, $port = null)
    {
        return ['status' => true, 'license' => null];
    }

    public static function checkReissues($key = null)
    {
        return 0;
    }

    public static function getMAC()
    {
        $mac = null;
        foreach (@scandir('/sys/class/net') ?: [] as $iface) {
            if ($iface === '.' || $iface === '..' || $iface === 'lo') {
                continue;
            }
            $value = strtolower(trim((string)@file_get_contents('/sys/class/net/' . $iface . '/address')));
            if ($value && $value !== '00:00:00:00:00:00') {
                $mac = $value;
                break;
            }
        }
        return $mac;
    }

    // -----------------------------------------------------------------
    // Estado / actualizaciones
    // -----------------------------------------------------------------

    /** Informe de estado firmado que el panel publica en /status.php */
    public static function checkStatus($data = null)
    {
        $payload = is_string($data) ? json_decode($data, true) : $data;
        if (!is_array($payload) || empty($payload['uuid'])) {
            return false;
        }
        $secret = defined('OPENSSL_EXTRA') ? OPENSSL_EXTRA : 'xui';
        return self::encrypt(json_encode($payload), $secret);
    }

    public static function checkUpdate($key = null)
    {
        return ['status' => true, 'version' => defined('XUI_VERSION') ? XUI_VERSION : null];
    }

    // -----------------------------------------------------------------
    // EPG
    // -----------------------------------------------------------------

    /**
     * Descarga y expande una guia EPG.
     * $request: ['action' => 'epg', 'id' => '1,2,3', 'days' => N, 'keep' => N]
     * Devuelve [id_canal => [ ['startTime','stopTime','title','description'], ... ]]
     */
    public static function getEPG($key = null, $request = [])
    {
        $ids = array_filter(array_map('intval', explode(',', (string)($request['id'] ?? ''))));
        $days = (int)($request['days'] ?? 7);
        if (!$ids) {
            return [];
        }
        $db = self::db();
        if (!$db) {
            return [];
        }
        $out = [];
        $now = time();
        $in = implode(',', array_fill(0, count($ids), '?'));
        $stmt = $db->prepare(
            'SELECT `epg_id`, `title`, `description`, `start`, `end` FROM `epg_data`
             WHERE `epg_id` IN (' . $in . ') AND `end` >= ? AND `start` <= ? ORDER BY `start` ASC'
        );
        $stmt->execute(array_merge($ids, [$now, $now + $days * 86400]));
        foreach ($stmt->fetchAll() as $row) {
            $out[(int)$row['epg_id']][] = [
                'startTime' => gmdate('Y-m-d H:i:s', (int)$row['start']),
                'stopTime' => gmdate('Y-m-d H:i:s', (int)$row['end']),
                'title' => $row['title'],
                'description' => $row['description'],
            ];
        }
        return $out;
    }

    /** Lista de canales EPG disponibles (id y nombre) */
    public static function getEPGChannels($key = null)
    {
        $db = self::db();
        if (!$db) {
            return [];
        }
        return $db->query('SELECT `id`, `epg_name` AS `name` FROM `epg` ORDER BY `epg_name` ASC')
            ->fetchAll(\PDO::FETCH_ASSOC);
    }

    // -----------------------------------------------------------------
    // Privilegios de load balancer
    // -----------------------------------------------------------------

    public static function grantPrivileges($key = null, $ip = null)
    {
        if (!$ip) {
            return false;
        }
        $db = self::db();
        if (!$db) {
            return false;
        }
        $config = self::config();
        $ip = preg_replace('/[^0-9a-fA-F:.]/', '', (string)$ip);
        $host = $ip . '%';
        foreach ([
            sprintf("CREATE USER IF NOT EXISTS '%s'@'%s' IDENTIFIED BY '%s'", $config['user'], $host, addslashes($config['pass'])),
            sprintf("GRANT ALL PRIVILEGES ON `%s`.* TO '%s'@'%s'", $config['dbname'], $config['user'], $host),
            'FLUSH PRIVILEGES',
        ] as $sql) {
            try {
                $db->exec($sql);
            } catch (\Throwable $e) {
                // Sin privilegios de root: el administrador del sistema lo aplica.
            }
        }
        return true;
    }

    public static function revokePrivileges($key = null, $ip = null)
    {
        $db = self::db();
        if (!$db || !$ip) {
            return false;
        }
        $config = self::config();
        $ip = preg_replace('/[^0-9a-fA-F:.]/', '', (string)$ip);
        try {
            $db->exec(sprintf("DROP USER IF EXISTS '%s'@'%s%%'", $config['user'], $ip));
        } catch (\Throwable $e) {
        }
        return true;
    }

    // -----------------------------------------------------------------
    // Copias de seguridad
    // -----------------------------------------------------------------

    /** Vuelca la base de datos a config/backups y devuelve la ruta del .sql */
    public static function backup($key = null, $label = null, $keep = 5)
    {
        $dir = self::home() . 'config/backups/';
        if (!is_dir($dir) && !@mkdir($dir, 0750, true)) {
            return false;
        }
        $config = self::config();
        $file = $dir . ($label ?: 'backup') . '_' . date('Ymd_His') . '.sql';
        $cmd = sprintf(
            'MYSQL_PWD=%s mysqldump --single-transaction --quick --skip-lock-tables -h %s -P %d -u %s %s > %s 2>/dev/null',
            escapeshellarg($config['pass']),
            escapeshellarg($config['host']),
            $config['port'],
            escapeshellarg($config['user']),
            escapeshellarg($config['dbname']),
            escapeshellarg($file)
        );
        exec($cmd, $out, $rc);
        if ($rc !== 0 || !is_file($file) || filesize($file) === 0) {
            @unlink($file);
            return false;
        }
        return $file;
    }

    /** Restaura un volcado .sql sobre la base de datos actual */
    public static function restore($key = null, $file = null)
    {
        if (!$file || !is_file($file)) {
            return false;
        }
        $config = self::config();
        $cmd = sprintf(
            'MYSQL_PWD=%s mysql -h %s -P %d -u %s %s < %s 2>/dev/null',
            escapeshellarg($config['pass']),
            escapeshellarg($config['host']),
            $config['port'],
            escapeshellarg($config['user']),
            escapeshellarg($config['dbname']),
            escapeshellarg($file)
        );
        exec($cmd, $out, $rc);
        return $rc === 0;
    }

    // -----------------------------------------------------------------

    private static function db(): ?\PDO
    {
        if (self::$db instanceof \PDO) {
            return self::$db;
        }
        $pdo = self::connect(null, true);
        return $pdo instanceof \PDO ? $pdo : null;
    }
}
