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
    perfil: 'Mi perfil',
    equipos: 'Inventario de equipos',
    asignaciones: 'Asignación de equipos',
    mantenimiento: 'Mantenimiento técnico',
    'mis-equipos': 'Mis equipos asignados',
    solicitudes: 'Solicitudes de soporte',
    escaner: 'Escáner de equipos',
    usuarios: 'Gestión de usuarios',
    facultades: 'Facultades y coberturas',
    auditoria: 'Auditoría y trazabilidad',
  };

  // Matriz de secciones permitidas por rol; el backend también bloquea el acceso.
  const ROLES_POR_SECCION = {
    dashboard: ['administrador', 'tecnico', 'solicitante'],
    perfil: ['administrador', 'tecnico', 'solicitante'],
    equipos: ['administrador', 'tecnico', 'solicitante'],
    asignaciones: ['administrador'],
    mantenimiento: ['administrador', 'tecnico'],
    'mis-equipos': ['solicitante'],
    solicitudes: ['administrador', 'tecnico', 'solicitante'],
    escaner: ['administrador', 'tecnico', 'solicitante'],
    usuarios: ['administrador'],
    facultades: ['administrador'],
    auditoria: ['administrador'],
  };

  // Parámetros propios de una sección; se limpian al navegar por el menú.
  const PARAMETROS_SECCION = ['codigo', 'equipo', 'solicitud', 'facultad', 'estado', 'vista'];

  const handlers = {};

  function params() {
    return new URLSearchParams(window.location.search);
  }

  function seccionValida(seccion) {
    const permitidos = ROLES_POR_SECCION[seccion];
    if (!permitidos) return false;
    return permitidos.includes(sesion.rol);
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

    actualizarContextoBusqueda(activa);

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

  // Búsqueda global del topbar: las secciones con buscador propio reciben el
  // texto directamente; el resto sigue usando el buscador de DataTables.
  const BUSCADORES_SECCION = {
    equipos: 'eqBuscar',
    mantenimiento: 'manBuscar',
  };
  const TABLAS_BUSQUEDA = {
    asignaciones: 'asgTabla',
    usuarios: 'usrTabla',
    facultades: 'facTabla',
    'mis-equipos': 'meqTabla',
    solicitudes: 'solTabla',
    auditoria: 'audTabla',
  };
  const buscadorGlobal = document.getElementById('globalSearch');

  function actualizarContextoBusqueda(seccion) {
    if (!buscadorGlobal) return;
    const resumenFacultades = seccion === 'facultades' && params().get('vista') === 'resumen';
    const admitido =
      !resumenFacultades && (BUSCADORES_SECCION[seccion] || TABLAS_BUSQUEDA[seccion]);
    const etiquetas = {
      equipos: 'Buscar equipos…',
      mantenimiento: 'Buscar mantenimientos…',
      asignaciones: 'Buscar asignaciones…',
      usuarios: 'Buscar usuarios…',
      facultades: 'Buscar facultades…',
      'mis-equipos': 'Buscar mis equipos…',
      solicitudes: 'Buscar solicitudes…',
      auditoria: 'Buscar en auditoría…',
    };
    const texto = resumenFacultades
      ? 'Resumen de facultades'
      : admitido
        ? etiquetas[seccion]
        : 'Buscar en el panel…';
    buscadorGlobal.placeholder = texto;
    buscadorGlobal.setAttribute('aria-label', texto);
    buscadorGlobal.disabled = resumenFacultades;
    if (resumenFacultades) buscadorGlobal.value = '';
  }
  if (buscadorGlobal) {
    buscadorGlobal.addEventListener('input', () => {
      const seccion = seccionActual();
      const idBuscador = BUSCADORES_SECCION[seccion];
      if (idBuscador) {
        const buscador = document.getElementById(idBuscador);
        if (buscador) {
          buscador.value = buscadorGlobal.value;
          buscador.dispatchEvent(new Event('input', { bubbles: true }));
        }
        return;
      }

      const tabla = TABLAS_BUSQUEDA[seccion];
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
