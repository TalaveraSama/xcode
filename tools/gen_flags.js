#!/usr/bin/env node
/**
 * gen_flags.js - genera las banderas de pais que pinta el panel.
 *
 * El panel muestra `assets/images/countries/<cc>.png` (dos letras ISO) en las
 * tablas de ISP/GeoIP y en algunos listados. Este script rasteriza las banderas
 * del paquete npm `flag-icons` a PNG de 16x11, que es el tamaño que usa el HTML.
 *
 * Uso:
 *   node tools/gen_flags.js                 # genera en decoded/www/assets/images/countries
 *   OUT=/tmp/flags node tools/gen_flags.js
 *
 * Instala las dependencias si faltan (una sola vez):
 *   npm install --no-save @resvg/resvg-js flag-icons
 */
'use strict';

const fs = require('fs');
const path = require('path');

const ROOT = path.dirname(__dirname);
const OUT = process.env.OUT || path.join(ROOT, 'decoded', 'www', 'assets', 'images', 'countries');
const WIDTH = parseInt(process.env.WIDTH || '16', 10);

function findFlagDir() {
	const candidates = [
		path.join(ROOT, 'node_modules', 'flag-icons', 'flags', '4x3'),
		'/tmp/xui-assets/flag-icons-7.2.3/flags/4x3',
	];
	for (const dir of candidates) {
		if (fs.existsSync(dir)) return dir;
	}
	console.error('No encuentro flag-icons. Ejecuta:  npm install --no-save flag-icons @resvg/resvg-js');
	process.exit(2);
}

let Resvg;
try {
	({ Resvg } = require('@resvg/resvg-js'));
} catch (e) {
	console.error('Falta @resvg/resvg-js. Ejecuta:  npm install --no-save flag-icons @resvg/resvg-js');
	process.exit(2);
}

const src = findFlagDir();
fs.mkdirSync(OUT, { recursive: true });

let ok = 0;
const failed = [];
for (const name of fs.readdirSync(src).sort()) {
	if (!name.endsWith('.svg')) continue;
	const cc = name.replace(/\.svg$/, '').toLowerCase();
	if (!/^[a-z]{2}$/.test(cc)) continue;          // solo paises (no subdivisiones)
	try {
		const svg = fs.readFileSync(path.join(src, name), 'utf8');
		const render = new Resvg(svg, {
			fitTo: { mode: 'width', value: WIDTH },
			background: '#ffffff',
		});
		fs.writeFileSync(path.join(OUT, cc + '.png'), render.render().asPng());
		ok++;
	} catch (e) {
		failed.push(cc);
	}
}

const size = fs.readdirSync(OUT).reduce((acc, f) => acc + fs.statSync(path.join(OUT, f)).size, 0);
console.log('Banderas generadas: ' + ok + ' en ' + OUT +
	' (' + (size / 1024).toFixed(0) + ' KB)' +
	(failed.length ? '  fallos: ' + failed.join(',') : ''));
process.exit(failed.length ? 1 : 0);
