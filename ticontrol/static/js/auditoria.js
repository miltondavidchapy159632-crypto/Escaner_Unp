/**
 * Sistema de Control TI — auditoria.js (solo Administrador)
 * ----------------------------------------------------------------------------
 * Bitácora unificada de trazabilidad y control patrimonial:
 *  - KPIs de control (bajas, devoluciones vencidas, solicitudes pendientes).
 *  - Filtros por módulo y rango de fechas.
 *  - Exportación CSV de los eventos filtrados.
 * ----------------------------------------------------------------------------
 */

(function (window) {
  'use strict';

  const TI = window.TI;
  const sesion = TI.auth.get();
  if (!sesion || !TI.auth.isAdmin()) return;

  const esc = TI.utils.escapeHtml;
  let tabla = null;
  let eventosActuales = [];
  let conectado = false;

  function moduloBadge(modulo, label) {
    const mapa = {
      equipo: 'pill-iris',
      asignacion: 'pill-azul',
      devolucion: 'pill-menta',
      mantenimiento: 'pill-ambar',
      solicitud: 'pill-coral',
      usuario: 'pill-gris',
    };
    return `<span class="pill ${mapa[modulo] || 'pill-gris'}">${esc(label)}</span>`;
  }

  function pintarResumen(resumen) {
    const r = resumen || {};
    const elBajas = document.getElementById('audKpiBajas');
    const elVencidas = document.getElementById('audKpiVencidas');
    const elPendientes = document.getElementById('audKpiPendientes');
    const elEventos = document.getElementById('audKpiEventos');
    if (elBajas) elBajas.textContent = String(r.equiposDadosDeBaja || 0);
    if (elVencidas) elVencidas.textContent = String(r.asignacionesVencidas || 0);
    if (elPendientes) elPendientes.textContent = String(r.solicitudesPendientes || 0);
    if (elEventos) elEventos.textContent = String(r.totalEventos || 0);
  }

  function leerFiltros() {
    return {
      tipo: (document.getElementById('audFiltroTipo') || {}).value || '',
      desde: (document.getElementById('audDesde') || {}).value || '',
      hasta: (document.getElementById('audHasta') || {}).value || '',
    };
  }

  async function cargar() {
    TI.ui.hideAlert('audAlert');
    try {
      const data = await TI.data.getAuditoria(leerFiltros());
      eventosActuales = data.eventos || [];
      pintarResumen(data.resumen);

      if (!tabla) {
        tabla = new DataTable('#audTabla', {
          data: eventosActuales,
          columns: [
            { data: 'fecha', render: (d) => esc(String(d || '').slice(0, 16).replace('T', ' ')) },
            { data: null, render: (_, __, row) => moduloBadge(row.modulo, row.moduloLabel) },
            { data: 'referencia', render: (d) => `<strong>${esc(d)}</strong>` },
            { data: 'detalle', render: (d) => esc(d || '—') },
            { data: 'responsable', render: (d) => esc(d || '—') },
            { data: 'resultado', render: (d) => esc(d || '—') },
            { data: 'facultad', render: (d) => esc(d || 'Sin facultad') },
          ],
          order: [[0, 'desc']],
          language: {
            search: 'Buscar:',
            lengthMenu: 'Mostrar _MENU_ registros',
            info: 'Mostrando _START_–_END_ de _TOTAL_ eventos',
            infoEmpty: 'Sin eventos registrados',
            zeroRecords: 'No se encontraron eventos para los filtros seleccionados',
            paginate: { first: 'Primero', last: 'Último', next: 'Siguiente', previous: 'Anterior' },
          },
        });
      } else {
        tabla.clear().rows.add(eventosActuales).draw();
      }
    } catch (err) {
      TI.ui.showAlert('audAlert', `No se pudo cargar la auditoría: ${err.message}`, 'danger', {
        timeout: 0,
      });
    }
  }

  function exportarCsv() {
    const encabezados = ['Fecha', 'Módulo', 'Referencia', 'Detalle', 'Responsable', 'Resultado', 'Facultad'];
    const escaparCsv = (v) => `"${String(v || '').replace(/"/g, '""')}"`;
    const filas = [encabezados.map(escaparCsv).join(',')];
    eventosActuales.forEach((e) => {
      filas.push(
        [
          String(e.fecha || '').slice(0, 19).replace('T', ' '),
          e.moduloLabel,
          e.referencia,
          e.detalle,
          e.responsable,
          e.resultado,
          e.facultad || 'Sin facultad',
        ]
          .map(escaparCsv)
          .join(',')
      );
    });
    const blob = new Blob([`\uFEFF${filas.join('\n')}`], { type: 'text/csv;charset=utf-8;' });
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = `auditoria-ticontrol-${TI.utils.hoyLocal()}.csv`;
    document.body.appendChild(a);
    a.click();
    document.body.removeChild(a);
    URL.revokeObjectURL(url);
  }

  function conectarEventos() {
    if (conectado) return;
    conectado = true;
    const btnFiltrar = document.getElementById('audBtnFiltrar');
    const btnExportar = document.getElementById('audBtnExportarCsv');
    if (btnFiltrar) btnFiltrar.addEventListener('click', cargar);
    if (btnExportar) btnExportar.addEventListener('click', exportarCsv);
  }

  conectarEventos();

  if (TI.panel && typeof TI.panel.registrar === 'function') {
    TI.panel.registrar('auditoria', cargar);
    if (TI.panel.seccionActual() === 'auditoria') {
      cargar();
    }
  }
})(window);
