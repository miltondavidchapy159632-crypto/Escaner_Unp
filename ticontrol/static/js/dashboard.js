/**
 * Sistema de Control TI — dashboard.js (pantalla única, FigCraft)
 * ----------------------------------------------------------------------------
 * Tarjetas KPI del panel de control con el sistema de diseño FigCraft.
 * El backend entrega indicadores según el rol: el administrador ve equipos +
 * asignaciones + mantenimientos; el técnico ve el estado general de los
 * equipos y solo sus propias intervenciones.
 * ----------------------------------------------------------------------------
 */

(function (window) {
  'use strict';

  const TI = window.TI;
  const sesion = TI.auth.get();
  if (!sesion) return;

  const esAdmin = TI.auth.isAdmin();
  const esc = TI.utils.escapeHtml;

  const TILES = {
    iris: { bg: 'rgba(45, 212, 191, 0.14)', color: '#2dd4bf' },
    menta: { bg: 'rgba(52, 211, 153, 0.14)', color: '#4ade9b' },
    ambar: { bg: 'rgba(251, 191, 36, 0.14)', color: '#fcd34d' },
    azul: { bg: 'rgba(56, 189, 248, 0.14)', color: '#6fd0f8' },
    coral: { bg: 'rgba(248, 113, 113, 0.14)', color: '#fb8b8b' },
    gris: { bg: 'rgba(148, 163, 184, 0.14)', color: '#94a3b8' },
  };

  function kpi(icono, tile, valor, etiqueta) {
    const t = TILES[tile] || TILES.iris;
    return `
      <div class="col-6 col-xl-3">
        <div class="kpi-card">
          <span class="stat-icon" style="background:${t.bg}; color:${t.color}">
            <i class="bi ${icono}"></i>
          </span>
          <div class="min-width-0">
            <div class="kpi-value">${Number(valor || 0)}</div>
            <div class="kpi-label text-truncate">${esc(etiqueta)}</div>
          </div>
        </div>
      </div>`;
  }

  function banner(texto, enlace, seccion) {
    return `
      <div class="insight-banner mb-3">
        <span class="stat-icon"><i class="bi bi-tools"></i></span>
        <div class="flex-grow-1">
          <strong class="d-block">${esc(texto)}</strong>
          <span class="small" style="color: var(--ct-texto-suave)">
            Revisa la sección para mantener el inventario al día.
          </span>
        </div>
        <button class="btn btn-sm btn-primary" data-ir-seccion="${seccion}">${esc(enlace)}</button>
      </div>`;
  }

  function conectarBanner() {
    document.querySelectorAll('[data-ir-seccion]').forEach((boton) => {
      boton.addEventListener('click', () => {
        const destino = boton.dataset.irSeccion;
        if (!TI.panel || typeof TI.panel.mostrar !== 'function') return;
        const url = new URL(window.location.href);
        url.searchParams.set('seccion', destino);
        window.history.pushState({ seccion: destino }, '', url.toString());
        TI.panel.mostrar(destino);
      });
    });
  }

  async function cargar() {
    const stats = await TI.data.stats();

    const nombre = sesion.nombre || sesion.username;
    document.getElementById('dashSaludo').textContent = `Hola, ${nombre}`;
    document.getElementById('dashSubtitulo').textContent = esAdmin
      ? 'Tu inventario se ve saludable hoy.'
      : 'Tu trabajo de hoy, de un vistazo.';
    document.getElementById('dashEstado').textContent = esAdmin
      ? 'Sistema operativo · datos en tiempo real'
      : 'Sesión técnica · tus intervenciones en tiempo real';

    const e = stats.equipos || {};
    const m = stats.mantenimientos || {};

    let html = '';

    if (e.reparacion > 0) {
      html += banner(
        `${e.reparacion} ${e.reparacion === 1 ? 'equipo está' : 'equipos están'} en reparación`,
        'Ver equipos',
        'equipos'
      );
    }

    const cards = [
      kpi('bi-hdd-stack', 'iris', e.total, 'Equipos en total'),
      kpi('bi-check-circle', 'menta', e.operativos, 'Equipos operativos'),
      kpi('bi-wrench', 'ambar', e.reparacion, 'En reparación'),
      kpi('bi-x-circle', 'gris', e.baja, 'Dados de baja'),
    ];

    if (esAdmin && stats.asignaciones) {
      const a = stats.asignaciones;
      cards.push(
        kpi('bi-laptop', 'menta', a.disponibles, 'Equipos disponibles'),
        kpi('bi-person-check', 'azul', a.asignados, 'Equipos asignados'),
        kpi('bi-clock-history', 'ambar', a.activas, 'Asignaciones activas'),
        kpi('bi-archive', 'gris', a.devueltas, 'Devoluciones')
      );
    }

    cards.push(
      kpi('bi-clipboard-data', 'iris', m.total, esAdmin ? 'Intervenciones' : 'Mis intervenciones'),
      kpi('bi-search', 'azul', m.revisiones, 'Revisiones'),
      kpi('bi-wrench', 'ambar', m.reparaciones, 'Reparaciones'),
      kpi('bi-check-circle', 'menta', m.operativos, 'Resultado operativo')
    );

    html += `<div class="row g-3 mb-3">${cards.join('')}</div>`;
    document.getElementById('dashboardCards').innerHTML = html;
    conectarBanner();
  }

  async function refrescar() {
    TI.ui.hideAlert('dashAlert');
    try {
      await cargar();
    } catch (err) {
      TI.ui.showAlert('dashAlert', `No se pudo cargar el panel: ${err.message}`, 'danger', {
        timeout: 0,
      });
    }
  }

  if (TI.panel && typeof TI.panel.registrar === 'function') {
    TI.panel.registrar('dashboard', refrescar);
  }

  if (!TI.panel || TI.panel.seccionActual() === 'dashboard') {
    refrescar();
  }
})(window);
