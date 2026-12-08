/* ===========================================================================
   XUI - app.min.js
   ---------------------------------------------------------------------------
   Utilidades de interfaz del panel. Solo depende de jQuery (que el panel carga
   siempre). Cubre: menu lateral movil, submenus, resaltado de la entrada
   activa, buscador de tablas, notificaciones, selector de tema, formateo de
   bytes/tiempos y pequeñas ayudas que usan las vistas.

   Se carga en TODAS las paginas, antes de las librerias de cada vista.
   =========================================================================== */
(function (window, document) {
	'use strict';

	var XUI = window.XUI = window.XUI || {};
	XUI.version = '1.0.0';

	/* ------------------------------------------------------------------
	   Menu lateral
	   ------------------------------------------------------------------ */
	function qsa(sel, ctx) {
		return Array.prototype.slice.call((ctx || document).querySelectorAll(sel));
	}

	/* Engancha un listener una sola vez por elemento y tipo. init() puede
	   llamarse varias veces (vistas cargadas por AJAX) sin duplicar manejadores. */
	// type admite espacio de nombres ("click.navSubmenu"): el marcador guarda el
	// tipo completo, de modo que dos manejadores distintos del mismo tipo sobre el
	// mismo elemento no se pisan, pero una re-llamada a init() si queda ignorada.
	function bind(el, type, handler) {
		if (!el || !el.dataset) return;
		var base = type.split('.')[0];
		// data-xui-bound-click-navsubmenu: setAttribute para evitar las reglas de
		// conversion de dataset (mayusculas y guiones mezclados no son validas ahi).
		var attr = 'data-xui-bound-' + type.replace(/\./g, '-').toLowerCase();
		if (el.getAttribute(attr)) return;
		el.setAttribute(attr, '1');
		el.addEventListener(base, handler);
	}

	function initSidebar() {
		var body = document.body;

		qsa('[data-toggle="sidebar"], .button-menu-mobile, .navbar-toggle').forEach(function (btn) {
			bind(btn, 'click.sidebarToggle', function (e) {
				e.preventDefault();
				body.classList.toggle('sidebar-enable');
			});
		});

		// cerrar el menu movil al cambiar de pagina (navegacion normal)
		qsa('.navigation-menu a').forEach(function (a) {
			bind(a, 'click.navClose', function () { body.classList.remove('sidebar-enable'); });
		});

		// cerrar al pulsar fuera (movil)
		bind(document, 'click.outside', function (e) {
			if (!body.classList.contains('sidebar-enable')) return;
			if (e.target.closest('.left-side-menu') || e.target.closest('.button-menu-mobile')) return;
			body.classList.remove('sidebar-enable');
		});

		// menu horizontal del panel: .navigation-menu > li.has-submenu
		qsa('.navigation-menu li.has-submenu > a').forEach(function (link) {
			bind(link, 'click.navSubmenu', function (e) {
				var href = link.getAttribute('href') || '';
				var desktop = window.innerWidth > 991;
				if (desktop && href && href !== '#') return;   // en escritorio el hover basta
				e.preventDefault();
				var li = link.parentElement;
				var wasOpen = li.classList.contains('open');
				if (link.parentElement.parentElement) {
					Array.prototype.slice.call(link.parentElement.parentElement.children).forEach(function (sib) {
						if (sib !== li && sib.classList && sib.classList.contains('has-submenu')) sib.classList.remove('open');
					});
				}
				li.classList.toggle('open', !wasOpen);
			});
		});

		// submenus del dump: <li class="has-submenu"><a href="#">..</a><ul class="submenu">
		qsa('.sidebar-menu li.has-submenu > a').forEach(function (link) {
			bind(link, 'click.sideSubmenu', function (e) {
				var href = link.getAttribute('href') || '';
				if (href && href !== '#' && href !== '') return; // es un enlace real
				e.preventDefault();
				var li = link.parentElement;
				var wasOpen = li.classList.contains('open');
				// acordeon: cerrar los hermanos abiertos del mismo nivel
				if (li.parentElement) {
					Array.prototype.slice.call(li.parentElement.children).forEach(function (sib) {
						if (sib !== li && sib.classList && sib.classList.contains('has-submenu')) sib.classList.remove('open');
					});
				}
				li.classList.toggle('open', !wasOpen);
			});
		});

		// submenus del topnav en pantallas tactiles
		qsa('.topnav-menu li.has-submenu > a').forEach(function (link) {
			bind(link, 'click.topSubmenu', function (e) {
				if (window.innerWidth > 991) return; // en escritorio basta el hover
				var href = link.getAttribute('href') || '';
				if (href && href !== '#') return;
				e.preventDefault();
				link.parentElement.classList.toggle('opens');
			});
		});

		// submenus: el HTML usa href="#id" o data-target
		qsa('.sidebar-menu a[href^="#"], .sidebar-menu [data-toggle="collapse"]').forEach(function (link) {
			var target = link.getAttribute('href') || link.getAttribute('data-target') || '';
			if (target.length < 2 || target === '#') return;
			var panel = document.querySelector(target);
			if (!panel) return;
			bind(link, 'click.anchorSubmenu', function (e) {
				e.preventDefault();
				var open = panel.classList.toggle('show');
				link.setAttribute('aria-expanded', open ? 'true' : 'false');
				var arrow = link.querySelector('.menu-arrow');
				if (arrow) arrow.setAttribute('aria-expanded', open ? 'true' : 'false');
			});
		});

		// entrada activa del menu horizontal
		var hereNav = (location.pathname.split('/').pop() || 'index').replace(/\.php$/, '');
		qsa('.navigation-menu a').forEach(function (a) {
			var href = (a.getAttribute('href') || '').split('?')[0].replace(/^\.?\//, '').replace(/\.php$/, '');
			if (!href || href === '#') return;
			if (href !== hereNav) return;
			a.classList.add('active');
			var li = a.closest('li');
			for (var depth = 0; li && depth < 3; depth++) {
				li.classList.add('active');
				li = li.parentElement && li.parentElement.closest('li');
			}
		});

		// entrada activa segun la URL actual
		var here = (location.pathname.split('/').pop() || 'index.php').replace(/\.php$/, '');
		qsa('.sidebar-menu a').forEach(function (a) {
			var href = (a.getAttribute('href') || '').split('?')[0].split('/').pop().replace(/\.php$/, '');
			if (!href || href === '#' || href !== here) return;
			a.classList.add('active');
			var li = a.closest('li');
			if (li) li.classList.add('active');
			var sub = a.closest('ul');
			var parentLi = a.closest('li.has-submenu');
			if (parentLi) parentLi.classList.add('open');
			else if (sub && sub.parentElement && sub.parentElement.tagName === 'LI') sub.classList.add('show');
		});
	}

	/* ------------------------------------------------------------------
	   Buscador de tablas:  <input data-table-filter="#tabla">
	   ------------------------------------------------------------------ */
	function initTableFilter() {
		qsa('input[data-table-filter]').forEach(function (input) {
			bind(input, 'input.tableFilter', function () {
				var table = document.querySelector(input.getAttribute('data-table-filter'));
				if (!table) return;
				var term = input.value.toLowerCase();
				qsa('tbody tr', table).forEach(function (tr) {
					tr.style.display = tr.textContent.toLowerCase().indexOf(term) === -1 ? 'none' : '';
				});
			});
		});
	}

	/* ------------------------------------------------------------------
	   Notificaciones.  Usa jquery-toast si esta, si no un toast propio.
	   ------------------------------------------------------------------ */
	XUI.toast = function (message, type, timeout) {
		type = type || 'info';
		timeout = timeout || 3600;
		// jQuery.toast solo si es el plugin real (el puente de abajo lo marca)
		if (window.jQuery && window.jQuery.toast && !window.jQuery.toast.__xuiBridge) {
			window.jQuery.toast({
				heading: type === 'error' ? 'Error' : (type === 'success' ? 'Listo' : 'Aviso'),
				text: message,
				position: 'top-right',
				loaderBg: getComputedStyle(document.documentElement).getPropertyValue('--xui-brand').trim() || '#ff5c8a',
				hideAfter: timeout,
				icon: type,
				stack: 3
			});
			return;
		}
		var box = document.getElementById('xui-toast-box');
		if (!box) {
			box = document.createElement('div');
			box.id = 'xui-toast-box';
			box.style.cssText = 'position:fixed;top:16px;right:16px;z-index:3000;display:flex;flex-direction:column;gap:8px;pointer-events:none';
			document.body.appendChild(box);
		}
		var colors = { error: '#dc2626', success: '#0e9f6e', warning: '#d97706', info: '#2563eb' };
		var item = document.createElement('div');
		item.style.cssText = 'background:#fff;color:#2b3440;border-left:4px solid ' + (colors[type] || colors.info) +
			';box-shadow:0 10px 30px rgba(0,0,0,.18);padding:10px 14px;border-radius:7px;' +
			'font:600 13px/1.45 Nunito,system-ui,sans-serif;max-width:340px;pointer-events:auto';
		item.textContent = message;
		box.appendChild(item);
		setTimeout(function () { if (item.parentNode) item.parentNode.removeChild(item); }, timeout);
	};
	XUI.notify = XUI.toast;

	/* ------------------------------------------------------------------
	   Tema claro / oscuro (persistente en cookie)
	   ------------------------------------------------------------------ */
	XUI.toggleTheme = function () {
		var dark = document.body.classList.toggle('dark');
		try { document.cookie = 'theme=' + (dark ? 1 : 0) + ';path=/;max-age=31536000;samesite=lax'; } catch (e) {}
		return dark;
	};
	(function applyTheme() {
		try {
			var m = document.cookie.match(/(?:^|;\s*)theme=(\d)/);
			if (m && m[1] === '1') document.body.classList.add('dark');
		} catch (e) {}
		document.addEventListener('DOMContentLoaded', function () {
			try {
				var m = document.cookie.match(/(?:^|;\s*)theme=(\d)/);
				if (m && m[1] === '1') document.body.classList.add('dark');
			} catch (e) {}
		});
	})();

	/* ------------------------------------------------------------------
	   Formateadores que usan las vistas
	   ------------------------------------------------------------------ */
	XUI.bytes = function (bytes) {
		bytes = Number(bytes) || 0;
		var units = ['B', 'KB', 'MB', 'GB', 'TB', 'PB'], i = 0;
		while (bytes >= 1024 && i < units.length - 1) { bytes /= 1024; i++; }
		return (i === 0 ? bytes.toFixed(0) : bytes.toFixed(2)) + ' ' + units[i];
	};
	XUI.bitrate = function (bits) {
		bits = Number(bits) || 0;
		if (bits >= 1000000) return (bits / 1000000).toFixed(2) + ' Mbps';
		if (bits >= 1000) return (bits / 1000).toFixed(0) + ' Kbps';
		return bits + ' bps';
	};
	XUI.uptime = function (seconds) {
		seconds = Math.max(0, Number(seconds) || 0);
		var d = Math.floor(seconds / 86400),
			h = Math.floor(seconds % 86400 / 3600),
			m = Math.floor(seconds % 3600 / 60);
		return (d ? d + 'd ' : '') + (h || d ? h + 'h ' : '') + m + 'm';
	};
	XUI.date = function (value, fmt) {
		if (!value) return '-';
		var d = (value instanceof Date) ? value : new Date(String(value).replace(' ', 'T'));
		if (isNaN(d.getTime())) return String(value);
		var pad = function (n) { return (n < 10 ? '0' : '') + n; };
		return (fmt || 'Y-m-d H:i')
			.replace('Y', d.getFullYear()).replace('m', pad(d.getMonth() + 1))
			.replace('d', pad(d.getDate())).replace('H', pad(d.getHours()))
			.replace('i', pad(d.getMinutes())).replace('s', pad(d.getSeconds()));
	};
	XUI.copy = function (text) {
		var done = function () { XUI.toast('Copiado al portapapeles', 'success', 1800); };
		if (navigator.clipboard && navigator.clipboard.writeText) {
			navigator.clipboard.writeText(text).then(done, function () { XUI.toast('No se pudo copiar', 'error'); });
		} else {
			var ta = document.createElement('textarea');
			ta.value = text; document.body.appendChild(ta); ta.select();
			try { document.execCommand('copy'); done(); } catch (e) { XUI.toast('No se pudo copiar', 'error'); }
			document.body.removeChild(ta);
		}
	};

	/* ------------------------------------------------------------------
	   Adaptadores: si una libreria no cargo, el panel no debe romperse.
	   ------------------------------------------------------------------ */
	if (window.jQuery) {
		var $ = window.jQuery;
		if (!$.fn.select2) { $.fn.select2 = function () { return this; }; }
		if (!$.fn.dataTable && !$.fn.DataTable) {
			$.fn.DataTable = function () { return { destroy: function () {}, draw: function () {}, rows: function () { return { data: function () { return []; } }; } }; };
			$.fn.dataTable = $.fn.DataTable;
		}
		if (!$.fn.datepicker) {
			$.fn.datepicker = function () {
				return this.each(function () { if (this.tagName === 'INPUT' && !this.type.match(/date|time/)) this.type = 'date'; });
			};
		}
		if (!$.fn.daterangepicker) { $.fn.daterangepicker = function () { return this; }; }
		if (!$.fn.magnificPopup) { $.fn.magnificPopup = function () { return this; }; }
		if (!$.fn.tooltip) { $.fn.tooltip = function () { return this; }; }
		if (!$.fn.popover) { $.fn.popover = function () { return this; }; }
		if (!$.fn.modal) { $.fn.modal = function (action) {
			return this.each(function () { this.style.display = action === 'show' ? 'block' : 'none'; });
		}; }
		if (!$.fn.confirm) {
			$.fn.confirm = function (message, onYes) {
				if (window.confirm(message || '¿Confirmar la accion?')) { if (typeof onYes === 'function') onYes.call(this); }
				return this;
			};
		}
		// jBox 1.x se invoca como constructor: new jBox("Confirm", {...}).open()
		// Si la libreria no cargo, se ofrece un sustituto con la misma API.
		if (!window.jBox) {
			window.jBox = function (type, opts) {
				opts = opts || {};
				return {
					open: function () {
						if (type === 'Confirm' || opts.confirm) {
							if (window.confirm(opts.content || 'Confirmar la accion?')) {
								if (typeof opts.confirm === 'function') opts.confirm.call(this);
							} else if (typeof opts.cancel === 'function') opts.cancel.call(this);
						} else if (opts.content) {
							XUI.toast(String(opts.content).replace(/<[^>]*>/g, '').slice(0, 240));
						}
						return this;
					},
					close: function () { return this; },
					destroy: function () { return this; }
				};
			};
			window.jBox.plugin = function () {};
			$.fn.jBox = function (type, opts) { return window.jBox(type, $.extend({}, opts, { attach: this })); };
		}
		if (!$.number) { $.number = function (n, d) { return Number(n).toFixed(d == null ? 0 : d); }; }
		// El panel usa $.toast("texto") con un unico argumento; jquery-toast
		// espera un objeto de opciones. Este puente admite ambas formas.
		var toastOriginal = $.toast;
		$.toast = function (options) {
			if (typeof options === 'string') {
				if (toastOriginal) {
					return toastOriginal.call($, { heading: 'Aviso', text: options, position: 'top-right', hideAfter: 3500, icon: 'info' });
				}
				XUI.toast(options);
				return;
			}
			if (toastOriginal) return toastOriginal.call($, options);
			XUI.toast((options && (options.text || options.heading)) || '');
		};
		$.toast.__xuiBridge = !toastOriginal;
		if (!$.fn.serializeJSON) {
			$.fn.serializeJSON = function () {
				var out = {};
				this.serializeArray().forEach(function (f) { out[f.name] = f.value; });
				return out;
			};
		}
		// tooltips de Bootstrap activados por data-toggle
		$(function () {
			if ($.fn.tooltip && $.fn.tooltip.Constructor && $.fn.tooltip.Constructor.VERSION) {
				$('[data-toggle="tooltip"]').tooltip();
			}
			$('[data-toggle="popover"]').popover && $('[data-toggle="popover"]').popover();
			// confirmaciones: <a data-confirm="texto">
			$(document).on('click', '[data-confirm]', function (e) {
				if (!window.confirm(this.getAttribute('data-confirm'))) { e.preventDefault(); e.stopImmediatePropagation(); }
			});
		});
	}

	/* ------------------------------------------------------------------
	   Indicador de carga en formularios largos
	   ------------------------------------------------------------------ */
	function initSubmitState() {
		qsa('form[data-loading]').forEach(function (form) {
			bind(form, 'submit.ajaxForm', function () {
				var btn = form.querySelector('[type="submit"]');
				if (!btn) return;
				btn.disabled = true;
				btn.dataset.originalText = btn.innerHTML;
				btn.innerHTML = '<span class="spinner-border spinner-border-sm mr-1"></span>Procesando...';
			});
		});
	}

	/* ------------------------------------------------------------------
	   Efecto "waves" que el panel pone en casi todos los botones
	   ------------------------------------------------------------------ */
	function initWaves() {
		bind(document, 'click.toastOutside', function (e) {
			var el = e.target.closest('.waves-effect');
			if (!el) return;
			var rect = el.getBoundingClientRect();
			var size = Math.max(rect.width, rect.height);
			var ripple = document.createElement('span');
			ripple.className = 'waves-ripple';
			ripple.style.cssText = 'width:' + size + 'px;height:' + size + 'px;left:' +
				(e.clientX - rect.left - size / 2) + 'px;top:' + (e.clientY - rect.top - size / 2) + 'px';
			el.appendChild(ripple);
			setTimeout(function () { if (ripple.parentNode) ripple.parentNode.removeChild(ripple); }, 650);
		});
	}

	/* ------------------------------------------------------------------
	   Volver arriba
	   ------------------------------------------------------------------ */
	function initScrollTop() {
		var btn = document.querySelector('.scrollToTop');
		if (!btn) return;
		var toggle = function () {
			btn.classList.toggle('is-visible', window.scrollY > 300);
		};
		if (!window.__xuiScrollTop) {
			window.__xuiScrollTop = 1;
			window.addEventListener('scroll', toggle, { passive: true });
		}
		bind(btn, 'click.scrollTop', function () { window.scrollTo({ top: 0, behavior: 'smooth' }); });
		toggle();
	}

	/* init() es idempotente: varias vistas del panel lo llaman al cargar su
	   contenido por AJAX y no deben duplicar los listeners de document. */
	var initialized = false;
	XUI.init = function (force) {
		if (initialized && !force) return XUI;
		initialized = true;
		initSidebar();
		initTableFilter();
		initSubmitState();
		initWaves();
		initScrollTop();
		return XUI;
	};
	if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', XUI.init);
	else XUI.init();

})(window, document);
