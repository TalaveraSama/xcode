# Panel IPTV autoalojado (XUI 1.5.13) - instalador propio

Instalador para Ubuntu 22.04/24.04 (y 20.04) que despliega el panel, la base de
datos y la pila de streaming desde cero, con marca propia y recursos front-end
reconstruidos.

## Instalación desde GitHub

Todo el instalador vive en la rama **`arena/293dbda2-xcode`**; `main` solo tiene
los scripts antiguos. Hay que clonar esa rama explícitamente:

```bash
# En Ubuntu 22.04/24.04 o Debian 12, como root
apt-get update && apt-get install -y git
git clone -b arena/293dbda2-xcode https://github.com/TalaveraSama/xcode.git /root/xcode
cd /root/xcode
sudo ./installer/install.sh --brand "Mi Marca" --color "#0aa0ff" \
     --domain panel.midominio.com --yes
```

Si ya clonaste antes:

```bash
cd /root/xcode
git fetch origin arena/293dbda2-xcode
git checkout arena/293dbda2-xcode
git pull
```

Comprobación rápida de que el clon es el bueno: `ls installer/install.sh` debe
existir. `sudo ./installer/install.sh --help` lista todas las opciones y funciona
también sin root (no toca el sistema).

## Desinstalar

```bash
sudo ./installer/uninstall.sh --dry-run   # ver qué haría, sin tocar nada
sudo ./installer/uninstall.sh             # quitar panel, BD y carpeta
sudo ./installer/uninstall.sh --keep-db --keep-config   # conservar datos y servicios
sudo ./installer/uninstall.sh --purge     # además nginx, PHP-FPM y Redis
```

Antes de borrar deja copia de `config/`, `content/` y un volcado SQL en
`/var/backups/xui`. No toca otras webs, otras bases ni otros usuarios de MySQL.

Documentación completa: **[docs/README.md](docs/README.md)**.
Vista previa del tema sin instalar: `installer/preview/panel.html`.

Contenido relevante:

| Ruta | Qué es |
|---|---|
| `installer/install.sh` | Instalador (nginx, PHP-FPM, MariaDB, Redis, RTMP, crons) |
| `installer/uninstall.sh` | Desinstalador (revierte lo anterior, con copia previa) |
| `installer/parts/assets.sh` | Recursos front-end y aplicación de la marca |
| `installer/php/` | `functions.php`, `seed.php`, `brand.php` |
| `installer/schema/*.sql` | Esquema de 77 tablas derivado del código |
| `installer/lang/{en,es}.ini` | 679 claves de traducción |
| `installer/assets/` | Tema propio (CSS/JS) |
| `tools/` | Generadores y verificadores (esquema, idiomas, goto, assets) |
| `decoded/` | Código del panel (propietario XUI.ONE, sin cambios de licencia) |

> Este repositorio no elimina la verificación de licencia del panel: se asume una
> licencia válida de XUI.ONE. El código de `decoded/` es software propietario y
> se distribuye tal cual; la personalización se limita a plantillas,
> configuración, recursos y correcciones funcionales.

---

## Historial del espejo original

This is an installation mirror for xtream ui software on Ubuntu 20.04.
Includes NGINX 1.19.2 and PHP 7.3.25.

### Update 08/03/2021: ###
- No planned update to come


### Update 11/01/2021: ###
- Fixed release
- Bumped xtream-ui admin to 22F Mods 13


### Update 08/12/2020: ###
- bumped php version from 7.2 to 7.3 following 7.2 obsolence
- fixed user_watcher.php disconnect users every minute because of wrong pid check.

Note: HLS activity is wrongly reported. You should use mpegts ouput and not hls while it's unfixed

### THANKS ###

Thanks to GTA for xtream-ui admin original interface
Thanks to emre1393 for being the wisdom of xui community

### Installation: ###

Update your ubuntu first, then install panel:
``` 
sudo apt update && sudo apt full-upgrade -y && sudo apt install python2 -y;  
wget https://github.com/NeySlim/xtreamui_mirror/raw/master/install.py; 
sudo python2 install.py 
```
  
If you want a whole NEW installation, choose MAIN and then UPDATE.  
If you want to install load balance on additional servers, add a server to panel in manage servers page, then run script and proceed with LB option.  
If you want to update admin panel, select UPDATE.

### Video tutorials : ###

[Xtream-UI Tutorials](https://www.youtube.com/playlist?list=PLJB51brdC_w7dTDxi1MPqiuk3JH5U2ekn "Xtream-UI Tutorials")

```
I accept Ethereum Donations
ETH Wallet: 0x0f06D10Dd5CDb1ec1D24587F527c5695A9ef5C9f
```
