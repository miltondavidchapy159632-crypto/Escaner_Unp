/**
 * Sistema de Control TI — asignaciones.js (Fase 2)
 * ----------------------------------------------------------------------------
 * Conectado a la API mediante TI.data. Incluye la fecha de devolución prevista,
 * evita dobles asignaciones y separa las observaciones de entrega y devolución.
 * ----------------------------------------------------------------------------
 */

(function (window) {
  'use strict';

  const TI = window.TI;
  const sesion = TI.auth.get();
  if (!sesion) return;

  const esAdmin = TI.auth.isAdmin();
  const esc = TI.utils.escapeHtml;

  const selectEquipo = document.getElementById('equipo');
  const selectEmpleado = document.getElementById('empleado');
  const formAsignacion = document.getElementById('formAsignacion');
  const formDevolucion = document.getElementById('formDevolucion');
  const modalAsignacion = new bootstrap.Modal(document.getElementById('modalAsignacion'));
  const modalDevolucion = new bootstrap.Modal(document.getElementById('modalDevolucion'));
  const modalDetalle = new bootstrap.Modal(document.getElementById('modalDetalle'));
  const inputEntrega = document.getElementById('fechaEntrega');
  const inputPrevista = document.getElementById('fechaPrevista');
  const inputDevolucion = document.getElementById('fechaDevolucion');
  const btnNueva = document.getElementById('btnNueva');

  let asignaciones = [];
  let tabla = null;
  let devolviendoId = null;

  init().catch((err) => {
    console.error(err);
    TI.ui.showAlert('pageAlert', `No se pudieron cargar las asignaciones: ${err.message}`, 'danger', {
      timeout: 0,
    });
  });

  async function init() {
    conectarEventos();
    await cargarCatalogos();
    await cargarTabla();
    btnNueva.disabled = false;
  }

  async function cargarCatalogos() {
    const [empleados, disponibles] = await Promise.all([
      TI.data.listEmpleados(),
      TI.data.equiposDisponibles(),
    ]);

    selectEmpleado.innerHTML =
      '<option value="">Seleccione…</option>' +
      empleados
        .map(
          (e) =>
            `<option value="${e.id}">${esc(e.nombreCompleto)} · ${esc(e.cargo)} (${esc(
              e.areaNombre
            )})</option>`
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
        .map(
          (e) =>
            `<option value="${esc(e.codigo)}">${esc(e.codigo)} — ${esc(e.descripcion)}</option>`
        )
        .join('');
  }

  async function cargarTabla() {
    asignaciones = await TI.data.listAsignaciones();

    if (!tabla) {
      tabla = new DataTable('#tablaAsignaciones', {
        data: asignaciones,
        columns: [
          { data: 'equipoCodigo', render: (d) => `<strong>${esc(d)}</strong>` },
          { data: 'empleadoNombre', render: (d) => esc(d) },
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
          { data: 'activa', render: (d) => TI.ui.asignacionBadge(d) },
          {
            data: null,
            orderable: false,
            searchable: false,
            render: (_, __, row) => acciones(row),
          },
        ],
        order: [[2, 'desc']],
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
    if (!esAdmin || !row.activa) return ver;
    return (
      ver +
      ` <button class="btn btn-sm btn-outline-success btn-devolver" data-id="${id}" title="Registrar devolución">
         <i class="bi bi-box-arrow-in-down"></i></button>`
    );
  }

  function conectarEventos() {
    document.getElementById('filtroAsignacion').addEventListener('change', (event) => {
      if (!tabla) return;
      tabla.column(5).search(event.target.value).draw();
    });

    btnNueva.addEventListener('click', prepararNueva);
    formAsignacion.addEventListener('submit', crearAsignacion);
    formDevolucion.addEventListener('submit', registrarDevolucion);

    inputEntrega.addEventListener('change', () => {
      if (inputEntrega.value) {
        inputPrevista.min = inputEntrega.value;
      }
    });

    document.querySelector('#tablaAsignaciones tbody').addEventListener('click', (event) => {
      const btnVer = event.target.closest('.btn-ver');
      const btnDevolver = event.target.closest('.btn-devolver');
      if (btnVer) verDetalle(Number(btnVer.dataset.id));
      if (btnDevolver) abrirDevolucion(Number(btnDevolver.dataset.id));
    });
  }

  async function prepararNueva() {
    if (!esAdmin) {
      TI.ui.showAlert('pageAlert', 'Solo el administrador puede registrar asignaciones.', 'danger');
      return;
    }
    formAsignacion.reset();
    formAsignacion.classList.remove('was-validated');
    TI.ui.hideAlert('modalAsignacionAlert');
    await cargarCatalogos();
    const hoy = TI.utils.hoyLocal();
    inputEntrega.max = hoy;
    inputPrevista.min = hoy;
  }

  async function crearAsignacion(event) {
    event.preventDefault();
    TI.ui.hideAlert('pageAlert');
    TI.ui.hideAlert('modalAsignacionAlert');

    if (!formAsignacion.checkValidity()) {
      formAsignacion.classList.add('was-validated');
      return;
    }
    if (!esAdmin) {
      TI.ui.showAlert('pageAlert', 'Solo el administrador puede registrar asignaciones.', 'danger');
      return;
    }

    const payload = {
      equipoCodigo: selectEquipo.value,
      empleadoId: Number(selectEmpleado.value),
      fechaEntrega: inputEntrega.value,
      fechaPrevista: inputPrevista.value,
      obsEntrega: document.getElementById('obsEntrega').value.trim(),
    };

    try {
      const asignacion = await TI.data.createAsignacion(payload);
      modalAsignacion.hide();
      await cargarTabla();
      await cargarCatalogos();
      TI.ui.showAlert(
        'pageAlert',
        `Equipo ${asignacion.equipoCodigo} asignado correctamente a ${asignacion.empleadoNombre}.`,
        'success'
      );
    } catch (err) {
      TI.ui.showAlert('modalAsignacionAlert', err.message, 'danger', { timeout: 0, scroll: false });
    }
  }

  async function abrirDevolucion(id) {
    if (!esAdmin) {
      TI.ui.showAlert('pageAlert', 'Solo el administrador puede registrar devoluciones.', 'danger');
      return;
    }
    try {
      const asignacion = await TI.data.getAsignacion(id);
      if (!asignacion.activa) {
        TI.ui.showAlert('pageAlert', 'Esta asignación ya fue devuelta.', 'warning');
        return;
      }
      devolviendoId = asignacion.id;
      const form = formDevolucion;
      form.reset();
      form.classList.remove('was-validated');
      TI.ui.hideAlert('modalDevolucionAlert');
      document.getElementById('devolucionInfo').innerHTML =
        `Devolver <strong>${esc(asignacion.equipoCodigo)}</strong> asignado a ` +
        `<strong>${esc(asignacion.empleadoNombre)}</strong> (entrega: ${esc(
          TI.utils.formatDate(asignacion.fechaEntrega)
        )}).`;
      inputDevolucion.min = asignacion.fechaEntrega;
      inputDevolucion.max = TI.utils.hoyLocal();
      modalDevolucion.show();
    } catch (err) {
      TI.ui.showAlert('pageAlert', err.message, 'danger', { timeout: 0 });
    }
  }

  async function registrarDevolucion(event) {
    event.preventDefault();
    TI.ui.hideAlert('pageAlert');
    TI.ui.hideAlert('modalDevolucionAlert');

    if (!formDevolucion.checkValidity()) {
      formDevolucion.classList.add('was-validated');
      return;
    }
    if (!esAdmin) {
      TI.ui.showAlert('pageAlert', 'Solo el administrador puede registrar devoluciones.', 'danger');
      return;
    }

    try {
      const asignacion = await TI.data.devolverAsignacion(devolviendoId, {
        fechaDevolucion: inputDevolucion.value,
        obsDevolucion: document.getElementById('obsDevolucion').value.trim(),
      });
      modalDevolucion.hide();
      await cargarTabla();
      await cargarCatalogos();
      TI.ui.showAlert(
        'pageAlert',
        `Equipo ${asignacion.equipoCodigo} devuelto. Vuelve a estar disponible si está operativo.`,
        'success'
      );
    } catch (err) {
      TI.ui.showAlert('modalDevolucionAlert', err.message, 'danger', {
        timeout: 0,
        scroll: false,
      });
    }
  }

  async function verDetalle(id) {
    try {
      const a = await TI.data.getAsignacion(id);
      document.getElementById('detalleBody').innerHTML = `
        <dl class="row mb-0">
          <dt class="col-5">Equipo</dt><dd class="col-7"><strong>${esc(a.equipoCodigo)}</strong><br>
            <span class="small text-muted">${esc(a.equipoDescripcion)}</span></dd>
          <dt class="col-5">Responsable</dt><dd class="col-7">${esc(a.empleadoDetalle)}</dd>
          <dt class="col-5">Entrega</dt><dd class="col-7">${esc(TI.utils.formatDate(a.fechaEntrega))}</dd>
          <dt class="col-5">Devolución prevista</dt><dd class="col-7">${esc(
            TI.utils.formatDate(a.fechaPrevista)
          )}</dd>
          <dt class="col-5">Devolución</dt><dd class="col-7">${
            a.fechaDevolucion ? esc(TI.utils.formatDate(a.fechaDevolucion)) : '— (asignación activa)'
          }</dd>
          <dt class="col-5">Estado</dt><dd class="col-7">${TI.ui.asignacionBadge(a.activa)}</dd>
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
      TI.ui.showAlert('pageAlert', err.message, 'danger', { timeout: 0 });
    }
  }

  async function actualizarStats() {
    const stats = await TI.data.stats();
    document.getElementById('statDisponibles').textContent = stats.asignaciones.disponibles;
    document.getElementById('statAsignados').textContent = stats.asignaciones.asignados;
    document.getElementById('statActivas').textContent = stats.asignaciones.activas;
    document.getElementById('statDevueltas').textContent = stats.asignaciones.devueltas;
  }
})(window);
