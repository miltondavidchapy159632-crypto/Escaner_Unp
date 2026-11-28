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
  if (!sesion || TI.auth.isSolicitante()) return;

  const esAdmin = TI.auth.isAdmin();
  const esc = TI.utils.escapeHtml;
  const form = document.getElementById('manForm');
  const modal = new bootstrap.Modal(document.getElementById('manModal'));
  const modalDetalle = new bootstrap.Modal(document.getElementById('manModalDetalle'));
  const selectEquipo = document.getElementById('manEquipo');
  const infoEquipo = document.getElementById('manEquipoInfo');
  const selectTecnico = document.getElementById('manTecnico');
  const selectResultado = document.getElementById('manResultado');
  const selectSolicitud = document.getElementById('manSolicitud');
  const inputFecha = document.getElementById('manFecha');
  const inputDescripcion = document.getElementById('manDescripcion');
  const btnNuevo = document.getElementById('manBtnNuevo');
  const btnSubmit = form.querySelector('button[type="submit"]');
  const inputBuscar = document.getElementById('manBuscar');
  const btnLimpiarBuscar = document.getElementById('manBuscarLimpiar');
  const filtroFacultad = document.getElementById('manFiltroFacultad');

  let tabla = null;
  let mantenimientos = [];
  let equiposCatalogo = [];
  let solicitudesAbiertas = [];
  let consultaTecnicos = 0;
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
    if (selectResultado) {
      const optBaja = Array.from(selectResultado.options).find(
        (o) => o.value === 'Dado de baja'
      );
      if (optBaja) {
        optBaja.disabled = true;
        optBaja.textContent = 'Dado de baja (solo administrador)';
      }
    }
  }

  function poblarSolicitudesEquipo(codigo) {
    if (!selectSolicitud) return;
    const norm = TI.utils.normalizeCode(codigo);
    const candidatas = solicitudesAbiertas.filter((s) => {
      if (norm && TI.utils.normalizeCode(s.equipoCodigo) !== norm) return false;
      if (!esAdmin && s.tecnicoAsignado && s.tecnicoAsignado !== sesion.username) {
        return false;
      }
      return true;
    });
    const opts = ['<option value="">Ninguna (intervención directa)</option>'];
    candidatas.forEach((s) => {
      const resumen = String(s.descripcion || '').slice(0, 60);
      opts.push(
        `<option value="${Number(s.id)}">#${Number(s.id)} · ${esc(s.equipoCodigo)} (${esc(
          s.prioridad
        )}) — ${esc(resumen)}</option>`
      );
    });
    selectSolicitud.innerHTML = opts.join('');
  }

  async function actualizarInfoEquipo() {
    if (!infoEquipo) return;
    const codigo = TI.utils.normalizeCode(selectEquipo.value);
    const consulta = ++consultaTecnicos;
    poblarSolicitudesEquipo(codigo);
    const eq = equiposCatalogo.find((e) => TI.utils.normalizeCode(e.codigo) === codigo);
    if (!eq) {
      infoEquipo.classList.add('d-none');
      infoEquipo.innerHTML = '';
      if (esAdmin) {
        selectTecnico.innerHTML = '<option value="">Seleccione…</option>';
        selectTecnico.disabled = true;
      }
      return;
    }

    const partes = [
      `Estado actual: ${TI.ui.estadoBadge(eq.estado)}`,
      `Facultad: ${esc(eq.facultadNombre || '—')}`,
    ];
    if (eq.asignacionActiva) {
      partes.push(
        '<span class="text-warning-emphasis ms-2"><i class="bi bi-person-check me-1"></i>Asignado actualmente (no admite baja sin devolución)</span>'
      );
    }
    infoEquipo.innerHTML = partes.join('');
    infoEquipo.classList.remove('d-none');

    if (!esAdmin) {
      selectTecnico.value = sesion.username;
      selectTecnico.disabled = true;
      return;
    }

    const tecnicoPrevio = selectTecnico.value;
    selectTecnico.innerHTML = '<option value="">Cargando técnicos…</option>';
    selectTecnico.disabled = true;
    try {
      const tecnicos = eq.facultadId
        ? await TI.data.listTecnicos({ facultad: eq.facultadId })
        : [];
      if (consulta !== consultaTecnicos || TI.utils.normalizeCode(selectEquipo.value) !== codigo) {
        return;
      }
      const opciones = ['<option value="">Seleccione…</option>'];
      tecnicos.forEach((t) => {
        opciones.push(`<option value="${esc(t.username)}">${esc(t.nombre)}</option>`);
      });
      selectTecnico.innerHTML = opciones.join('');
      if (tecnicoPrevio && tecnicos.some((t) => t.username === tecnicoPrevio)) {
        selectTecnico.value = tecnicoPrevio;
      }
      selectTecnico.disabled = false;
      selectTecnico.removeAttribute('title');
    } catch (err) {
      if (consulta !== consultaTecnicos) return;
      selectTecnico.innerHTML = '<option value="">No se pudieron cargar los técnicos</option>';
      selectTecnico.disabled = false;
      TI.ui.showAlert('manModalAlert', `No se pudieron cargar los técnicos: ${err.message}`, 'danger', {
        timeout: 0,
        scroll: false,
      });
    }
  }

  async function alCambiarSolicitud() {
    if (!selectSolicitud || !inputDescripcion) return;
    const solId = Number(selectSolicitud.value);
    if (!solId) return;
    const sol = solicitudesAbiertas.find((s) => Number(s.id) === solId);
    if (!sol) return;
    if (!selectEquipo.value && sol.equipoCodigo) {
      selectEquipo.value = TI.utils.normalizeCode(sol.equipoCodigo);
      await actualizarInfoEquipo();
      selectSolicitud.value = String(solId);
    }
    if (!inputDescripcion.value.trim() && sol.descripcion) {
      inputDescripcion.value = `Atención a solicitud #${sol.id}: ${sol.descripcion}`;
    }
  }

  async function manejarParams(params) {
    const equipo = TI.utils.normalizeCode(params && params.get('equipo'));
    const solicitudId = params && params.get('solicitud') ? Number(params.get('solicitud')) : null;
    if (!equipo && !solicitudId) return;
    prepararNuevo();
    if (equipo) {
      if (Array.from(selectEquipo.options).some((o) => o.value === equipo)) {
        selectEquipo.value = equipo;
        await actualizarInfoEquipo();
      } else {
        TI.ui.showAlert(
          'manAlert',
          `El equipo ${equipo} no está disponible para una nueva intervención.`,
          'warning'
        );
        return;
      }
    }
    if (solicitudId && selectSolicitud) {
      if (Array.from(selectSolicitud.options).some((o) => Number(o.value) === solicitudId)) {
        selectSolicitud.value = String(solicitudId);
        await alCambiarSolicitud();
      }
    }
    modal.show();
  }

  async function cargarCatalogos() {
    consultaTecnicos += 1;
    const [equipos, solicitudes] = await Promise.all([
      TI.data.listEquipos(),
      TI.data.listSolicitudes().catch(() => []),
    ]);
    equiposCatalogo = equipos;
    solicitudesAbiertas = (solicitudes || []).filter(
      (s) =>
        (s.estadoCodigo === 'PENDIENTE' || s.estadoCodigo === 'EN_PROCESO') &&
        !s.mantenimientoId
    );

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

    selectTecnico.innerHTML = '<option value="">Seleccione…</option>';
    selectTecnico.disabled = true;
    selectTecnico.removeAttribute('title');
  }

  async function cargarTabla() {
    mantenimientos = await TI.data.listMantenimientos();

    if (!tabla) {
      tabla = new DataTable('#manTabla', {
        data: mantenimientos,
        layout: {
          topStart: 'pageLength',
          topEnd: null,
          bottomStart: 'info',
          bottomEnd: 'paging',
        },
        searchDelay: 250,
        columns: [
          { data: 'fecha', render: TI.utils.dateCell, searchable: false },
          {
            data: 'equipoCodigo',
            render: (d, type, row) => {
              if (type === 'filter') {
                return `${d || ''} ${row.equipoDescripcion || ''}`;
              }
              if (type !== 'display') return d;
              return `<strong>${esc(d)}</strong>`;
            },
          },
          {
            name: 'facultad',
            data: 'facultadNombre',
            render: (d, type, row) => {
              if (type === 'filter') return `${row.facultadId || ''} ${d || ''}`.trim();
              if (type !== 'display') return d;
              return esc(d || '—');
            },
          },
          { data: 'tecnicoNombre', render: (d) => esc(d) },
          { name: 'tipo', data: 'tipo', render: (d) => esc(d) },
          {
            data: 'descripcion',
            render: (d) => {
              const texto = String(d || '');
              return esc(texto.length > 60 ? `${texto.slice(0, 60)}…` : texto);
            },
          },
          { name: 'resultado', data: 'resultado', render: (d) => TI.ui.estadoBadge(d) },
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
        infoCallback: (settings, start, end, max, total) => {
          const visibles = total;
          if (!visibles) return 'Sin intervenciones para mostrar';
          const etiqueta = visibles === 1 ? 'intervención' : 'intervenciones';
          const extra = max !== visibles ? ` (de ${max} en total)` : '';
          return `Mostrando ${start}–${end} de ${visibles} ${etiqueta}${extra}`;
        },
        language: {
          search: 'Buscar:',
          lengthMenu: 'Mostrar _MENU_ registros',
          info: 'Mostrando _START_–_END_ de _TOTAL_ intervenciones',
          infoEmpty: 'Sin intervenciones para mostrar',
          infoFiltered: ' (de _MAX_ en total)',
          zeroRecords: 'No se encontraron intervenciones',
          paginate: { first: 'Primero', last: 'Último', next: 'Siguiente', previous: 'Anterior' },
        },
      });
      if (inputBuscar.value.trim()) {
        tabla.search(inputBuscar.value.trim());
      }
      if (filtroFacultad && filtroFacultad.value) {
        tabla.column('facultad:name').search(filtroFacultad.value).draw();
      }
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
      tabla.column('tipo:name').search(event.target.value).draw();
    });
    document.getElementById('manFiltroResultado').addEventListener('change', (event) => {
      if (!tabla) return;
      tabla.column('resultado:name').search(event.target.value).draw();
    });
    if (filtroFacultad) {
      filtroFacultad.addEventListener('change', (event) => {
        if (!tabla) return;
        tabla.column('facultad:name').search(event.target.value).draw();
      });
    }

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

    btnNuevo.addEventListener('click', prepararNuevo);
    selectEquipo.addEventListener('change', actualizarInfoEquipo);
    if (selectSolicitud) {
      selectSolicitud.addEventListener('change', alCambiarSolicitud);
    }
    form.addEventListener('submit', registrar);

    document.querySelector('#manTabla tbody').addEventListener('click', (event) => {
      const btn = event.target.closest('.btn-ver');
      if (btn) verDetalle(Number(btn.dataset.id));
    });
  }

  function prepararNuevo() {
    consultaTecnicos += 1;
    form.reset();
    form.classList.remove('was-validated');
    TI.ui.hideAlert('manModalAlert');
    const hoy = TI.utils.hoyLocal();
    inputFecha.max = hoy;
    inputFecha.value = hoy;
    if (infoEquipo) {
      infoEquipo.classList.add('d-none');
      infoEquipo.innerHTML = '';
    }
    poblarSolicitudesEquipo('');
    if (esAdmin) {
      selectTecnico.innerHTML = '<option value="">Seleccione…</option>';
      selectTecnico.disabled = true;
    } else {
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
      descripcion: inputDescripcion.value.trim(),
      observaciones: document.getElementById('manObservaciones').value.trim(),
      resultado: selectResultado.value,
    };
    const solId = selectSolicitud ? Number(selectSolicitud.value) : 0;
    if (solId) {
      payload.solicitudId = solId;
    }

    if (btnSubmit) btnSubmit.disabled = true;
    try {
      const registro = await TI.data.createMantenimiento(payload);
      modal.hide();
      await cargarTabla();
      await cargarCatalogos();
      const extraSol = registro.solicitudOrigenId
        ? ` Solicitud #${registro.solicitudOrigenId} actualizada.`
        : '';
      TI.ui.showAlert(
        'manAlert',
        `Intervención registrada. Estado de ${registro.equipoCodigo} actualizado a "${registro.resultado}".${extraSol}`,
        'success'
      );
    } catch (err) {
      TI.ui.showAlert('manModalAlert', err.message, 'danger', {
        timeout: 0,
        scroll: false,
      });
    } finally {
      if (btnSubmit) btnSubmit.disabled = false;
    }
  }

  async function verDetalle(id) {
    try {
      const m = await TI.data.getMantenimiento(id);
      const filaSolicitud = m.solicitudOrigenId
        ? `<dt class="col-5">Solicitud asociada</dt><dd class="col-7"><strong>#${Number(
            m.solicitudOrigenId
          )}</strong></dd>`
        : '';
      document.getElementById('manDetalleBody').innerHTML = `
        <dl class="row mb-0">
          <dt class="col-5">Equipo</dt><dd class="col-7"><strong>${esc(m.equipoCodigo)}</strong><br>
            <span class="small text-muted">${esc(m.equipoDescripcion)}</span></dd>
          <dt class="col-5">Facultad</dt><dd class="col-7">${esc(m.facultadNombre || '—')}</dd>
          <dt class="col-5">Fecha</dt><dd class="col-7">${esc(TI.utils.formatDate(m.fecha))}</dd>
          <dt class="col-5">Técnico</dt><dd class="col-7">${esc(m.tecnicoNombre)}</dd>
          <dt class="col-5">Tipo</dt><dd class="col-7">${esc(m.tipo)}</dd>
          ${filaSolicitud}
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
