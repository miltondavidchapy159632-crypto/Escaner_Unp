/**
 * Sistema de Control TI — panel.js (pantalla única)
 * ----------------------------------------------------------------------------
 * Una sola pantalla con secciones: según el rol del usuario se muestran u
 * ocultan secciones y acciones. La navegación usa el parámetro `seccion`
 * (`panel.html?seccion=equipos`) y actualiza la URL sin recargar la página.
 * Cada módulo registra un refresco por sección con TI.panel.onShow().
 * ----------------------------------------------------------------------------
 */

(function (window) {
  'use strict';

  const TI = window.TI;
  const sesion = TI.auth.get();
  if (!sesion) return;

  const esAdmin = TI.auth.isAdmin();

  const TITULOS = {
    dashboard: 'Panel de control',
    equipos: 'Inventario de equipos',
    asignaciones: 'Asignación de equipos',
    mantenimiento: 'Mantenimiento técnico',
    escaner: 'Escáner de equipos',
    usuarios: 'Gestión de usuarios',
  };

  // Secciones exclusivas del administrador; el técnico ni las ve ni puede
  // forzarlas desde la URL.
  const SOLO_ADMIN = ['asignaciones', 'usuarios'];

  // Parámetros propios de una sección; se limpian al navegar por el menú.
  const PARAMETROS_SECCION = ['codigo', 'equipo'];

  const handlers = {};

  function params() {
    return new URLSearchParams(window.location.search);
  }

  function seccionValida(seccion) {
    if (SOLO_ADMIN.includes(seccion) && !esAdmin) return false;
    return Object.prototype.hasOwnProperty.call(TITULOS, seccion);
  }

  function seccionActual() {
    const pedida = params().get('seccion') || 'dashboard';
    return seccionValida(pedida) ? pedida : 'dashboard';
  }

  function mostrar(seccion, redibujar) {
    const activa = seccionValida(seccion) ? seccion : 'dashboard';

    document.querySelectorAll('[data-seccion]').forEach((el) => {
      el.classList.toggle('d-none', el.dataset.seccion !== activa);
    });

    document.querySelectorAll('[data-nav-seccion]').forEach((el) => {
      const activo = el.dataset.navSeccion === activa;
      el.classList.toggle('active', activo);
      if (activo) {
        el.setAttribute('aria-current', 'page');
      } else {
        el.removeAttribute('aria-current');
      }
    });

    document.getElementById('tituloSeccion').textContent = TITULOS[activa];

    const offcanvasEl = document.getElementById('sidebarMobile');
    const offcanvas = bootstrap.Offcanvas.getInstance(offcanvasEl);
    if (offcanvas) offcanvas.hide();

    // Al salir del escáner se apaga la cámara y la detección.
    if (activa !== 'escaner' && TI.escaner && typeof TI.escaner.detener === 'function') {
      TI.escaner.detener();
    }

    if (redibujar !== false) {
      window.scrollTo({ top: 0 });
    }

    if (typeof handlers[activa] === 'function') {
      handlers[activa](params());
    }
  }

  function registrar(seccion, fn) {
    handlers[seccion] = fn;
  }

  // Navegación del menú: mantiene la URL sincronizada y limpia parámetros
  // de otras secciones para que no reaparezcan al volver.
  document.querySelectorAll('[data-nav-seccion]').forEach((el) => {
    el.addEventListener('click', (event) => {
      event.preventDefault();
      const destino = el.dataset.navSeccion;
      const url = new URL(window.location.href);
      url.searchParams.set('seccion', destino);
      PARAMETROS_SECCION.forEach((param) => url.searchParams.delete(param));
      window.history.pushState({ seccion: destino }, '', url.toString());
      mostrar(destino);
    });
  });

  window.addEventListener('popstate', () => {
    mostrar(seccionActual(), false);
  });

  // Búsqueda global del topbar: reenvía el texto al buscador de DataTables de
  // la sección activa (equipos, asignaciones, mantenimiento o usuarios).
  const TABLAS_BUSQUEDA = {
    equipos: 'eqTabla',
    asignaciones: 'asgTabla',
    mantenimiento: 'manTabla',
    usuarios: 'usrTabla',
  };
  const buscadorGlobal = document.getElementById('globalSearch');
  if (buscadorGlobal) {
    buscadorGlobal.addEventListener('input', () => {
      const tabla = TABLAS_BUSQUEDA[seccionActual()];
      if (!tabla) return;
      const buscador = document.querySelector(
        `input[type="search"][aria-controls="${tabla}"]`
      );
      if (buscador) {
        buscador.value = buscadorGlobal.value;
        buscador.dispatchEvent(new Event('input', { bubbles: true }));
      }
    });
  }

  TI.panel = {
    mostrar,
    seccionActual,
    params,
    registrar,
    esAdmin,
  };

  TI.panel.mostrar(TI.panel.seccionActual());
})(window);
