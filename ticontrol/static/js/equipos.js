/**
 * Sistema de Control TI — equipos.js (pantalla única)
 * ----------------------------------------------------------------------------
 * Sección de inventario conectada a la API de Django a través de TI.data.
 * El administrador crea y edita equipos; el técnico solo consulta e imprime
 * etiquetas. La sección se refresca cada vez que el panel la muestra.
 * ----------------------------------------------------------------------------
 */

(function (window) {
  'use strict';

  const TI = window.TI;
  const sesion = TI.auth.get();
  if (!sesion) return;

  const esAdmin = TI.auth.isAdmin();
  const esc = TI.utils.escapeHtml;

  const form = document.getElementById('eqForm');
  const modal = new bootstrap.Modal(document.getElementById('eqModal'));
  const modalDetalle = new bootstrap.Modal(document.getElementById('eqModalDetalle'));
  const tituloModal = document.getElementById('eqModalTitulo');
  const btnNuevo = document.getElementById('eqBtnNuevo');
  const btnImprimirEtiqueta = document.getElementById('eqBtnEtiqueta');

  let equipos = [];
  let tabla = null;
  let editandoCodigo = null;
  let fichaActual = null;
  let conectado = false;

  async function init() {
    conectarEventos();
    if (!TI.panel || TI.panel.seccionActual() === 'equipos') {
      await cargarTabla();
      btnNuevo.disabled = false;
      await manejarParams(TI.panel ? TI.panel.params() : new URLSearchParams(window.location.search));
    }
  }

  init().catch((err) => {
    console.error(err);
    TI.ui.showAlert('eqAlert', `No se pudo cargar el inventario: ${err.message}`, 'danger', {
      timeout: 0,
    });
  });

  if (TI.panel && typeof TI.panel.registrar === 'function') {
    TI.panel.registrar('equipos', async (params) => {
      await cargarTabla();
      btnNuevo.disabled = false;
      await manejarParams(params);
    });
  }

  async function manejarParams(params) {
    const codigo = params && params.get('codigo');
    if (codigo) {
      await verFicha(codigo);
    }
  }

  async function cargarTabla() {
    equipos = await TI.data.listEquipos();

    if (!tabla) {
      tabla = new DataTable('#eqTabla', {
        data: equipos,
        columns: [
          { data: 'codigo', render: (d) => `<strong>${esc(d)}</strong>` },
          { data: 'tipo', render: (d) => esc(d) },
          { data: 'marca', render: (d) => esc(d) },
          { data: 'modelo', render: (d) => esc(d) },
          { data: 'serie', render: (d) => esc(d) },
          { data: 'fechaAdquisicion', render: TI.utils.dateCell },
          { data: 'estado', render: (d) => TI.ui.estadoBadge(d) },
          {
            data: null,
            orderable: false,
            searchable: false,
            render: (_, __, row) => acciones(row),
          },
        ],
        order: [[0, 'asc']],
        language: {
          search: 'Buscar:',
          lengthMenu: 'Mostrar _MENU_ registros',
          info: 'Mostrando _START_–_END_ de _TOTAL_ equipos',
          infoEmpty: 'Sin registros',
          zeroRecords: 'No se encontraron equipos',
          paginate: { first: 'Primero', last: 'Último', next: 'Siguiente', previous: 'Anterior' },
        },
      });
    } else {
      tabla.clear().rows.add(equipos).draw();
    }

    actualizarStats();
  }

  function acciones(row) {
    const codigo = esc(row.codigo);
    const ver = `<button class="btn btn-sm btn-outline-info btn-ver" data-codigo="${codigo}" title="Ver ficha">
        <i class="bi bi-eye"></i></button>`;
    const etiqueta = ` <button class="btn btn-sm btn-outline-primary btn-etiqueta"
        data-codigo="${codigo}" title="Imprimir etiqueta Code128">
        <i class="bi bi-printer"></i></button>`;
    if (!esAdmin) return ver + etiqueta;
    return (
      ver +
      etiqueta +
      ` <button class="btn btn-sm btn-outline-warning btn-editar" data-codigo="${codigo}" title="Editar">
         <i class="bi bi-pencil"></i></button>`
    );
  }

  function conectarEventos() {
    if (conectado) return;
    conectado = true;

    document.getElementById('eqFiltroEstado').addEventListener('change', (event) => {
      if (!tabla) return;
      tabla.column(6).search(event.target.value).draw();
    });

    btnNuevo.addEventListener('click', prepararNuevo);
    form.addEventListener('submit', guardar);
    btnImprimirEtiqueta.addEventListener('click', () => imprimirEtiqueta(fichaActual));

    document.querySelector('#eqTabla tbody').addEventListener('click', (event) => {
      const btnVer = event.target.closest('.btn-ver');
      const btnEtiqueta = event.target.closest('.btn-etiqueta');
      const btnEditar = event.target.closest('.btn-editar');
      if (btnVer) verFicha(btnVer.dataset.codigo);
      if (btnEtiqueta) imprimirDesdeCodigo(btnEtiqueta.dataset.codigo);
      if (btnEditar) abrirEdicion(btnEditar.dataset.codigo);
    });
  }

  function prepararNuevo() {
    editandoCodigo = null;
    tituloModal.textContent = 'Registrar nuevo equipo';
    TI.ui.hideAlert('eqModalAlert');
    form.reset();
    form.classList.remove('was-validated');
    document.getElementById('eqCodigo').disabled = false;
    document.getElementById('eqFecha').max = TI.utils.hoyLocal();
    document.getElementById('eqEstado').value = 'Operativo';
  }

  async function guardar(event) {
    event.preventDefault();
    TI.ui.hideAlert('eqAlert');
    TI.ui.hideAlert('eqModalAlert');

    if (!form.checkValidity()) {
      form.classList.add('was-validated');
      return;
    }

    const payload = {
      codigo: TI.utils.normalizeCode(document.getElementById('eqCodigo').value),
      tipo: document.getElementById('eqTipo').value,
      marca: document.getElementById('eqMarca').value.trim(),
      modelo: document.getElementById('eqModelo').value.trim(),
      serie: document.getElementById('eqSerie').value.trim(),
      fechaAdquisicion: document.getElementById('eqFecha').value,
      estado: document.getElementById('eqEstado').value,
      ubicacion: document.getElementById('eqUbicacion').value.trim(),
      observaciones: document.getElementById('eqObservaciones').value.trim(),
    };

    try {
      if (editandoCodigo) {
        await TI.data.updateEquipo(editandoCodigo, payload);
        TI.ui.showAlert('eqAlert', `Equipo ${payload.codigo} actualizado correctamente.`, 'success');
      } else {
        await TI.data.createEquipo(payload);
        TI.ui.showAlert('eqAlert', `Equipo ${payload.codigo} registrado correctamente.`, 'success');
      }
      modal.hide();
      await cargarTabla();
    } catch (err) {
      TI.ui.showAlert('eqModalAlert', err.message, 'danger', { timeout: 0, scroll: false });
    }
  }

  async function verFicha(codigo) {
    TI.ui.hideAlert('eqAlert');
    try {
      const ficha = await TI.data.getFichaEquipo(codigo);
      const eq = ficha.equipo;
      const activa = ficha.asignacionActiva;
      const historial = ficha.historial;

      const asignacionHtml = activa
        ? `<dl class="row mb-0">
             <dt class="col-5">Responsable</dt><dd class="col-7">${esc(activa.empleadoDetalle)}</dd>
             <dt class="col-5">Entrega</dt><dd class="col-7">${esc(TI.utils.formatDate(activa.fechaEntrega))}</dd>
             <dt class="col-5">Devolución prevista</dt><dd class="col-7">${esc(TI.utils.formatDate(activa.fechaPrevista))}</dd>
           </dl>`
        : '<p class="text-muted mb-0">Sin asignación activa.</p>';

      const historialHtml = historial.length
        ? `<ul class="list-group list-group-flush">
             ${historial
               .map(
                 (m) => `<li class="list-group-item px-0 d-flex justify-content-between align-items-start gap-2">
                   <span>
                     <strong>${esc(TI.utils.formatDate(m.fecha))}</strong> · ${esc(m.tipo)}
                     <span class="d-block small text-muted">${esc(m.tecnicoNombre)}</span>
                   </span>
                   ${TI.ui.estadoBadge(m.resultado)}
                 </li>`
               )
               .join('')}
           </ul>`
        : '<p class="text-muted mb-0">Sin mantenimientos registrados.</p>';

      fichaActual = eq;
      btnImprimirEtiqueta.disabled = false;
      document.getElementById('eqDetalleBody').innerHTML = `
        <dl class="row mb-3">
          <dt class="col-5">Código</dt><dd class="col-7"><strong>${esc(eq.codigo)}</strong></dd>
          <dt class="col-5">Tipo</dt><dd class="col-7">${esc(eq.tipo)}</dd>
          <dt class="col-5">Marca / Modelo</dt><dd class="col-7">${esc(eq.marca)} ${esc(eq.modelo)}</dd>
          <dt class="col-5">Serie</dt><dd class="col-7">${esc(eq.serie)}</dd>
          <dt class="col-5">Adquisición</dt><dd class="col-7">${esc(TI.utils.formatDate(eq.fechaAdquisicion))}</dd>
          <dt class="col-5">Estado</dt><dd class="col-7">${TI.ui.estadoBadge(eq.estado)}</dd>
          <dt class="col-5">Ubicación</dt><dd class="col-7">${esc(eq.ubicacion || '—')}</dd>
          <dt class="col-5">Observaciones</dt><dd class="col-7">${esc(eq.observaciones || '—')}</dd>
        </dl>
        <h3 class="h6"><i class="bi bi-person-check me-1"></i>Asignación actual</h3>
        <div class="mb-3">${asignacionHtml}</div>
        <h3 class="h6"><i class="bi bi-clock-history me-1"></i>Historial de mantenimiento</h3>
        ${historialHtml}`;
      modalDetalle.show();
    } catch (err) {
      fichaActual = null;
      btnImprimirEtiqueta.disabled = true;
      TI.ui.showAlert('eqAlert', err.message, 'danger', { timeout: 0 });
    }
  }

  async function imprimirDesdeCodigo(codigo) {
    try {
      const equipo = await TI.data.getEquipo(codigo);
      imprimirEtiqueta(equipo);
    } catch (err) {
      TI.ui.showAlert('eqAlert', `No se pudo preparar la etiqueta: ${err.message}`, 'danger', {
        timeout: 0,
      });
    }
  }

  function imprimirEtiqueta(equipo) {
    if (!equipo) {
      TI.ui.showAlert('eqAlert', 'Abra la ficha de un equipo antes de imprimir su etiqueta.', 'warning');
      return;
    }
    try {
      TI.labels.print(equipo);
    } catch (err) {
      TI.ui.showAlert('eqAlert', err.message, 'danger', { timeout: 0 });
    }
  }

  async function abrirEdicion(codigo) {
    try {
      const eq = await TI.data.getEquipo(codigo);
      editandoCodigo = eq.codigo;
      tituloModal.textContent = `Editar equipo ${eq.codigo}`;
      document.getElementById('eqCodigo').value = eq.codigo;
      document.getElementById('eqCodigo').disabled = true;
      document.getElementById('eqTipo').value = eq.tipo;
      document.getElementById('eqMarca').value = eq.marca;
      document.getElementById('eqModelo').value = eq.modelo;
      document.getElementById('eqSerie').value = eq.serie;
      document.getElementById('eqFecha').value = eq.fechaAdquisicion;
      document.getElementById('eqFecha').max = TI.utils.hoyLocal();
      document.getElementById('eqEstado').value = eq.estado;
      document.getElementById('eqUbicacion').value = eq.ubicacion || '';
      document.getElementById('eqObservaciones').value = eq.observaciones || '';
      TI.ui.hideAlert('eqModalAlert');
      form.classList.remove('was-validated');
      modal.show();
    } catch (err) {
      TI.ui.showAlert('eqAlert', err.message, 'danger', { timeout: 0 });
    }
  }

  function actualizarStats() {
    const contar = (estado) => equipos.filter((e) => e.estado === estado).length;
    document.getElementById('eqStatsTotal').textContent = equipos.length;
    document.getElementById('eqStatsOperativos').textContent = contar('Operativo');
    document.getElementById('eqStatsReparacion').textContent = contar('En reparación');
    document.getElementById('eqStatsBaja').textContent = contar('Dado de baja');
  }
})(window);
