/**
 * Sistema de Control TI — mantenimiento.js (pantalla única)
 * ----------------------------------------------------------------------------
 * El administrador ve y registra intervenciones de todo el sistema; el
 * técnico solo ve y registra las suyas (el filtro real lo aplica el backend).
 * Registrar una intervención actualiza también el estado del equipo.
 * ----------------------------------------------------------------------------
 */

(function (window) {
  'use strict';

  const TI = window.TI;
  const sesion = TI.auth.get();
  if (!sesion) return;

  const esAdmin = TI.auth.isAdmin();
  const esc = TI.utils.escapeHtml;
  const form = document.getElementById('manForm');
  const modal = new bootstrap.Modal(document.getElementById('manModal'));
  const modalDetalle = new bootstrap.Modal(document.getElementById('manModalDetalle'));
  const selectEquipo = document.getElementById('manEquipo');
  const selectTecnico = document.getElementById('manTecnico');
  const inputFecha = document.getElementById('manFecha');
  const btnNuevo = document.getElementById('manBtnNuevo');

  let tabla = null;
  let mantenimientos = [];
  let conectado = false;

  async function init() {
    conectarEventos();
    ajustarRol();
    if (!TI.panel || TI.panel.seccionActual() === 'mantenimiento') {
      await cargarCatalogos();
      await cargarTabla();
      btnNuevo.disabled = false;
      await manejarParams(TI.panel ? TI.panel.params() : new URLSearchParams(window.location.search));
    }
  }

  init().catch((err) => {
    console.error(err);
    TI.ui.showAlert('manAlert', `No se pudo cargar el historial: ${err.message}`, 'danger', {
      timeout: 0,
    });
  });

  if (TI.panel && typeof TI.panel.registrar === 'function') {
    TI.panel.registrar('mantenimiento', async (params) => {
      await cargarCatalogos();
      await cargarTabla();
      btnNuevo.disabled = false;
      await manejarParams(params);
    });
  }

  function ajustarRol() {
    if (esAdmin) return;
    document.getElementById('manTitulo').textContent = 'Mis mantenimientos';
  }

  async function manejarParams(params) {
    const equipo = TI.utils.normalizeCode(params && params.get('equipo'));
    if (!equipo) return;
    prepararNuevo();
    if (Array.from(selectEquipo.options).some((o) => o.value === equipo)) {
      selectEquipo.value = equipo;
      modal.show();
    } else {
      TI.ui.showAlert(
        'manAlert',
        `El equipo ${equipo} no está disponible para una nueva intervención.`,
        'warning'
      );
    }
  }

  async function cargarCatalogos() {
    const equipos = await TI.data.listEquipos();

    selectEquipo.innerHTML =
      '<option value="">Seleccione…</option>' +
      equipos
        .filter((e) => e.estado !== 'Dado de baja')
        .map(
          (e) =>
            `<option value="${esc(e.codigo)}">${esc(e.codigo)} — ${esc(e.tipo)} ${esc(
              e.marca
            )} ${esc(e.modelo)}</option>`
        )
        .join('');

    if (!esAdmin) {
      // El técnico solo puede intervenir a su nombre; no se consulta el
      // catálogo de técnicos (es un recurso exclusivo del administrador).
      selectTecnico.innerHTML =
        `<option value="${esc(sesion.username)}" selected>${esc(sesion.nombre)}</option>`;
      selectTecnico.disabled = true;
      selectTecnico.title = 'El técnico se asigna automáticamente según la sesión.';
      return;
    }

    const tecnicos = await TI.data.listTecnicos();
    selectTecnico.innerHTML =
      '<option value="">Seleccione…</option>' +
      tecnicos
        .map((t) => `<option value="${esc(t.username)}">${esc(t.nombre)}</option>`)
        .join('');
    selectTecnico.disabled = false;
    selectTecnico.removeAttribute('title');
  }

  async function cargarTabla() {
    mantenimientos = await TI.data.listMantenimientos();

    if (!tabla) {
      tabla = new DataTable('#manTabla', {
        data: mantenimientos,
        columns: [
          { data: 'fecha', render: TI.utils.dateCell },
          { data: 'equipoCodigo', render: (d) => `<strong>${esc(d)}</strong>` },
          { data: 'tecnicoNombre', render: (d) => esc(d) },
          { data: 'tipo', render: (d) => esc(d) },
          {
            data: 'descripcion',
            render: (d) => {
              const texto = String(d || '');
              return esc(texto.length > 60 ? `${texto.slice(0, 60)}…` : texto);
            },
          },
          { data: 'resultado', render: (d) => TI.ui.estadoBadge(d) },
          {
            data: null,
            orderable: false,
            searchable: false,
            render: (_, __, row) =>
              `<button class="btn btn-sm btn-outline-info btn-ver" data-id="${Number(
                row.id
              )}" title="Ver detalle"><i class="bi bi-eye"></i></button>`,
          },
        ],
        order: [[0, 'desc']],
        language: {
          search: 'Buscar:',
          lengthMenu: 'Mostrar _MENU_ registros',
          info: 'Mostrando _START_–_END_ de _TOTAL_ intervenciones',
          infoEmpty: 'Sin registros',
          zeroRecords: 'No se encontraron intervenciones',
          paginate: { first: 'Primero', last: 'Último', next: 'Siguiente', previous: 'Anterior' },
        },
      });
    } else {
      tabla.clear().rows.add(mantenimientos).draw();
    }

    await actualizarStats();
  }

  function conectarEventos() {
    if (conectado) return;
    conectado = true;

    document.getElementById('manFiltroTipo').addEventListener('change', (event) => {
      if (!tabla) return;
      tabla.column(3).search(event.target.value).draw();
    });
    document.getElementById('manFiltroResultado').addEventListener('change', (event) => {
      if (!tabla) return;
      tabla.column(5).search(event.target.value).draw();
    });

    btnNuevo.addEventListener('click', prepararNuevo);
    form.addEventListener('submit', registrar);

    document.querySelector('#manTabla tbody').addEventListener('click', (event) => {
      const btn = event.target.closest('.btn-ver');
      if (btn) verDetalle(Number(btn.dataset.id));
    });
  }

  function prepararNuevo() {
    form.reset();
    form.classList.remove('was-validated');
    TI.ui.hideAlert('manModalAlert');
    inputFecha.max = TI.utils.hoyLocal();
    if (!esAdmin) {
      const opcion = Array.from(selectTecnico.options).find(
        (o) => o.value === sesion.username
      );
      if (opcion) selectTecnico.value = sesion.username;
    }
  }

  async function registrar(event) {
    event.preventDefault();
    TI.ui.hideAlert('manAlert');
    TI.ui.hideAlert('manModalAlert');

    if (!form.checkValidity()) {
      form.classList.add('was-validated');
      return;
    }

    const payload = {
      equipoCodigo: selectEquipo.value,
      fecha: inputFecha.value,
      tecnico: selectTecnico.value,
      tipo: document.getElementById('manTipo').value,
      descripcion: document.getElementById('manDescripcion').value.trim(),
      observaciones: document.getElementById('manObservaciones').value.trim(),
      resultado: document.getElementById('manResultado').value,
    };

    try {
      const registro = await TI.data.createMantenimiento(payload);
      modal.hide();
      await cargarTabla();
      await cargarCatalogos();
      TI.ui.showAlert(
        'manAlert',
        `Intervención registrada. Estado de ${registro.equipoCodigo} actualizado a "${registro.resultado}".`,
        'success'
      );
    } catch (err) {
      TI.ui.showAlert('manModalAlert', err.message, 'danger', {
        timeout: 0,
        scroll: false,
      });
    }
  }

  async function verDetalle(id) {
    try {
      const m = await TI.data.getMantenimiento(id);
      document.getElementById('manDetalleBody').innerHTML = `
        <dl class="row mb-0">
          <dt class="col-5">Equipo</dt><dd class="col-7"><strong>${esc(m.equipoCodigo)}</strong><br>
            <span class="small text-muted">${esc(m.equipoDescripcion)}</span></dd>
          <dt class="col-5">Fecha</dt><dd class="col-7">${esc(TI.utils.formatDate(m.fecha))}</dd>
          <dt class="col-5">Técnico</dt><dd class="col-7">${esc(m.tecnicoNombre)}</dd>
          <dt class="col-5">Tipo</dt><dd class="col-7">${esc(m.tipo)}</dd>
          <dt class="col-5">Descripción</dt><dd class="col-7">${esc(m.descripcion)}</dd>
          <dt class="col-5">Observaciones</dt><dd class="col-7">${esc(m.observaciones || '—')}</dd>
          <dt class="col-5">Estado anterior</dt><dd class="col-7">${TI.ui.estadoBadge(
            m.estadoAnterior
          )}</dd>
          <dt class="col-5">Estado final</dt><dd class="col-7">${TI.ui.estadoBadge(m.estadoNuevo)}</dd>
          <dt class="col-5">Registrado por</dt><dd class="col-7">${esc(
            m.registradoPorNombre || TI.data.nombreUsuario(m.registradoPor)
          )}</dd>
        </dl>`;
      modalDetalle.show();
    } catch (err) {
      TI.ui.showAlert('manAlert', err.message, 'danger', { timeout: 0 });
    }
  }

  async function actualizarStats() {
    const stats = await TI.data.stats();
    document.getElementById('manStatsTotal').textContent = stats.mantenimientos.total;
    document.getElementById('manStatsRevisiones').textContent = stats.mantenimientos.revisiones;
    document.getElementById('manStatsReparaciones').textContent = stats.mantenimientos.reparaciones;
    document.getElementById('manStatsOperativos').textContent = stats.mantenimientos.operativos;
  }
})(window);
