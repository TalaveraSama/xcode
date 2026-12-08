/* ===========================================================================
   XUI - listings.js
   ---------------------------------------------------------------------------
   Comportamiento de las paginas publicas de listas (canales, VOD, series) y del
   reproductor: buscador en vivo, filtros por categoria, paginacion en cliente,
   carga diferida de caratulas y apertura del reproductor en un modal.

   Solo depende de jQuery; cada funcion comprueba que el elemento exista para
   poder cargarse en cualquier pagina sin errores.
   =========================================================================== */
(function (window, document, $) {
	'use strict';

	var XUI = window.XUI = window.XUI || {};

	/* ------------------------------------------------------------------
	   Buscador + filtro de categoria + paginacion en cliente
	   ------------------------------------------------------------------ */
	function initListing(root) {
		var grid = root.querySelector('[data-listing]');
		if (!grid) return;
		var items = Array.prototype.slice.call(grid.children);
		var search = root.querySelector('[data-listing-search]');
		var chips = Array.prototype.slice.call(root.querySelectorAll('[data-listing-category]'));
		var pager = root.querySelector('[data-listing-pager]');
		var empty = root.querySelector('[data-listing-empty]');
		var perPage = parseInt(root.getAttribute('data-per-page') || '60', 10);
		var state = { term: '', category: 'all', page: 1 };

		function apply() {
			var term = state.term.toLowerCase();
			var visible = items.filter(function (el) {
				var text = (el.getAttribute('data-name') || el.textContent || '').toLowerCase();
				var cat = el.getAttribute('data-category') || 'all';
				var okTerm = !term || text.indexOf(term) !== -1;
				var okCat = state.category === 'all' || cat === state.category;
				return okTerm && okCat;
			});
			items.forEach(function (el) { el.style.display = 'none'; });
			var pages = Math.max(1, Math.ceil(visible.length / perPage));
			if (state.page > pages) state.page = pages;
			var from = (state.page - 1) * perPage;
			visible.slice(from, from + perPage).forEach(function (el) { el.style.display = ''; });
			if (empty) empty.style.display = visible.length ? 'none' : '';
			renderPager(pager, state.page, pages, function (p) { state.page = p; apply(); });
		}

		if (search) {
			var t = null;
			search.addEventListener('input', function () {
				clearTimeout(t);
				t = setTimeout(function () { state.term = search.value; state.page = 1; apply(); }, 160);
			});
		}
		chips.forEach(function (chip) {
			chip.addEventListener('click', function (e) {
				e.preventDefault();
				chips.forEach(function (c) { c.classList.remove('active'); });
				chip.classList.add('active');
				state.category = chip.getAttribute('data-listing-category');
				state.page = 1;
				apply();
			});
		});
		apply();
	}

	function renderPager(host, page, pages, onGo) {
		if (!host) return;
		host.innerHTML = '';
		if (pages <= 1) return;
		var mk = function (label, target, disabled, current) {
			var b = document.createElement('button');
			b.type = 'button';
			b.className = 'btn btn-sm ' + (current ? 'btn-primary' : 'btn-light') + ' mx-1';
			b.textContent = label;
			if (disabled) b.disabled = true;
			if (!disabled && !current) b.addEventListener('click', function () { onGo(target); });
			host.appendChild(b);
		};
		mk('‹', page - 1, page === 1, false);
		var start = Math.max(1, page - 2), end = Math.min(pages, start + 4);
		for (var i = start; i <= end; i++) mk(String(i), i, false, i === page);
		mk('›', page + 1, page === pages, false);
	}

	/* ------------------------------------------------------------------
	   Reproductor en modal:  <a data-play="url" data-title="...">
	   ------------------------------------------------------------------ */
	function initPlayer(root) {
		var modal = document.getElementById('xui-player-modal');
		if (!modal) {
			modal = document.createElement('div');
			modal.id = 'xui-player-modal';
			modal.className = 'modal fade';
			modal.innerHTML =
				'<div class="modal-dialog modal-lg modal-dialog-centered">' +
				'  <div class="modal-content">' +
				'    <div class="modal-header"><h5 class="modal-title">Reproductor</h5>' +
				'      <button type="button" class="close" data-dismiss="modal">&times;</button></div>' +
				'    <div class="modal-body p-0"><div class="player-wrap" style="aspect-ratio:16/9">' +
				'      <video id="xui-player-video" controls playsinline style="width:100%;height:100%;background:#000"></video>' +
				'    </div></div>' +
				'  </div></div>';
			document.body.appendChild(modal);
		}
		var video = modal.querySelector('video');
		modal.querySelectorAll('[data-dismiss="modal"]').forEach(function (b) {
			b.addEventListener('click', function () { close(); });
		});
		modal.addEventListener('click', function (e) { if (e.target === modal) close(); });

		function open(url, title) {
			modal.querySelector('.modal-title').textContent = title || 'Reproductor';
			video.src = url;
			modal.classList.add('show');
			modal.style.display = 'block';
			document.body.classList.add('modal-open');
			video.play().catch(function () { /* autoplay bloqueado: el usuario pulsa play */ });
		}
		function close() {
			video.pause();
			video.removeAttribute('src');
			video.load();
			modal.classList.remove('show');
			modal.style.display = 'none';
			document.body.classList.remove('modal-open');
		}
		XUI.openPlayer = open;

		document.addEventListener('click', function (e) {
			var trigger = e.target.closest('[data-play]');
			if (!trigger) return;
			e.preventDefault();
			open(trigger.getAttribute('data-play'), trigger.getAttribute('data-title'));
		});
	}

	/* ------------------------------------------------------------------
	   Utilidades de listas
	   ------------------------------------------------------------------ */
	function initExtras(root) {
		// contador de resultados
		root.querySelectorAll('[data-listing-count]').forEach(function (el) {
			var grid = root.querySelector('[data-listing]');
			if (grid) el.textContent = String(grid.children.length);
		});
		// copiar URL publica
		root.addEventListener('click', function (e) {
			var btn = e.target.closest('[data-copy]');
			if (!btn) return;
			e.preventDefault();
			var text = btn.getAttribute('data-copy') || location.href;
			if (XUI.copy) XUI.copy(text);
		});
		// reconectar stream (si expira el token)
		root.addEventListener('error', function (e) {
			var media = e.target;
			if (!media || media.tagName !== 'VIDEO') return;
			if (media.dataset.retried) return;
			media.dataset.retried = '1';
			setTimeout(function () { media.load(); }, 2500);
		}, true);
	}

	function boot() {
		Array.prototype.slice.call(document.querySelectorAll('[data-listing-root]')).forEach(function (root) {
			initListing(root);
			initExtras(root);
		});
		initPlayer(document);
	}

	// Expuesto para poder reinicializar listas creadas por AJAX o en pruebas.
	XUI.initListings = boot;

	if ($) { $(boot); } else if (document.readyState === 'loading') { document.addEventListener('DOMContentLoaded', boot); } else { boot(); }

})(window, document, window.jQuery);
