# Personalización e instalación del panel

Este documento describe el instalador propio que acompaña al código de `decoded/`
y qué se ha personalizado respecto al volcado original.

> **Aviso legal / de alcance.** El código de `decoded/` es software propietario de
> XUI.ONE, distribuido aquí tal cual desde `TalaveraSama/xuione-decoded`. Este
> repositorio **no elimina ni altera la verificación de licencia**: se asume que
> quien lo instala dispone de una licencia válida. Todo lo que hay fuera de
> `decoded/` (instalador, esquema, idiomas, tema, herramientas) es trabajo nuevo
> bajo la licencia del repositorio.
>
> El código PHP del volcado está ofuscado (nombres de variables y funciones son
> hashes). Por eso la personalización se limita a **plantillas, configuración,
> recursos front-end y correcciones funcionales**, no a una reescritura de la
> lógica de negocio.

---

## 1. Instalación rápida

```bash
# En un Ubuntu 22.04 / 24.04 o Debian 12 recién instalado, como root:
apt-get update && apt-get install -y git
git clone https://github.com/TalaveraSama/xcode.git /root/xcode
cd /root/xcode
sudo ./installer/install.sh --brand "Mi Marca" --color "#0aa0ff" --domain panel.midominio.com
```

El trabajo de personalización (instalador, esquema, tema, idiomas, herramientas)
vive en la rama **`arena/293dbda2-xcode`**, no en `main`, que solo tiene los
scripts antiguos. Para instalarlo hay que clonar esa rama:

```bash
git clone -b arena/293dbda2-xcode https://github.com/TalaveraSama/xcode.git /root/xcode
# o, si ya se clonó main:
git -C /root/xcode fetch origin arena/293dbda2-xcode
git -C /root/xcode checkout arena/293dbda2-xcode
```

`git clone` normal (rama por defecto) **no** trae `installer/`: en `main` solo hay
`balancer*.py` e `install*.py`. Se puede comprobar antes de nada con
`ls /root/xcode/installer` — si no existe, estás en la rama equivocada.

Requisitos y comprobaciones previas:

```bash
id -u                                  # debe ser 0 (root)
cat /etc/os-release | head -3          # Ubuntu 22.04/24.04 o Debian 12
sudo ./installer/install.sh --help     # funciona tambien sin root: no toca el sistema
```

El instalador es interactivo por defecto; con `--yes` no hace preguntas y usa los
valores por defecto. Todo lo que hace queda en `/var/log/xui-install.log`.

### Opciones principales

| Opción | Descripción | Por defecto |
|---|---|---|
| `--type main\|lb` | Servidor principal (panel + BD) o balanceador | `main` |
| `--path /home/xui` | Ruta de instalación | `/home/xui` |
| `--domain ejemplo.com` | Dominio del panel (para certificado y vhost) | ninguno |
| `--port 80` / `--ssl-port 443` | Puertos HTTP / HTTPS | `80` / `443` |
| `--ssl` / `--no-ssl` | Forzar o desactivar HTTPS | automático |
| `--brand "Nombre"` | Nombre de marca (logo, título, CSS) | `XUI Panel` |
| `--color "#rrggbb"` | Color de marca | `#ff5c8a` |
| `--admin-user` / `--admin-pass` | Credenciales del administrador | `admin` / aleatoria |
| `--lang en\|es` | Idioma del panel | `en` |
| `--skip-streaming` | No instalar nginx-rtmp ni ffmpeg | no |
| `--skip-assets` | No descargar CSS/JS (instalación sin salida a internet) | no |
| `--force` | Reinstalar sobre una instalación existente | no |

### Qué instala

* **nginx** con los vhosts del panel, `/admin`, `/reseller`, `/player`,
  `/assets` (estáticos), API de clientes y el endpoint `status`.
* **PHP-FPM** con el pool `xui`, `open_basedir` restringido y un
  `includes/bootstrap.php` que carga constantes y `Xui\Functions`.
* **MariaDB** con el esquema generado (77 tablas) y el usuario del panel.
* **Redis/KeyDB** para caché y colas; **ffmpeg** y **nginx-rtmp** para streaming
  (opcional con `--skip-streaming`).
* **Crons** del panel (EPG, limpieza, señales, watchdog).
* **Recursos front-end** (`www/assets`): Bootstrap, jQuery, DataTables,
  Select2, jBox, iconos… y el tema propio.
* **Marca**: `brand.php` pinta el logo, el favicon y `assets/css/custom.css`
  con el nombre y el color elegidos.

El script es idempotente: si se corta a medias, se puede volver a lanzar y
continúa (con `--force` si ya hay una instalación en `--path`; antes hace copia
en `/var/backups/xui`).

### Si algo falla

| Mensaje | Causa | Solución |
|---|---|---|
| `Ejecuta el instalador como root` | se lanzó sin `sudo` | `sudo ./installer/install.sh …` |
| `No encuentro decoded/ junto al instalador` | clon de la rama equivocada | clonar `-b arena/293dbda2-xcode` (ver arriba) |
| `No se pudieron instalar los paquetes base` | repositorios de la distro sin actualizar o sin salida a internet | `apt-get update`; comprobar `ping deb.debian.org` y la DNS |
| `No disponibles en el repositorio: ffmpeg …` | mirror incompleto | solo es un aviso: el panel arranca; instalar el paquete cuando el mirror lo tenga |
| `No se pudieron descargar todos los recursos` | el servidor no llega a `registry.npmjs.org` | abrir ese host, o `--skip-assets` y copiar `www/assets` después |
| `GeoLite2.mmdb vacio` | base GeoIP no incluida | copiar la `.mmdb` real en `/home/xui/bin/maxmind/` para el bloqueo por país |

---

## 1b. Desinstalar

`installer/uninstall.sh` deshace lo que hizo el instalador. Es idempotente: se
puede repetir y solo actúa sobre lo que siga existiendo.

```bash
# ver qué haría, sin tocar nada (recomendado la primera vez)
sudo ./installer/uninstall.sh --dry-run

# desinstalar el panel, su base de datos y su carpeta
sudo ./installer/uninstall.sh

# quitar también nginx, PHP-FPM y Redis del sistema
sudo ./installer/uninstall.sh --purge

# solo el panel: conservar nginx/PHP/cron/Redis y la base de datos
sudo ./installer/uninstall.sh --keep-config --keep-db
```

Qué hace, en orden:

1. Copia `config/` y `content/` a `/var/backups/xui/xui-uninstall-<fecha>.tar.gz`
   y vuelca la base de datos a `xui-db-<fecha>.sql` (se conserva siempre).
2. Para y deshabilita `xui.service` y borra `/etc/systemd/system/xui.service`.
3. Quita `/etc/nginx/sites-{available,enabled}/xui` y `/etc/nginx/conf.d/xui-limits.conf`,
   y **restaura `sites-enabled/default`** (el instalador lo elimina) para que
   nginx siga sirviendo algo en el puerto 80.
4. Borra el pool `/etc/php/<v>/fpm/pool.d/xui.conf` y los `99-xui.ini`, y
   reinicia PHP-FPM sin el pool del panel.
5. Borra `/etc/cron.d/xui`.
6. Quita el drop-in `/etc/systemd/system/redis-server.service.d/xui.conf` y
   `/etc/redis/xui.conf`, y reinicia Redis con la configuración del paquete.
7. Retira con `ufw` los puertos que abrió el panel (los lee del vhost antes de
   borrarlo).
8. Borra la base de datos y el usuario de MySQL (solo si el usuario es `xui`).
9. Borra `--path` (por defecto `/home/xui`).

| Opción | Efecto |
|---|---|
| `--dry-run` | enseña cada acción y el comando, sin ejecutar |
| `--yes` | no pregunta (las contraseñas y datos no se muestran nunca) |
| `--keep-db` | conserva la base de datos y el usuario de MySQL |
| `--keep-config` | no toca nginx, PHP-FPM, cron ni Redis: solo el panel |
| `--purge` | desinstala nginx, PHP-FPM y Redis (`mariadb-server` **no**) |
| `--purge-mariadb` | además MariaDB — **borra `/var/lib/mysql`, todas las bases** |
| `--no-backup` | no crea copia antes de borrar (no recomendado) |
| `--path`, `--backup-dir` | rutas de la instalación y de la copia |
| `--force` | sigue aunque no detecte una instalación completa |

No toca nunca ficheros de otros sitios de nginx, otras bases de datos, el
usuario `root` de MySQL, `yt-dlp` ni las bases GeoIP copiadas a mano. Rechaza
rutas peligrosas (`/`, `/home`, `/root`).

Durante la desinstalación se escribe `/var/log/xui-uninstall.log`.

---

## 2. Estructura del repositorio

```
installer/
  install.sh            Instalador principal (punto de entrada)
  uninstall.sh          Desinstalador (revierte install.sh)
  parts/assets.sh       Fase de recursos front-end y marca
  php/functions.php     Clase Xui\Functions que falta en el volcado
  php/seed.php          Usuario admin, servidor principal y ajustes iniciales
  php/brand.php         Generador de logo/favicon/custom.css (solo GD)
  schema/*.sql          Esquema (77 tablas) derivado de XC_VM
  lang/{en,es}.ini      679 claves de traducción
  assets/               Tema propio: css/ y js/
  preview/panel.html    Vista previa estática del panel
tools/
  fetch_assets.sh       Descarga las librerías front-end desde npm
  gen_schema.py         Genera installer/schema/*.sql desde el código
  schema_audit.py       Comprueba tablas/columnas usadas por el PHP
  gen_lang.py           Extrae las claves de idioma del código
  gen_icon_aliases.py   Genera los alias de iconos antiguos
  goto_audit.py         Valida etiquetas y saltos del PHP descompilado
  goto_structural.py    Detecta goto dentro de bucles/switch
  fix_switch_orphans.py Repara los bloques huérfanos de los switch
decoded/                Código del panel (sin tocar la lógica, ver §5)
docs/                   Esta documentación
```

---

## 3. Los recursos front-end (`www/assets`)

El volcado **no incluye** la carpeta `www/assets`: sin ella el panel se ve sin
estilos y los DataTables, modales, tooltips o datepickers no funcionan. El
instalador la reconstruye con `tools/fetch_assets.sh`, que descarga los paquetes
desde `registry.npmjs.org` (no usa CDN, que suelen estar bloqueados) y coloca
cada fichero con la ruta exacta que espera el HTML del panel.

```bash
# regenerar a mano (por ejemplo tras actualizar el tema)
ASSETS_DIR=/home/xui/www/assets ./tools/fetch_assets.sh
./tools/fetch_assets.sh --check      # solo verificar
```

### Qué se descarga

* Núcleo: jQuery 3.6.4, Bootstrap 4.6.2, Popper, Moment.
* Tablas: DataTables 1.13.8 + extensiones (botones, responsive, select,
  keytable, rowreorder) con estilos Bootstrap 4.
* Formularios y widgets: Select2, jQuery UI, jBox, Switchery, nice-select,
  jquery-toast, Parsley, maxlength, touchspin, clockpicker, daterangepicker,
  colorpicker, jquery-number, knob, Quill, jquery-steps, nestable2, jsTree.
* Gráficos: ApexCharts, Peity. LazyLoad y svg-inject.
* Iconos y tipografía: Material Design Icons, Font Awesome 6, Line Awesome,
  Ionicons, Feather y Nunito. Todo autoalojado (sin llamadas a Google Fonts).

### Piezas con sustituto

Dos dependencias no se pueden redistribuir y llevan un sustituto compatible:

| Pieza | Motivo | Sustituto |
|---|---|---|
| `libs/jquery-vectormap/*` | el build 1.2.2 no está publicado en npm | mapa de puntos proporcional a los datos |
| `libs/jwplayer/*` | licencia comercial | API compatible sobre `<video>` nativo |

Para usar los originales, basta copiarlos encima en `www/assets/libs/`.

### Tema propio

`installer/assets/css/app.css` reproduce la estructura real del panel, tomada de
`admin/header.php` y `admin/login.php`: `#topnav > .navbar-custom` con el logo
(`logo-topbar.png`), el menú **horizontal** `.navigation-menu > li.has-submenu`
con submenús y `.megamenu`, la zona derecha (`.topnav-menu`, buscador,
notificaciones, usuario), `.wrapper.boxed-layout*`, tarjetas, tablas con
DataTables, formularios, botones, insignias, modales, y la pantalla de acceso
`.account-pages.vertical-center`. El modo oscuro vive en el mismo fichero bajo
`body.dark` (cookie `theme=1`).

`theme.css` añade los detalles de marca y los estados que el JS marca en tiempo
real (`active`, `in`, `open`), `extra.css` los ajustes finos, y `icons.css`,
`modal.css` y `listings.css` el resto. Los JS son `app.js` (menús, tablas,
avisos, peticiones) y `listings.js` (listados, paginación, reproductor).

Los alias oscuros que pide el `<head>` del panel (`bootstrap.dark.css`,
`app.dark.css`, `custom.dark.css`, `listings.dark.css`) son **shims de una
línea** con un `@import` al fichero claro: el tema oscuro ya está dentro de
`app.css`, así no se duplican 200 KB de Bootstrap.

El color de marca vive en `custom.css`, generado por `brand.php`:

```bash
XUI_HOME=/home/xui XUI_BRAND="Mi Marca" XUI_COLOR="#0aa0ff" php installer/php/brand.php
```

### Vista previa

`installer/preview/panel.html` es una página estática que carga los mismos CSS y
JS del panel para ver el resultado **sin instalar nada** y con el marcado
copiado de `admin/header.php`: barra superior con logo, menú horizontal con
submenús, contadores, notificaciones, menú de usuario, tarjetas de resumen, tabla
de paquetes, formulario de alta, pantalla de acceso, componentes e iconos. El
conmutador Claro/Oscuro (abajo a la derecha) aplica `body.dark`.

```bash
python3 -m http.server 8080        # desde la raíz del repositorio
# abrir http://localhost:8080/installer/preview/panel.html
```

---

## 4. Esquema de base de datos

El panel no trae `database.sql` utilizable, así que el esquema se **deriva del
código** con `tools/gen_schema.py` y se contrasta con XC_VM (`Vateron-Media/XC_VM`,
AGPL-3.0) para nombres y tipos:

* 77 tablas, repartidas en `01-core`, `02-streams`, `03-clients`, `04-vod`,
  `05-system`, todas `CREATE TABLE IF NOT EXISTS` y `utf8mb4_unicode_ci`.
* `tools/schema_audit.py --base installer/schema` analiza las ~2.600 sentencias
  SQL del PHP y verifica tabla por tabla y columna por columna. Estado actual:
  **0 tablas y 0 columnas faltantes**.

```bash
python3 tools/gen_schema.py       # regenerar desde el código
python3 tools/schema_audit.py --base installer/schema
```

Las 17 tablas "heredadas" que aparecen en `includes/cli/migrate.php` son de
instalaciones antiguas y el propio panel las migra; no forman parte del esquema.

---

## 5. Correcciones aplicadas al código descompilado

El volcado venía de un decompilador y **no arrancaba**: `goto` a etiquetas
inexistentes, saltos dentro de bucles y `switch`, etiquetas duplicadas y algún
`extends` sobre una interfaz. Se corrigió con herramientas propias, que sirven
para verificar el árbol en cualquier momento:

```bash
python3 tools/goto_audit.py        # etiquetas y saltos: 0 fallos en 294 ficheros
                                   # (292 .php + status + tools)
python3 tools/goto_structural.py   # goto dentro de bucles/switch: 0
```

`tools/fix_switch_orphans.py` mueve los bloques de código que quedaron dentro de
un `switch` pero que son destino de un `goto` externo. Es idempotente y converge
solo; aun así, conviene hacer copia antes de usarlo sobre un árbol nuevo.

Ficheros con cambios funcionales (no sólo estéticos):
`crons/root_signals.php`, `player/functions.php`, `includes/pdo.php`,
`includes/admin.php`, `includes/admin_api.php`, `includes/xui.php`,
`crons/epg.php`, `reseller/dashboard.php`, `includes/libs/m3u_v2.php`.

Los bloques tocados están marcados con `/* XUI-FIX: ... */` para localizarlos.

---

## 6. Verificación

```bash
# sintaxis PHP de los 292 ficheros (requiere php-cli)
find decoded -name '*.php' -print0 | xargs -0 -n1 php -l >/dev/null && echo OK

# etiquetas y saltos
python3 tools/goto_audit.py
python3 tools/goto_structural.py

# coherencia del esquema
python3 tools/schema_audit.py --base installer/schema

# recursos front-end
./tools/fetch_assets.sh --check

# interfaz (jsdom, sin navegador): menús, tablas, avisos, jugador
NODE_PATH=/tmp/jsdomtest/node_modules node tools/check_frontend.js

# instalador (solo comprobación de sintaxis)
bash -n installer/install.sh && bash -n installer/parts/assets.sh
```

Estado actual de la verificación:

| Comprobación | Resultado |
|---|---|
| Sintaxis PHP (292 `.php` + `status` y `tools`) | 294 ficheros, 0 errores |
| `tools/goto_audit.py` | 294 ficheros, 0 saltos rotos |
| `tools/goto_structural.py` | 0 problemas |
| `tools/schema_audit.py --base installer/schema` | 0 tablas, 0 columnas |
| `tools/fetch_assets.sh --check` | 370 ficheros, 6,5 MB |
| `tools/check_frontend.js` | 29/29, 0 errores de JS |
| `bash -n` de `install.sh`, `parts/assets.sh` y `uninstall.sh` | sin errores |
| `uninstall.sh` sobre una instalación simulada | borra lo previsto, conserva el resto, `--dry-run` sin efectos |

`check_frontend.js` necesita jsdom (`npm i jsdom`) y acepta la variable
`NODE_PATH` para tomar un jsdom ya instalado fuera del repositorio. Comprueba
sobre `installer/preview/panel.html`: submenús (horizontal y lateral), botón de
menú móvil, filtro de tablas, `$.toast`, `jBox.Confirm`, reproductor y
paginación de listas.

---

## 7. Personalización

### Cambiar la marca

Nombre, color, logo y favicon se generan con `brand.php` (sólo necesita GD):

```bash
XUI_HOME=/home/xui XUI_BRAND="Mi Marca" XUI_COLOR="#0aa0ff" \
    XUI_SITE="panel.midominio.com" php installer/php/brand.php
```

Regenera `www/assets/images/{logo,logo-topbar,favicon}.png` y
`www/assets/css/custom.css` (variables `--xui-brand*`). Si quieres un logo
propio, sustituye `logo.png` y `logo-topbar.png` por tus imágenes (PNG con
fondo transparente, ~38 px de alto para la barra superior).

### Cambiar textos del tema

Los textos del panel vienen del código; los del tema propio están en
`installer/assets/{css,js}` y los del instalador en `installer/lang/*.ini`
(679 claves, generadas con `tools/gen_lang.py` desde el propio código).

### Añadir idiomas

1. Copia `installer/lang/en.ini` a `<codigo>.ini` y traduce.
2. Añade el código a la lista de idiomas del instalador.
3. `./installer/install.sh --lang <codigo>`.

---

## 8. Problemas conocidos

* **Licencia.** El panel valida contra `update.xui.one`; sin licencia válida no
  pasa de la pantalla de licencia. Este repositorio no modifica esa comprobación.
* **Ubuntu 20.04 vs 22.04/24.04.** 20.04 es la combinación con menos roces;
  en 22.04/24.04 el instalador aplica los ajustes de PHP 8.x y nginx 1.2x.
* **GeoLite2.** `bin/maxmind/GeoLite2.mmdb` se crea vacío: el bloqueo por país
  no funciona hasta copiar la base real de MaxMind.
* **JW Player / vectormap.** Ver §3: sustitutos funcionales, no los originales.
* **`goto` restante.** Quedan dos `goto` residuales comentados en
  `crons/root_signals.php` (bucles reescritos a mano); no afectan a la ejecución.
