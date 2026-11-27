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
  if (!sesion || TI.auth.isSolicitante()) return;

  const esAdmin = TI.auth.isAdmin();
  const esc = TI.utils.escapeHtml;

  const form = document.getElementById('eqForm');
  const modal = new bootstrap.Modal(document.getElementById('eqModal'));
  const modalDetalle = new bootstrap.Modal(document.getElementById('eqModalDetalle'));
  const tituloModal = document.getElementById('eqModalTitulo');
  const btnNuevo = document.getElementById('eqBtnNuevo');
  const btnImprimirEtiqueta = document.getElementById('eqBtnEtiqueta');
  const inputBuscar = document.getElementById('eqBuscar');
  const btnLimpiarBuscar = document.getElementById('eqBuscarLimpiar');
  const tableWrap = document.getElementById('eqTableWrap');
  const cargando = document.getElementById('eqCargando');
  const emptyState = document.getElementById('eqEmptyState');
  const emptyTitulo = document.getElementById('eqEmptyTitulo');
  const emptyTexto = document.getElementById('eqEmptyTexto');
  const emptyLimpiar = document.getElementById('eqEmptyLimpiar');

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
    cargando.classList.remove('d-none');
    try {
      equipos = await TI.data.listEquipos();

      if (!tabla) {
        tabla = new DataTable('#eqTabla', {
          data: equipos,
          layout: {
            topStart: 'pageLength',
            topEnd: null,
            bottomStart: 'info',
            bottomEnd: 'paging',
          },
          searchDelay: 250,
          drawCallback: actualizarEstadoVacio,
          columns: [
            {
              data: 'codigo',
              render: (d, type, row) => {
                if (type === 'filter') return `${d || ''} ${row.tipo || ''}`;
                if (type !== 'display') return d;
                return `
                  <div class="equipment-identity">
                    <strong>${esc(d)}</strong>
                    <span>${esc(row.tipo || 'Sin tipo')}</span>
                  </div>`;
              },
            },
            {
              data: 'marca',
              className: 'eq-col-secondary',
              render: (d, type, row) => {
                if (type === 'filter') {
                  return `${row.marca || ''} ${row.modelo || ''} ${row.serie || ''}`;
                }
                if (type !== 'display') return d;
                return `
                  <div class="equipment-spec">
                    <strong>${esc(row.modelo || d || '—')}</strong>
                    <span>${esc(d || '—')} · ${esc(row.serie || 'Sin serie')}</span>
                  </div>`;
              },
            },
            {
              data: 'fechaAdquisicion',
              className: 'eq-col-secondary',
              render: TI.utils.dateCell,
              searchable: false,
            },
            {
              name: 'estado',
              data: 'estado',
              render: (d) => TI.ui.estadoBadge(d),
            },
            {
              data: null,
              orderable: false,
              searchable: false,
              className: 'text-end',
              render: (_, __, row) => acciones(row),
            },
          ],
          order: [[0, 'asc']],
          infoCallback: (settings, start, end, max, total) => {
            if (!total) return 'Sin equipos para mostrar';
            const etiqueta = total === 1 ? 'equipo' : 'equipos';
            const extra = max !== total ? ` (de ${max} en total)` : '';
            return `Mostrando ${start}–${end} de ${total} ${etiqueta}${extra}`;
          },
          language: {
            search: 'Buscar:',
            lengthMenu: 'Mostrar _MENU_ registros',
            info: 'Mostrando _START_–_END_ de _TOTAL_ equipos',
            infoEmpty: 'Sin equipos para mostrar',
            infoFiltered: ' (de _MAX_ en total)',
            zeroRecords: 'No se encontraron equipos',
            paginate: { first: 'Primero', last: 'Último', next: 'Siguiente', previous: 'Anterior' },
          },
        });
        if (inputBuscar.value.trim()) {
          tabla.search(inputBuscar.value.trim()).draw();
        }
        if (document.getElementById('eqFiltroEstado').value) {
          tabla.column('estado:name').search(document.getElementById('eqFiltroEstado').value).draw();
        }
      } else {
        tabla.clear().rows.add(equipos).draw();
      }

      actualizarStats();
    } finally {
      cargando.classList.add('d-none');
      actualizarEstadoVacio();
    }
  }

  function actualizarEstadoVacio() {
    if (!tabla || !tableWrap || !emptyState) return;
    const sinDatos = equipos.length === 0;
    const sinResultados = !sinDatos && tabla.rows({ search: 'applied' }).count() === 0;
    const vacio = sinDatos || sinResultados;

    tableWrap.classList.toggle('is-empty', vacio);
    emptyState.classList.toggle('d-none', !vacio);
    emptyTitulo.textContent = sinDatos ? 'No hay equipos registrados' : 'Ningún equipo coincide con los filtros';
    emptyTexto.textContent = sinDatos
      ? 'Registra el primer equipo para comenzar el inventario.'
      : 'Prueba con otro código o limpia la búsqueda y el filtro de estado.';
    emptyLimpiar.classList.toggle('d-none', sinDatos);
  }

  function acciones(row) {
    const codigo = esc(row.codigo);
    const ver = `<button class="btn btn-sm btn-outline-info btn-ver" data-codigo="${codigo}"
        title="Ver ficha de ${codigo}" aria-label="Ver ficha de ${codigo}">
        <i class="bi bi-eye" aria-hidden="true"></i></button>`;
    const etiqueta = `<button class="btn btn-sm btn-outline-primary btn-etiqueta" data-codigo="${codigo}"
        title="Imprimir etiqueta de ${codigo}" aria-label="Imprimir etiqueta de ${codigo}">
        <i class="bi bi-printer" aria-hidden="true"></i></button>`;
    if (!esAdmin) return `<div class="table-actions">${ver}${etiqueta}</div>`;
    const editar = `<button class="btn btn-sm btn-outline-warning btn-editar" data-codigo="${codigo}"
        title="Editar ${codigo}" aria-label="Editar ${codigo}">
        <i class="bi bi-pencil" aria-hidden="true"></i></button>`;
    return `<div class="table-actions">${ver}${etiqueta}${editar}</div>`;
  }

  function conectarEventos() {
    if (conectado) return;
    conectado = true;

    document.getElementById('eqFiltroEstado').addEventListener('change', (event) => {
      if (!tabla) return;
      tabla.column('estado:name').search(event.target.value).draw();
    });

    const aplicarBusqueda = () => {
      if (!tabla) return;
      tabla.search(inputBuscar.value.trim()).draw();
    };

    inputBuscar.addEventListener('input', aplicarBusqueda);
    inputBuscar.addEventListener('keydown', (event) => {
      if (event.key === 'Escape') {
        inputBuscar.value = '';
        aplicarBusqueda();
      }
    });
    btnLimpiarBuscar.addEventListener('click', () => {
      inputBuscar.value = '';
      aplicarBusqueda();
      inputBuscar.focus();
    });
    emptyLimpiar.addEventListener('click', () => {
      inputBuscar.value = '';
      document.getElementById('eqFiltroEstado').value = '';
      if (tabla) {
        tabla.search('').column('estado:name').search('').draw();
      }
      inputBuscar.focus();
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
        ? `<dl class="eq-detail-list">
             <div><dt>Responsable</dt><dd>${esc(activa.empleadoDetalle)}</dd></div>
             <div><dt>Entrega</dt><dd>${esc(TI.utils.formatDate(activa.fechaEntrega))}</dd></div>
             <div><dt>Devolución prevista</dt><dd>${esc(TI.utils.formatDate(activa.fechaPrevista))}</dd></div>
           </dl>`
        : `<div class="eq-detail-empty"><i class="bi bi-person-x" aria-hidden="true"></i>Sin asignación activa.</div>`;

      const historialHtml = historial.length
        ? `<ul class="eq-history">
             ${historial
               .map(
                 (m) => `<li class="eq-history-item">
                   <span class="eq-history-icon"><i class="bi bi-tools" aria-hidden="true"></i></span>
                   <div class="eq-history-copy">
                     <strong>${esc(m.tipo)}</strong>
                     <span>${esc(TI.utils.formatDate(m.fecha))} · ${esc(m.tecnicoNombre)}</span>
                   </div>
                   ${TI.ui.estadoBadge(m.resultado)}
                 </li>`
               )
               .join('')}
           </ul>`
        : `<div class="eq-detail-empty"><i class="bi bi-clock-history" aria-hidden="true"></i>Sin mantenimientos registrados.</div>`;

      fichaActual = eq;
      btnImprimirEtiqueta.disabled = false;
      document.getElementById('eqModalDetalleTitulo').textContent = `Ficha de ${eq.codigo}`;
      document.getElementById('eqDetalleBody').innerHTML = `
        <div class="eq-detail-summary">
          <span class="eq-detail-symbol"><i class="bi bi-hdd-stack" aria-hidden="true"></i></span>
          <div class="eq-detail-identity">
            <span>Código de identificación</span>
            <h3>${esc(eq.codigo)}</h3>
            <p>${esc(eq.tipo)} · ${esc(eq.marca)} ${esc(eq.modelo)}</p>
          </div>
          ${TI.ui.estadoBadge(eq.estado)}
        </div>

        <div class="eq-detail-grid">
          <section class="eq-detail-card">
            <h4><i class="bi bi-info-circle me-1" aria-hidden="true"></i>Información general</h4>
            <dl class="eq-detail-list">
              <div><dt>Tipo</dt><dd>${esc(eq.tipo)}</dd></div>
              <div><dt>Marca / modelo</dt><dd>${esc(eq.marca)} ${esc(eq.modelo)}</dd></div>
              <div><dt>Número de serie</dt><dd>${esc(eq.serie)}</dd></div>
              <div><dt>Adquisición</dt><dd>${esc(TI.utils.formatDate(eq.fechaAdquisicion))}</dd></div>
              <div><dt>Ubicación</dt><dd>${esc(eq.ubicacion || '—')}</dd></div>
            </dl>
            <div class="eq-detail-notes">
              <span>Observaciones</span>
              <p>${esc(eq.observaciones || 'Sin observaciones registradas.')}</p>
            </div>
          </section>

          <div class="d-grid gap-3">
            <section class="eq-detail-card">
              <h4><i class="bi bi-person-check me-1" aria-hidden="true"></i>Asignación actual</h4>
              ${asignacionHtml}
            </section>
            <section class="eq-detail-card">
              <h4><i class="bi bi-clock-history me-1" aria-hidden="true"></i>Historial de mantenimiento</h4>
              ${historialHtml}
            </section>
          </div>
        </div>`;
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
