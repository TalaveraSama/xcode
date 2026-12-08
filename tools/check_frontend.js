#!/usr/bin/env node
/**
 * check_frontend.js - prueba de humo del front-end del panel sin navegador.
 *
 * Monta un DOM (jsdom) con Bootstrap + jQuery + el tema propio y las paginas de
 * prueba, ejecuta app.min.js / listings.min.js y comprueba:
 *   - que no hay errores de JavaScript
 *   - que los plugins que el PHP del panel usa existen ($.toast, $.fn.jBox,
 *     $.fn.DataTable, $.fn.select2, $.fn.datepicker, $.fn.tooltip...)
 *   - que los manejadores del menu lateral, submenus y waves funcionan
 *   - que las utilidades (XUI.bytes, XUI.uptime, XUI.date) devuelven lo esperado
 *
 * Uso:
 *   node tools/check_frontend.js
 *   node tools/check_frontend.js --page installer/preview/panel.html
 *
 * Requiere jsdom:  npm install --no-save jsdom   (solo para esta comprobacion)
 */
'use strict';

const fs = require('fs');
const path = require('path');

let JSDOM;
try {
	({ JSDOM } = require('jsdom'));
} catch (e) {
	console.error('Falta jsdom. Instalalo con:  npm install --no-save jsdom');
	process.exit(2);
}

const ROOT = path.dirname(__dirname);   // tools/ -> raiz del repositorio
const ASSETS = path.join(ROOT, 'decoded', 'www', 'assets');

function read(rel) {
	const full = path.join(ASSETS, rel);
	if (!fs.existsSync(full)) return null;
	return fs.readFileSync(full, 'utf8');
}

const args = process.argv.slice(2);
const pageIdx = args.indexOf('--page');
const pagePath = pageIdx >= 0 ? path.resolve(args[pageIdx + 1]) : path.join(ROOT, 'installer', 'preview', 'panel.html');

const html = fs.readFileSync(pagePath, 'utf8');
const dom = new JSDOM(html, {
	runScripts: 'outside-only',
	pretendToBeVisual: true,
	url: 'http://localhost/admin/',
});
const { window } = dom;

// localStorage/cookie minimos que algunas librerias esperan
window.matchMedia = window.matchMedia || (() => ({ matches: false, addListener() {}, removeListener() {}, addEventListener() {}, removeEventListener() {} }));

const errors = [];
window.addEventListener('error', (e) => errors.push('window.error: ' + (e.message || e)));
window.onerror = (msg) => errors.push('onerror: ' + msg);

const scripts = [
	'js/jquery.min.js',
	'js/bootstrap.min.js',
	'js/app.min.js',
	'js/listings.min.js',
];

let loaded = [];
for (const rel of scripts) {
	const code = read(rel);
	if (code === null) {
		errors.push('falta ' + rel);
		continue;
	}
	try {
		window.eval(code);
		loaded.push(rel);
	} catch (e) {
		errors.push('excepcion al cargar ' + rel + ': ' + e.message);
	}
}

// jsdom no dispara DOMContentLoaded despues de eval: hay que provocar el
// ready de jQuery, que es donde listings.js monta reproductor y paginacion.
// jQuery lo difiere con setTimeout, asi que la espera va en main().
try {
	window.document.dispatchEvent(new window.Event('DOMContentLoaded', { bubbles: true }));
	if (window.jQuery && window.jQuery.ready) window.jQuery.ready();
} catch (e) { /* irrelevante */ }

const $ = window.jQuery;
const results = [];
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
/* ------------------------------------------------------------------ salida */
async function main() {
	await sleep(80); // deja correr el ready de jQuery
function check(name, condition, extra) {
	results.push({ name, ok: !!condition, extra: extra || '' });
}

check('jQuery cargado', !!$, $ ? $.fn.jquery : 'no');
check('Bootstrap cargado', !!(window.bootstrap || ($ && $.fn.modal)), window.bootstrap ? 'bootstrap 5 global' : 'plugin modal');
check('XUI definido', !!window.XUI);
check('XUI.bytes', window.XUI && window.XUI.bytes(1536) === '1.50 KB', window.XUI && window.XUI.bytes(1536));
check('XUI.uptime', window.XUI && window.XUI.uptime(93784).includes('1d'), window.XUI && window.XUI.uptime(93784));
check('XUI.date', window.XUI && /^\d{4}-\d{2}-\d{2}/.test(window.XUI.date('2026-12-08 10:30:00')), window.XUI && window.XUI.date('2026-12-08 10:30:00'));
check('XUI.toast', typeof (window.XUI && window.XUI.toast) === 'function');

// plugins que invoca el PHP del panel
const plugins = ['toast', 'jBox', 'DataTable', 'dataTable', 'select2', 'datepicker',
	'daterangepicker', 'tooltip', 'popover', 'modal', 'magnificPopup', 'serializeJSON', 'confirm'];
for (const p of plugins) {
	check('$.fn.' + p, $ && typeof $.fn[p] === 'function');
}
check('$.number', $ && typeof $.number === 'function', $ && $.number ? $.number(1234.567, 1) : '');
check('window.jBox constructor', typeof window.jBox === 'function');

// menu horizontal real: .navigation-menu > li.has-submenu (y el lateral clasico)
try {
	const host = window.document.querySelector('.navigation-menu') ||
		window.document.querySelector('.sidebar-menu ul') || window.document.body;
	const li = window.document.createElement('li');
	li.className = 'has-submenu';
	li.innerHTML = '<a href="#">Prueba</a><ul class="submenu"><li><a href="#">Hijo</a></li></ul>';
	host.appendChild(li);
	window.XUI.init(true);   // engancha el listener del li recien creado
	await sleep(0);
	const link = li.querySelector('a');
	link.dispatchEvent(new window.MouseEvent('click', { bubbles: true, cancelable: true }));
	const opened = li.classList.contains('open');
	link.dispatchEvent(new window.MouseEvent('click', { bubbles: true, cancelable: true }));
	const closedAgain = !li.classList.contains('open');
	check('submenu se abre y cierra', opened && closedAgain,
		'opened=' + opened + ' closedAgain=' + closedAgain +
		' contenedor=' + host.className);
} catch (e) {
	check('submenu se abre y cierra', false, e.message);
}

// boton de menu movil
try {
	const btn = window.document.querySelector('.navbar-toggle, [data-toggle="sidebar"], .button-menu-mobile');
	if (btn) {
		// XUI.init() puede haberse llamado varias veces en las pruebas: se
		// comprueba que el estado CAMBIA, no un valor absoluto.
		const before = window.document.body.classList.contains('sidebar-enable');
		btn.dispatchEvent(new window.MouseEvent('click', { bubbles: true, cancelable: true }));
		const after = window.document.body.classList.contains('sidebar-enable');
		check('menu movil (sidebar-enable)', after !== before,
			'before=' + before + ' after=' + after);
		btn.dispatchEvent(new window.MouseEvent('click', { bubbles: true, cancelable: true }));
	} else {
		check('menu movil (sidebar-enable)', false, 'no hay boton');
	}
} catch (e) {
	check('menu movil (sidebar-enable)', false, e.message);
}

// buscador de tablas con data-table-filter
try {
	const table = window.document.createElement('table');
	table.id = 'demo-table';
	table.innerHTML = '<tbody><tr><td>alfa</td></tr><tr><td>beta</td></tr></tbody>';
	window.document.body.appendChild(table);
	const input = window.document.createElement('input');
	input.setAttribute('data-table-filter', '#demo-table');
	window.document.body.appendChild(input);
	// el listener se engancha en XUI.init
	window.XUI.init(true);
	input.value = 'beta';
	input.dispatchEvent(new window.Event('input', { bubbles: true }));
	const rows = table.querySelectorAll('tbody tr');
	check('filtro de tabla', rows[0].style.display === 'none' && rows[1].style.display !== 'none');
} catch (e) {
	check('filtro de tabla', false, e.message);
}

// $.toast("texto") (forma que usa el PHP) y $.toast({...})
try {
	$.toast('Prueba de aviso');
	check('$.toast("texto") no lanza', true);
} catch (e) {
	check('$.toast("texto") no lanza', false, e.message);
}

// new jBox("Confirm").open() ejecuta el callback al aceptar
try {
	let called = false;
	window.confirm = () => true;
	const box = new window.jBox('Confirm', { content: 'Seguro?', confirm: () => { called = true; } });
	box.open();
	check('jBox Confirm ejecuta confirm()', called);
} catch (e) {
	check('jBox Confirm ejecuta confirm()', false, e.message);
}

// utilidades de listas
check('XUI.openPlayer', typeof (window.XUI && window.XUI.openPlayer) === 'function');
try {
	const root = window.document.createElement('div');
	root.setAttribute('data-listing-root', '');
	root.setAttribute('data-per-page', '1');
	root.innerHTML = '<div data-listing>' +
		'<div data-name="Canal Alfa" data-category="a">1</div>' +
		'<div data-name="Canal Beta" data-category="b">2</div>' +
		'</div><div data-listing-pager></div>';
	window.document.body.appendChild(root);
	// listings.js se engancha en jQuery.ready (ya ejecutado): se vuelve a lanzar
	// el arranque a mano para que tome el root recien creado.
	window.XUI.initListings();
	await sleep(10);
	const items = Array.from(root.querySelectorAll('[data-listing] > div'));
	const visible = items.filter((d) => d.style.display !== 'none');
	check('paginacion de listas (1 por pagina)', visible.length === 1,
		'visibles=' + visible.length + '/' + items.length +
		' estilos=' + items.map((d) => JSON.stringify(d.style.display)).join(','));
} catch (e) {
	check('paginacion de listas (1 por pagina)', false, e.message);
}


const failed = results.filter((r) => !r.ok);
console.log('\nPrueba de front-end: ' + path.relative(ROOT, pagePath));
console.log('Scripts cargados: ' + loaded.join(', '));
console.log('');
for (const r of results) {
	console.log((r.ok ? '  ok  ' : '  FALLO  ') + r.name + (r.ok ? '' : '   [' + r.extra + ']'));
}
if (errors.length) {
	console.log('\nErrores de JavaScript (' + errors.length + '):');
	for (const e of errors) console.log('  - ' + e);
}
console.log('\nResultado: ' + (results.length - failed.length) + '/' + results.length + ' comprobaciones, ' +
	errors.length + ' errores de JS');

process.exit(failed.length === 0 && errors.length === 0 ? 0 : 1);
}

main();
