/**
 * Sistema de Control TI — asignaciones.js (pantalla única)
 * ----------------------------------------------------------------------------
 * Sección exclusiva del administrador: alta de asignaciones y devoluciones.
 * El técnico no accede a esta sección (oculta en el menú y 403 en la API).
 * ----------------------------------------------------------------------------
 */

(function (window) {
  'use strict';

  const TI = window.TI;
  const sesion = TI.auth.get();
  if (!sesion) return;

  const esAdmin = TI.auth.isAdmin();
  if (!esAdmin) return;

  const esc = TI.utils.escapeHtml;

  const selectEquipo = document.getElementById('asgEquipo');
  const selectResponsable = document.getElementById('asgResponsable');
  const formAsignacion = document.getElementById('asgForm');
  const formDevolucion = document.getElementById('asgFormDevolucion');
  const modalAsignacion = new bootstrap.Modal(document.getElementById('asgModal'));
  const modalDevolucion = new bootstrap.Modal(document.getElementById('asgModalDevolucion'));
  const modalDetalle = new bootstrap.Modal(document.getElementById('asgModalDetalle'));
  const inputEntrega = document.getElementById('asgFechaEntrega');
  const inputPrevista = document.getElementById('asgFechaPrevista');
  const inputDevolucion = document.getElementById('asgFechaDevolucion');
  const btnNueva = document.getElementById('asgBtnNueva');

  let asignaciones = [];
  let tabla = null;
  let devolviendoId = null;
  let conectado = false;

  function normalizarFacultad(valor) {
    const texto = String(valor ?? '').trim();
    if (!texto) return null;
    const id = Number(texto);
    return Number.isFinite(id) && id > 0 ? id : null;
  }

  function facultadSeleccionada(select) {
    const opcion = select.options[select.selectedIndex];
    return normalizarFacultad(opcion ? opcion.dataset.facultad : null);
  }

  function mismaFacultad(primera, segunda) {
    return primera !== null && segunda !== null && primera === segunda;
  }

  function filtrarCompatibilidad(origen) {
    const otro = origen === selectEquipo ? selectResponsable : selectEquipo;
    const facultad = facultadSeleccionada(origen);
    const filtrar = Boolean(origen.value);

    Array.from(otro.options).forEach((opcion) => {
      if (!opcion.value) return;
      opcion.disabled =
        filtrar && !mismaFacultad(facultad, normalizarFacultad(opcion.dataset.facultad));
    });

    if (filtrar && otro.value && !mismaFacultad(facultad, facultadSeleccionada(otro))) {
      otro.value = '';
      TI.ui.showAlert(
        'asgModalAlert',
        'El equipo y el responsable deben pertenecer a la misma facultad. Seleccione una opción compatible.',
        'warning',
        { timeout: 0, scroll: false }
      );
    }
  }

  function seleccionCompatible() {
    return (
      Boolean(selectEquipo.value && selectResponsable.value) &&
      mismaFacultad(facultadSeleccionada(selectEquipo), facultadSeleccionada(selectResponsable))
    );
  }

  async function init() {
    conectarEventos();
    if (!TI.panel || TI.panel.seccionActual() === 'asignaciones') {
      await cargarCatalogos();
      await cargarTabla();
      btnNueva.disabled = false;
    }
  }

  init().catch((err) => {
    console.error(err);
    TI.ui.showAlert('asgAlert', `No se pudieron cargar las asignaciones: ${err.message}`, 'danger', {
      timeout: 0,
    });
  });

  if (TI.panel && typeof TI.panel.registrar === 'function') {
    TI.panel.registrar('asignaciones', async () => {
      await cargarCatalogos();
      await cargarTabla();
      btnNueva.disabled = false;
    });
  }

  async function cargarCatalogos() {
    const [solicitantes, disponibles, facultades] = await Promise.all([
      TI.data.listSolicitantes(),
      TI.data.equiposDisponibles(),
      TI.data.listFacultades(),
    ]);
    const facultadesActivas = new Set(
      facultades.filter((facultad) => facultad.activo).map((facultad) => Number(facultad.id))
    );

    selectResponsable.innerHTML =
      '<option value="">Seleccione…</option>' +
      solicitantes
        .filter(
          (solicitante) =>
            solicitante.is_active &&
            solicitante.facultadId &&
            facultadesActivas.has(Number(solicitante.facultadId))
        )
        .map(
          (solicitante) =>
            `<option value="${esc(solicitante.id)}" data-facultad="${esc(
              solicitante.facultadId ?? ''
            )}">${esc(solicitante.nombre)} · @${esc(solicitante.username)} · ${esc(
              solicitante.facultadNombre || 'Sin facultad'
            )}</option>`
        )
        .join('');

    llenarEquiposDisponibles(disponibles);
  }

  function llenarEquiposDisponibles(disponibles) {
    if (!disponibles.length) {
      selectEquipo.innerHTML = '<option value="">Sin equipos disponibles</option>';
      return;
    }
    selectEquipo.innerHTML =
      '<option value="">Seleccione…</option>' +
      disponibles
        .filter((e) => e.facultadActiva !== false)
        .map(
          (e) =>
            `<option value="${esc(e.codigo)}" data-facultad="${esc(e.facultadId ?? '')}">${esc(
              e.codigo
            )} — ${esc(e.descripcion)} · ${esc(e.facultadNombre || 'Sin facultad')}</option>`
        )
        .join('');
  }

  async function cargarTabla() {
    asignaciones = await TI.data.listAsignaciones();

    if (!tabla) {
      tabla = new DataTable('#asgTabla', {
        data: asignaciones,
        columns: [
          { data: 'equipoCodigo', render: (d) => `<strong>${esc(d)}</strong>` },
          {
            data: 'facultadNombre',
            name: 'facultad',
            render: (d, type) => (type === 'display' ? esc(d || '—') : d || ''),
          },
          { data: 'responsableNombre', render: (d) => esc(d) },
          { data: 'fechaEntrega', render: TI.utils.dateCell },
          {
            data: 'fechaPrevista',
            render: (d, type) => (type === 'display' ? TI.utils.formatDate(d) : d || ''),
          },
          {
            data: 'fechaDevolucion',
            render: (d, type) => {
              if (type !== 'display') return d || '';
              return d ? TI.utils.formatDate(d) : '<span class="text-muted">—</span>';
            },
          },
          {
            name: 'activa',
            data: 'activa',
            render: (activa, _type, asignacion) => TI.ui.asignacionBadge(activa, asignacion.vencida),
          },
          {
            data: null,
            orderable: false,
            searchable: false,
            render: (_, __, row) => acciones(row),
          },
        ],
        order: [[3, 'desc']],
        language: {
          search: 'Buscar:',
          lengthMenu: 'Mostrar _MENU_ registros',
          info: 'Mostrando _START_–_END_ de _TOTAL_ asignaciones',
          infoEmpty: 'Sin registros',
          zeroRecords: 'No se encontraron asignaciones',
          paginate: { first: 'Primero', last: 'Último', next: 'Siguiente', previous: 'Anterior' },
        },
      });
    } else {
      tabla.clear().rows.add(asignaciones).draw();
    }

    await actualizarStats();
  }

  function acciones(row) {
    const id = Number(row.id);
    const ver = `<button class="btn btn-sm btn-outline-info btn-ver" data-id="${id}" title="Ver detalle">
        <i class="bi bi-eye"></i></button>`;
    if (!row.activa) return ver;
    return (
      ver +
      ` <button class="btn btn-sm btn-outline-success btn-devolver" data-id="${id}" title="Registrar devolución">
         <i class="bi bi-box-arrow-in-down"></i></button>`
    );
  }

  function conectarEventos() {
    if (conectado) return;
    conectado = true;

    document.getElementById('asgFiltro').addEventListener('change', (event) => {
      if (!tabla) return;
      tabla.column('activa:name').search(event.target.value).draw();
    });

    selectEquipo.addEventListener('change', () => filtrarCompatibilidad(selectEquipo));
    selectResponsable.addEventListener('change', () => filtrarCompatibilidad(selectResponsable));

    btnNueva.addEventListener('click', prepararNueva);
    formAsignacion.addEventListener('submit', crearAsignacion);
    formDevolucion.addEventListener('submit', registrarDevolucion);

    inputEntrega.addEventListener('change', () => {
      if (inputEntrega.value) {
        inputPrevista.min = inputEntrega.value;
      }
    });

    document.querySelector('#asgTabla tbody').addEventListener('click', (event) => {
      const btnVer = event.target.closest('.btn-ver');
      const btnDevolver = event.target.closest('.btn-devolver');
      if (btnVer) verDetalle(Number(btnVer.dataset.id));
      if (btnDevolver) abrirDevolucion(Number(btnDevolver.dataset.id));
    });
  }

  async function prepararNueva() {
    btnNueva.disabled = true;
    try {
      formAsignacion.reset();
      formAsignacion.classList.remove('was-validated');
      TI.ui.hideAlert('asgModalAlert');
      await cargarCatalogos();
      const hoy = TI.utils.hoyLocal();
      inputEntrega.max = hoy;
      inputPrevista.min = hoy;
      modalAsignacion.show();
    } catch (err) {
      TI.ui.showAlert('asgAlert', `No se pudieron cargar las opciones: ${err.message}`, 'danger', {
        timeout: 0,
      });
    } finally {
      btnNueva.disabled = false;
    }
  }

  async function crearAsignacion(event) {
    event.preventDefault();
    TI.ui.hideAlert('asgAlert');
    TI.ui.hideAlert('asgModalAlert');

    if (!formAsignacion.checkValidity()) {
      formAsignacion.classList.add('was-validated');
      return;
    }

    if (!seleccionCompatible()) {
      TI.ui.showAlert(
        'asgModalAlert',
        'El equipo y el responsable deben pertenecer a la misma facultad.',
        'warning',
        { timeout: 0, scroll: false }
      );
      return;
    }

    const payload = {
      equipoCodigo: selectEquipo.value,
      responsableId: Number(selectResponsable.value),
      fechaEntrega: inputEntrega.value,
      fechaPrevista: inputPrevista.value,
      obsEntrega: document.getElementById('asgObsEntrega').value.trim(),
    };

    try {
      const asignacion = await TI.data.createAsignacion(payload);
      modalAsignacion.hide();
      await cargarTabla();
      await cargarCatalogos();
      TI.ui.showAlert(
        'asgAlert',
        `Equipo ${asignacion.equipoCodigo} asignado correctamente a ${asignacion.responsableNombre}.`,
        'success'
      );
    } catch (err) {
      TI.ui.showAlert('asgModalAlert', err.message, 'danger', { timeout: 0, scroll: false });
    }
  }

  async function abrirDevolucion(id) {
    try {
      const asignacion = await TI.data.getAsignacion(id);
      if (!asignacion.activa) {
        TI.ui.showAlert('asgAlert', 'Esta asignación ya fue devuelta.', 'warning');
        return;
      }
      devolviendoId = asignacion.id;
      const form = formDevolucion;
      form.reset();
      form.classList.remove('was-validated');
      TI.ui.hideAlert('asgModalDevolucionAlert');
      document.getElementById('asgDevolucionInfo').innerHTML =
        `Devolver <strong>${esc(asignacion.equipoCodigo)}</strong> asignado a ` +
        `<strong>${esc(asignacion.responsableNombre)}</strong> (entrega: ${esc(
          TI.utils.formatDate(asignacion.fechaEntrega)
        )}).`;
      inputDevolucion.min = asignacion.fechaEntrega;
      inputDevolucion.max = TI.utils.hoyLocal();
      modalDevolucion.show();
    } catch (err) {
      TI.ui.showAlert('asgAlert', err.message, 'danger', { timeout: 0 });
    }
  }

  async function registrarDevolucion(event) {
    event.preventDefault();
    TI.ui.hideAlert('asgAlert');
    TI.ui.hideAlert('asgModalDevolucionAlert');

    if (!formDevolucion.checkValidity()) {
      formDevolucion.classList.add('was-validated');
      return;
    }

    try {
      const asignacion = await TI.data.devolverAsignacion(devolviendoId, {
        fechaDevolucion: inputDevolucion.value,
        obsDevolucion: document.getElementById('asgObsDevolucion').value.trim(),
      });
      modalDevolucion.hide();
      await cargarTabla();
      await cargarCatalogos();
      TI.ui.showAlert(
        'asgAlert',
        `Equipo ${asignacion.equipoCodigo} devuelto. Vuelve a estar disponible si está operativo.`,
        'success'
      );
    } catch (err) {
      TI.ui.showAlert('asgModalDevolucionAlert', err.message, 'danger', {
        timeout: 0,
        scroll: false,
      });
    }
  }

  async function verDetalle(id) {
    try {
      const a = await TI.data.getAsignacion(id);
      document.getElementById('asgDetalleBody').innerHTML = `
        <dl class="row mb-0">
          <dt class="col-5">Equipo</dt><dd class="col-7"><strong>${esc(a.equipoCodigo)}</strong><br>
            <span class="small text-muted">${esc(a.equipoDescripcion)}</span></dd>
          <dt class="col-5">Facultad</dt><dd class="col-7">${esc(a.facultadNombre || 'Sin facultad')}</dd>
          <dt class="col-5">Responsable</dt><dd class="col-7">${esc(a.responsableDetalle)}</dd>
          <dt class="col-5">Entrega</dt><dd class="col-7">${esc(TI.utils.formatDate(a.fechaEntrega))}</dd>
          <dt class="col-5">Devolución prevista</dt><dd class="col-7">${esc(
            TI.utils.formatDate(a.fechaPrevista)
          )}</dd>
          <dt class="col-5">Devolución</dt><dd class="col-7">${
            a.fechaDevolucion ? esc(TI.utils.formatDate(a.fechaDevolucion)) : '— (asignación activa)'
          }</dd>
          <dt class="col-5">Estado</dt><dd class="col-7">${TI.ui.asignacionBadge(a.activa, a.vencida)}</dd>
          <dt class="col-5">Observaciones de entrega</dt><dd class="col-7">${esc(
            a.obsEntrega || '—'
          )}</dd>
          <dt class="col-5">Observaciones de devolución</dt><dd class="col-7">${esc(
            a.obsDevolucion || '—'
          )}</dd>
          <dt class="col-5">Registrado por</dt><dd class="col-7">${esc(
            a.registradoPorNombre || TI.data.nombreUsuario(a.registradoPor)
          )}</dd>
          ${
            a.devueltoPor
              ? `<dt class="col-5">Devuelto por</dt><dd class="col-7">${esc(
                  a.devueltoPorNombre || TI.data.nombreUsuario(a.devueltoPor)
                )}</dd>`
              : ''
          }
        </dl>`;
      modalDetalle.show();
    } catch (err) {
      TI.ui.showAlert('asgAlert', err.message, 'danger', { timeout: 0 });
    }
  }

  async function actualizarStats() {
    const stats = await TI.data.stats();
    document.getElementById('asgStatsDisponibles').textContent = stats.asignaciones.disponibles;
    document.getElementById('asgStatsAsignados').textContent = stats.asignaciones.asignados;
    document.getElementById('asgStatsActivas').textContent = stats.asignaciones.activas;
    document.getElementById('asgStatsDevueltas').textContent = stats.asignaciones.devueltas;
  }
})(window);
