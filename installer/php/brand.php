<?php
/**
 * brand.php - Genera la identidad visual del panel a partir de la marca.
 *
 * Produce, con GD (sin dependencias externas):
 *   www/assets/images/logo.png           (login)
 *   www/assets/images/logo-topbar.png    (barra superior, version clara)
 *   www/assets/images/favicon.png
 *   www/assets/css/custom.css            (color primario y ajustes de marca)
 *
 * Uso:
 *   php brand.php --home=/home/xui --brand="Mi Panel" --color=#4f7cff
 */

declare(strict_types=1);

$opts = getopt('', ['home:', 'brand:', 'color:', 'site:']);

/** Lee una opcion de getopt o del entorno (XUI_BRAND, XUI_COLOR, XUI_HOME). */
function opt(string $key, string $default, string $env): string
{
    global $opts;
    if (isset($opts[$key]) && $opts[$key] !== false) {
        return (string)$opts[$key];
    }
    $value = getenv($env);
    return ($value !== false && $value !== '') ? $value : $default;
}

$home = rtrim(opt('home', '/home/xui', 'XUI_HOME'), '/') . '/';
$brand = opt('brand', 'XUI Panel', 'XUI_BRAND');
$color = opt('color', '#4f7cff', 'XUI_COLOR');
$site = opt('site', '', 'XUI_SITE');

if (!is_dir($home . 'www/assets/images')) {
    fwrite(defined('STDERR') ? STDERR : fopen('php://stderr', 'wb'), "No existe {$home}www/assets/images (¿assets sin instalar?)\n");
    exit(2);
}

/** Convierte #rrggbb a [r,g,b] */
function hex2rgb(string $hex): array
{
    $hex = ltrim($hex, '#');
    if (strlen($hex) === 3) {
        $hex = $hex[0] . $hex[0] . $hex[1] . $hex[1] . $hex[2] . $hex[2];
    }
    return [hexdec(substr($hex, 0, 2)), hexdec(substr($hex, 2, 2)), hexdec(substr($hex, 4, 2))];
}

/** Mezcla un color con blanco (0..1) */
function tint(array $rgb, float $amount): array
{
    return array_map(fn($c) => (int)round($c + (255 - $c) * $amount), $rgb);
}

/** Mezcla un color con negro (0..1) */
function shade(array $rgb, float $amount): array
{
    return array_map(fn($c) => (int)round($c * (1 - $amount)), $rgb);
}

/**
 * Dibuja el logotipo: marca geometrica (cuadrado redondeado con "play" y onda)
 * + nombre de la marca. Devuelve un GD image.
 */
function make_logo(string $text, array $base, int $w, int $h, bool $dark_bg)
{
    $img = imagecreatetruecolor($w, $h);
    imagesavealpha($img, true);
    imagealphablending($img, false);
    imagefilledrectangle($img, 0, 0, $w, $h, imagecolorallocatealpha($img, 0, 0, 0, 127));
    imagealphablending($img, true);

    $light = tint($base, 0.45);
    $deep = shade($base, 0.30);

    // --- Icono: cuadrado redondeado con degradado vertical -------------
    $s = (int)($h * 0.80);
    $x0 = (int)($h * 0.06);
    $y0 = (int)(($h - $s) / 2);
    $radius = max(2, (int)($s * 0.26));

    for ($row = 0; $row < $s; $row++) {
        // recorte horizontal segun la fila para conseguir esquinas redondeadas
        $inset = 0;
        if ($row < $radius) {
            $dy = $radius - $row;
            $inset = (int)round($radius - sqrt(max(0, $radius * $radius - $dy * $dy)));
        } elseif ($row > $s - $radius) {
            $dy = $row - ($s - $radius - 1);
            $inset = (int)round($radius - sqrt(max(0, $radius * $radius - $dy * $dy)));
        }
        $t = $row / max(1, $s - 1);
        $col = imagecolorallocate(
            $img,
            (int)round($light[0] + ($deep[0] - $light[0]) * $t),
            (int)round($light[1] + ($deep[1] - $light[1]) * $t),
            (int)round($light[2] + ($deep[2] - $light[2]) * $t)
        );
        imageline($img, $x0 + $inset, $y0 + $row, $x0 + $s - $inset, $y0 + $row, $col);
    }

    // --- Play centrado en el icono ------------------------------------
    $cx = $x0 + (int)($s * 0.53);
    $cy = $y0 + (int)($s * 0.50);
    $r = (int)($s * 0.20);
    imagefilledpolygon($img, [
        $cx - (int)($r * 0.55), $cy - $r,
        $cx - (int)($r * 0.55), $cy + $r,
        $cx + (int)($r * 1.00), $cy,
    ], imagecolorallocatealpha($img, 255, 255, 255, 10));

    if ($text === '') {
        return $img;
    }

    // --- Texto de la marca --------------------------------------------
    $text_color = imagecolorallocate($img, ...($dark_bg ? [255, 255, 255] : shade($base, 0.55)));
    $tx = $x0 + $s + (int)($h * 0.16);
    $max_width = max(10, $w - $tx - (int)($h * 0.05));
    $font = null;
    foreach ([
        '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',
        '/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf',
        '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',
        '/usr/share/fonts/TTF/DejaVuSans-Bold.ttf',
    ] as $candidate) {
        if (is_file($candidate)) {
            $font = $candidate;
            break;
        }
    }

    if ($font) {
        $size = (int)($h * 0.40);
        while ($size > 7) {
            $box = imagettfbbox($size, 0, $font, $text);
            if (abs($box[2] - $box[0]) <= $max_width) {
                break;
            }
            $size -= 2;
        }
        $box = imagettfbbox($size, 0, $font, $text);
        $th = abs($box[7] - $box[1]);
        imagettftext($img, $size, 0, $tx, (int)(($h + $th) / 2), $text_color, $font, $text);
        return $img;
    }

    // Sin TTF: se dibuja con la fuente interna y se escala con mascara alfa
    $tw = imagefontwidth(5) * strlen($text);
    $th = imagefontheight(5);
    $text_img = imagecreatetruecolor($tw, $th);
    imagesavealpha($text_img, true);
    imagealphablending($text_img, false);
    imagefilledrectangle($text_img, 0, 0, $tw, $th, imagecolorallocatealpha($text_img, 0, 0, 0, 127));
    imagealphablending($text_img, true);
    imagestring($text_img, 5, 0, 0, $text, imagecolorallocate($text_img, 255, 255, 255));

    $target_h = (int)($h * 0.42);
    $target_w = (int)($tw * ($target_h / $th));
    if ($target_w > $max_width) {
        $target_w = $max_width;
        $target_h = (int)($th * ($max_width / $tw));
    }
    $scaled = imagecreatetruecolor($target_w, $target_h);
    imagesavealpha($scaled, true);
    imagealphablending($scaled, false);
    imagefilledrectangle($scaled, 0, 0, $target_w, $target_h, imagecolorallocatealpha($scaled, 0, 0, 0, 127));
    imagealphablending($scaled, true);
    imagecopyresampled($scaled, $text_img, 0, 0, 0, 0, $target_w, $target_h, $tw, $th);

    // Tinta del color de marca conservando el alfa del texto escalado
    [$tr, $tg, $tb] = $dark_bg ? [255, 255, 255] : shade($base, 0.55);
    for ($y = 0; $y < $target_h; $y++) {
        for ($x = 0; $x < $target_w; $x++) {
            $rgba = imagecolorat($scaled, $x, $y);
            $alpha = ($rgba >> 24) & 0x7F;
            $lum = (($rgba >> 16) & 0xFF) + (($rgba >> 8) & 0xFF) + ($rgba & 0xFF);
            if ($lum > 90) {
                imagesetpixel($img, $tx + $x, (int)(($h - $target_h) / 2) + $y,
                    imagecolorallocatealpha($img, $tr, $tg, $tb, $alpha));
            }
        }
    }
    imagedestroy($scaled);
    imagedestroy($text_img);
    return $img;
}

$base = hex2rgb($color);
$imgDir = $home . 'www/assets/images';
$cssDir = $home . 'www/assets/css';

// logo para fondo oscuro (login / sidebar)
$logo = make_logo($brand, $base, 720, 160, true);
imagepng($logo, $imgDir . '/logo.png');
imagedestroy($logo);

// logo para barra superior clara
$logoTop = make_logo($brand, $base, 720, 160, false);
imagepng($logoTop, $imgDir . '/logo-topbar.png');
imagedestroy($logoTop);

// favicon cuadrado (solo el icono)
$fav = make_logo('', $base, 128, 128, true);
imagepng($fav, $imgDir . '/favicon.png');
imagedestroy($fav);

// CSS de marca
[$r, $g, $b] = $base;
$css = <<<CSS
/* Identidad visual generada por brand.php el %s */
:root {
	--xui-brand: %s;
	--xui-brand-rgb: %d, %d, %d;
	--xui-brand-dark: #%02x%02x%02x;
	--xui-brand-light: #%02x%02x%02x;
}

/* Acentos del tema */
a, .text-primary, .nav-link.active, .sidebar-menu > ul > li.active > a { color: var(--xui-brand) !important; }
.btn-primary, .bg-primary, .badge-primary, .custom-control-input:checked ~ .custom-control-label::before {
	background-color: var(--xui-brand) !important;
	border-color: var(--xui-brand) !important;
}
.btn-primary:hover, .btn-primary:focus { background-color: var(--xui-brand-dark) !important; border-color: var(--xui-brand-dark) !important; }
.form-control:focus { border-color: var(--xui-brand) !important; box-shadow: 0 0 0 2px rgba(var(--xui-brand-rgb), .18) !important; }
.sidebar-menu > ul > li.active > a { background: rgba(var(--xui-brand-rgb), .10) !important; }

/* Login */
.account-pages .card { border-radius: 14px; box-shadow: 0 18px 48px rgba(0, 0, 0, .28); }
.account-pages .logo span img { max-height: 68px; width: auto; }

/* Marca en la barra superior */
.logo span img { max-height: 40px; width: auto; }
CSS;
$css = sprintf(
    $css,
    date('Y-m-d H:i'),
    $color,
    $r, $g, $b,
    ...array_merge(shade($base, 0.22), tint($base, 0.35))
);
file_put_contents($cssDir . '/custom.css', $css);

// Favicon en el HTML (admin/header.php usa <link rel="shortcut icon" ...>)
$head = $home . 'admin/header.php';
if (is_file($head)) {
    $src = file_get_contents($head);
    if (strpos($src, 'favicon.png') === false && strpos($src, 'shortcut icon') !== false) {
        $src = preg_replace(
            '/(<link[^>]*rel=["\']shortcut icon["\'][^>]*>)/i',
            '<link rel="shortcut icon" href="assets/images/favicon.png">',
            $src,
            1
        );
        file_put_contents($head, $src);
    }
}

// Pie de pagina con la marca y sin enlaces al vendedor original
foreach (['admin/footer.php', 'reseller/footer.php'] as $file) {
    $path = $home . $file;
    if (!is_file($path)) {
        continue;
    }
    $src = file_get_contents($path);
    $src = preg_replace(
        '/&copy;\s*(<img[^>]*>)?\s*\d{4}/',
        '&copy; ' . date('Y') . ' ' . htmlspecialchars($brand, ENT_QUOTES),
        $src
    );
    $src = str_replace('https://xui.one/billing/', '#', $src);
    $src = str_replace('https://update.xui.one/', '#', $src);
    file_put_contents($path, $src);
}

$site = $site ?: 'localhost';
echo "Marca aplicada: {$brand} ({$color}) — {$site}" . PHP_EOL;
