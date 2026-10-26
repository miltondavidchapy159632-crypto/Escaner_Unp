/**
 * Sistema de Control TI — mantenimiento.js (Fase 2)
 * ----------------------------------------------------------------------------
 * Conectado a la API mediante TI.data. Registrar una intervención actualiza
 * también el estado del equipo en el inventario.
 * ----------------------------------------------------------------------------
 */

(function (window) {
  'use strict';

  const TI = window.TI;
  const sesion = TI.auth.get();
  if (!sesion) return;

  const esc = TI.utils.escapeHtml;
  const form = document.getElementById('formMantenimiento');
  const modal = new bootstrap.Modal(document.getElementById('modalMantenimiento'));
  const modalDetalle = new bootstrap.Modal(document.getElementById('modalDetalle'));
  const selectEquipo = document.getElementById('equipo');
  const selectTecnico = document.getElementById('tecnico');
  const inputFecha = document.getElementById('fecha');
  const btnNuevo = document.getElementById('btnNuevo');

  let tabla = null;
  let mantenimientos = [];

  init().catch((err) => {
    console.error(err);
    TI.ui.showAlert('pageAlert', `No se pudo cargar el historial: ${err.message}`, 'danger', {
      timeout: 0,
    });
  });

  async function init() {
    conectarEventos();
    await cargarCatalogos();
    await cargarTabla();
    btnNuevo.disabled = false;

    const params = new URLSearchParams(window.location.search);
    const equipo = TI.utils.normalizeCode(params.get('equipo'));
    if (equipo) {
      prepararNuevo();
      if (Array.from(selectEquipo.options).some((o) => o.value === equipo)) {
        selectEquipo.value = equipo;
        modal.show();
      } else {
        TI.ui.showAlert(
          'pageAlert',
          `El equipo ${equipo} no está disponible para una nueva intervención.`,
          'warning'
        );
      }
    }
  }

  async function cargarCatalogos() {
    const [equipos, tecnicos] = await Promise.all([
      TI.data.listEquipos(),
      TI.data.listTecnicos(),
    ]);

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

    selectTecnico.innerHTML =
      '<option value="">Seleccione…</option>' +
      tecnicos
        .map((t) => `<option value="${esc(t.username)}">${esc(t.nombre)}</option>`)
        .join('');

    if (sesion.rol === 'tecnico') {
      // El backend también fuerza este valor; el bloqueo evita una selección
      // que sería sobrescrita silenciosamente al guardar.
      selectTecnico.disabled = true;
      selectTecnico.title = 'El técnico se asigna automáticamente según la sesión.';
    }
  }

  async function cargarTabla() {
    mantenimientos = await TI.data.listMantenimientos();

    if (!tabla) {
      tabla = new DataTable('#tablaMantenimientos', {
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
    document.getElementById('filtroTipo').addEventListener('change', (event) => {
      if (!tabla) return;
      tabla.column(3).search(event.target.value).draw();
    });
    document.getElementById('filtroResultado').addEventListener('change', (event) => {
      if (!tabla) return;
      tabla.column(5).search(event.target.value).draw();
    });

    btnNuevo.addEventListener('click', prepararNuevo);
    form.addEventListener('submit', registrar);

    document.querySelector('#tablaMantenimientos tbody').addEventListener('click', (event) => {
      const btn = event.target.closest('.btn-ver');
      if (btn) verDetalle(Number(btn.dataset.id));
    });
  }

  function prepararNuevo() {
    form.reset();
    form.classList.remove('was-validated');
    TI.ui.hideAlert('modalMantenimientoAlert');
    inputFecha.max = TI.utils.hoyLocal();
    if (sesion.rol === 'tecnico') {
      const opcion = Array.from(selectTecnico.options).find(
        (o) => o.value === sesion.username
      );
      if (opcion) selectTecnico.value = sesion.username;
    }
  }

  async function registrar(event) {
    event.preventDefault();
    TI.ui.hideAlert('pageAlert');
    TI.ui.hideAlert('modalMantenimientoAlert');

    if (!form.checkValidity()) {
      form.classList.add('was-validated');
      return;
    }

    const payload = {
      equipoCodigo: selectEquipo.value,
      fecha: inputFecha.value,
      tecnico: selectTecnico.value,
      tipo: document.getElementById('tipo').value,
      descripcion: document.getElementById('descripcion').value.trim(),
      observaciones: document.getElementById('observaciones').value.trim(),
      resultado: document.getElementById('resultado').value,
    };

    try {
      const registro = await TI.data.createMantenimiento(payload);
      modal.hide();
      await cargarTabla();
      await cargarCatalogos();
      TI.ui.showAlert(
        'pageAlert',
        `Intervención registrada. Estado de ${registro.equipoCodigo} actualizado a "${registro.resultado}".`,
        'success'
      );
    } catch (err) {
      TI.ui.showAlert('modalMantenimientoAlert', err.message, 'danger', {
        timeout: 0,
        scroll: false,
      });
    }
  }

  async function verDetalle(id) {
    try {
      const m = await TI.data.getMantenimiento(id);
      document.getElementById('detalleBody').innerHTML = `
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
      TI.ui.showAlert('pageAlert', err.message, 'danger', { timeout: 0 });
    }
  }

  async function actualizarStats() {
    const stats = await TI.data.stats();
    document.getElementById('statTotal').textContent = stats.mantenimientos.total;
    document.getElementById('statRevisiones').textContent = stats.mantenimientos.revisiones;
    document.getElementById('statReparaciones').textContent = stats.mantenimientos.reparaciones;
    document.getElementById('statOperativos').textContent = stats.mantenimientos.operativos;
  }
})(window);
