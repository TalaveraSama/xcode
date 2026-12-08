#!/usr/bin/env python3
"""
gen_icon_aliases.py - genera installer/assets/css/icons-aliases.css

El HTML del dump usa cinco familias de iconos a la vez:
    mdi-*   Material Design Icons   (127 nombres)
    fe-*    Feather                 (17 nombres, como CLASE no como atributo)
    la-*    Line Awesome
    ion-*   Ionicons
    fi-*    (feather/otros)

En disco solo instalamos MDI, Font Awesome 6, Line Awesome e Ionicons. Este
script comprueba que cada clase usada por el panel tenga un glifo real en esas
hojas y, cuando no lo tiene (renombrados de MDI v4->v7, `fe-*` de Feather),
emite un alias CSS apuntando a un glifo equivalente ya presente.

Uso:  python3 tools/gen_icon_aliases.py [--check]
      --check  solo informa de los iconos sin resolver (no escribe)
"""
import glob
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ASSETS = os.path.join(ROOT, 'decoded', 'www', 'assets')
OUT = os.path.join(ROOT, 'installer', 'assets', 'css', 'icons-aliases.css')

# Iconos de Feather -> nombre equivalente en Font Awesome 6 (free solid)
FEATHER_TO_FA = {
    'activity': 'wave-square',
    'alert-circle': 'circle-exclamation',
    'alert-triangle': 'exclamation-triangle',
    'arrow-down': 'arrow-down',
    'arrow-left': 'arrow-left',
    'arrow-right': 'arrow-right',
    'arrow-up': 'arrow-up',
    'bar-chart': 'chart-column',
    'bar-chart-2': 'chart-simple',
    'bell': 'bell',
    'calendar': 'calendar-days',
    'check': 'check',
    'check-circle': 'circle-check',
    'check-square': 'square-check',
    'chevron-down': 'chevron-down',
    'chevron-left': 'chevron-left',
    'chevron-right': 'chevron-right',
    'chevron-up': 'chevron-up',
    'clock': 'clock',
    'copy': 'copy',
    'credit-card': 'credit-card',
    'database': 'database',
    'delete': 'trash',
    'dollar-sign': 'dollar-sign',
    'fi-arrow-right': 'arrow-right',
    'download': 'download',
    'edit': 'pen-to-square',
    'eye': 'eye',
    'eye-off': 'eye-slash',
    'file': 'file',
    'file-text': 'file-lines',
    'film': 'film',
    'filter': 'filter',
    'folder': 'folder',
    'globe': 'globe',
    'grid': 'table-cells',
    'hard-drive': 'hard-drive',
    'heart': 'heart',
    'help-circle': 'circle-question',
    'home': 'house',
    'image': 'image',
    'info': 'circle-info',
    'key': 'key',
    'layers': 'layer-group',
    'link': 'link',
    'list': 'list',
    'lock': 'lock',
    'log-in': 'right-to-bracket',
    'log-out': 'right-from-bracket',
    'mail': 'envelope',
    'map-pin': 'location-dot',
    'menu': 'bars',
    'minus': 'minus',
    'monitor': 'display',
    'moon': 'moon',
    'more-horizontal': 'ellipsis',
    'more-vertical': 'ellipsis-vertical',
    'music': 'music',
    'pause': 'pause',
    'pause-circle': 'circle-pause',
    'percent': 'percent',
    'play': 'play',
    'play-circle': 'circle-play',
    'plus': 'plus',
    'plus-circle': 'circle-plus',
    'power': 'power-off',
    'radio': 'tower-broadcast',
    'refresh-cw': 'arrows-rotate',
    'repeat': 'repeat',
    'save': 'floppy-disk',
    'search': 'magnifying-glass',
    'server': 'server',
    'settings': 'gear',
    'shield': 'shield-halved',
    'shopping-cart': 'cart-shopping',
    'sliders': 'sliders',
    'star': 'star',
    'sun': 'sun',
    'tag': 'tag',
    'trash': 'trash-can',
    'trending-down': 'arrow-trend-down',
    'trending-up': 'arrow-trend-up',
    'tv': 'tv',
    'upload': 'upload',
    'user': 'user',
    'user-check': 'user-check',
    'user-plus': 'user-plus',
    'users': 'users',
    'video': 'video',
    'volume-2': 'volume-high',
    'wifi': 'wifi',
    'wifi-off': 'wifi-slash',
    'x': 'xmark',
    'x-circle': 'circle-xmark',
    'zap': 'bolt',
}

# Nombres de MDI que cambiaron entre v4 (los usa el dump) y v7 (instalado)
MDI_RENAMED = {
    'mdi-account-card-details-outline': 'mdi-card-account-details-outline',
    'mdi-account-card-details': 'mdi-card-account-details',
    'mdi-coin': 'mdi-circle-multiple-outline',
    'mdi-coins': 'mdi-circle-multiple',
    'mdi-flower-tulip': 'mdi-flower',
    'mdi-flower-tulip-outline': 'mdi-flower-outline',
    'mdi-desktop-tower-monitor': 'mdi-monitor',
    'mdi-hazard-lights': 'mdi-alert',
    'mdi-delete': 'mdi-trash-can',
    'mdi-account-badge-outline': 'mdi-account-box-outline',
    'mdi-chevron-triple-up': 'mdi-chevron-up',
    'mdi-chevron-triple-down': 'mdi-chevron-down',
    'mdi-image-size-select-large': 'mdi-image-size-select-large',
    'mdi-lan-connect': 'mdi-lan',
    'mdi-lock-reset': 'mdi-lock-reset',
    'mdi-backup-restore': 'mdi-backup-restore',
    'mdi-block-helper': 'mdi-cancel',
    'mdi-radio-tower': 'mdi-access-point',
    'mdi-marker': 'mdi-map-marker',
    'mdi-play-speed': 'mdi-speedometer',
    'mdi-upload-network-outline': 'mdi-upload-network-outline',
    'mdi-close-network-outline': 'mdi-close-network-outline',
    'mdi-arrow-up-down-bold-outline': 'mdi-arrow-up-down',
    'mdi-format-line-spacing': 'mdi-format-line-spacing',
    'mdi-view-sequential': 'mdi-view-sequential',
    'mdi-selection-off': 'mdi-selection-off',
    'mdi-shield-check-outline': 'mdi-shield-check-outline',
    'mdi-folder-alert-outline': 'mdi-folder-alert-outline',
    'mdi-information-variant': 'mdi-information-variant',
    'mdi-message-alert': 'mdi-message-alert',
    'mdi-plus-circle-multiple-outline': 'mdi-plus-circle-multiple-outline',
    'mdi-wifi-strength-3': 'mdi-wifi-strength-3',
    'mdi-wifi-strength-off': 'mdi-wifi-strength-off',
    'mdi-television-guide': 'mdi-television-guide',
    'mdi-account-multiple-outline': 'mdi-account-multiple-outline',
    'mdi-subdirectory-arrow-left': 'mdi-subdirectory-arrow-left',
    'mdi-arrow-down-thick': 'mdi-arrow-down-bold',
    'mdi-arrow-up-thick': 'mdi-arrow-up-bold',
    'mdi-cellphone-key': 'mdi-cellphone-key',
    'mdi-certificate': 'mdi-certificate',
    'mdi-youtube-tv': 'mdi-youtube-tv',
}


def read(path):
    try:
        with open(path, encoding='utf-8', errors='ignore') as fh:
            return fh.read()
    except OSError:
        return ''


def used_icons():
    """Todas las clases de icono referenciadas por el PHP y por el HTML."""
    found = {}
    for path in glob.glob(os.path.join(ROOT, 'decoded', '**', '*.php'), recursive=True):
        text = read(path)
        for prefix in ('mdi-', 'fe-', 'la-', 'ion-', 'fi-', 'fa-', 'fas-', 'far-'):
            for name in re.findall(r'\b(' + prefix + r'[a-z0-9][a-z0-9-]*)\b', text):
                found[name] = found.get(name, 0) + 1
    return found


def defined_in(css_text, template):
    return set(re.findall(template, css_text))


def main():
    check_only = '--check' in sys.argv

    fa_css = read(os.path.join(ASSETS, 'css', 'font-awesome.min.css'))
    mdi_css = read(os.path.join(ASSETS, 'css', 'materialdesignicons.min.css'))
    la_css = read(os.path.join(ASSETS, 'css', 'line-awesome.min.css'))
    ion_css = read(os.path.join(ASSETS, 'css', 'ionicons.min.css'))

    # glifos disponibles: nombre -> content (unicode) de Font Awesome
    # Font Awesome 6 agrupa alias en un mismo selector:
    #   .fa-x:before,.fa-y:before{content:"\\f071"}
    # Se recorre cada regla y se asocian TODOS sus selectores al mismo glifo.
    fa_glyph = {}
    for selectors, code in re.findall(r'([^{}]+)\{content:"\\([0-9a-fA-F]{2,6})"', fa_css):
        for name in re.findall(r'\.fa-([a-z0-9-]+)::?before', selectors):
            fa_glyph.setdefault(name, code)

    mdi_have = defined_in(mdi_css, r'\.(mdi-[a-z0-9-]+)::?before')
    la_have = defined_in(la_css, r'\.(la-[a-z0-9-]+)::?before')
    ion_have = defined_in(ion_css, r'\.(ion-[a-z0-9-]+)::?before')

    used = used_icons()
    rules = []
    unresolved = {'mdi': [], 'fe': [], 'la': [], 'ion': [], 'fi': []}

    # --- MDI renombrados ----------------------------------------------------
    for name, target in sorted(MDI_RENAMED.items()):
        if name not in used or name in mdi_have:
            continue
        if target in mdi_have:
            rules.append(f'.{name}::before {{ content: "\\{glyph_of_mdi(mdi_css, target)}"; }}')
        else:
            unresolved['mdi'].append(name)

    # --- Feather como clase CSS -> glifo de Font Awesome --------------------
    fe_used = sorted(n[3:] for n in used if n.startswith('fe-') and len(n) > 3)
    for name in fe_used:
        if name in ('arrow-right',) and ('fe-' + name) in la_have:
            continue
        fa_name = FEATHER_TO_FA.get(name)
        if fa_name and fa_name in fa_glyph:
            rules.append(f'.fe-{name}::before {{ font-family: "Font Awesome 6 Free"; '
                         f'font-weight: 900; content: "\\{fa_glyph[fa_name]}"; }}')
        else:
            unresolved['fe'].append(name)

    # --- Line Awesome / Ionicons que falten ---------------------------------
    for name in sorted(n for n in used if n.startswith('la-')):
        if name not in la_have:
            alt = name.replace('-o', '') if name.endswith('-o') else None
            if alt and alt in la_have:
                rules.append(f'.{name}::before {{ content: "\\{glyph_of_la(la_css, alt)}"; }}')
            else:
                unresolved['la'].append(name)
    for name in sorted(n for n in used if n.startswith('ion-')):
        if name not in ion_have:
            unresolved['ion'].append(name)

    # --- fi-* (feather en algunas vistas) -----------------------------------
    for name in sorted(n for n in used if n.startswith('fi-')):
        # fi-<nombre> = feather en algunas vistas; se mapea igual que fe-*
        base = name[3:]
        fa_name = FEATHER_TO_FA.get(base)
        if fa_name and fa_name in fa_glyph:
            rules.append(f'.fi-{base}::before {{ font-family: "Font Awesome 6 Free"; '
                         f'font-weight: 900; content: "\\{fa_glyph[fa_name]}"; }}')
        elif name not in fa_glyph:
            unresolved['fi'].append(name)

    total_bad = sum(len(v) for v in unresolved.values())
    print(f'iconos referenciados: {len(used)}')
    for kind, names in unresolved.items():
        if names:
            print(f'  sin glifo ({kind}): {" ".join(names)}')
    print(f'alias generados: {len(rules)}')

    if check_only:
        return 1 if total_bad else 0

    header = (
        '@charset "UTF-8";\n'
        '/* ===========================================================================\n'
        '   XUI - icons-aliases.css   (GENERADO por tools/gen_icon_aliases.py)\n'
        '   ---------------------------------------------------------------------------\n'
        '   El HTML del panel usa nombres de iconos de varias generaciones. Esta hoja\n'
        '   mapea los que ya no existen con su equivalente actual, sin tocar el PHP.\n'
        '   Se regenera con:  python3 tools/gen_icon_aliases.py\n'
        '   =========================================================================== */\n'
        'i.mdi, i.fe, i.la, i.ion, i.fa, i.fas, i.far, i.fab, i.fi {\n'
        '\tfont-style: normal; line-height: 1; display: inline-block;\n'
        '\tvertical-align: -.125em; speak: never;\n'
        '}\n'
        '.fe, .fe::before, [class^="fe-"], [class*=" fe-"],\n'
        '.la, .la::before, [class^="la-"], [class*=" la-"],\n'
        '.ion, .ion::before, [class^="ion-"], [class*=" ion-"] { font-family: inherit; }\n\n'
    )
    body = '\n'.join(rules) + '\n'
    with open(OUT, 'w', encoding='utf-8') as fh:
        fh.write(header + body)
    print(f'escrito {OUT} ({len(header) + len(body)} bytes)')
    return 1 if total_bad else 0


def glyph_of_mdi(css, name):
    match = re.search(r'\.' + re.escape(name) + r'::?before\{content:"\\([0-9A-Fa-f]{4,6})"', css)
    return match.group(1) if match else 'F0000'


def glyph_of_la(css, name):
    match = re.search(r'\.' + re.escape(name) + r'::?before\{content:"\\([0-9A-Fa-f]{4,6})"', css)
    return match.group(1) if match else 'f000'


if __name__ == '__main__':
    sys.exit(main())
