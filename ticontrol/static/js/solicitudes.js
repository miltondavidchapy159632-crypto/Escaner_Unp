/**
 * Sistema de Control TI — mis equipos y solicitudes de soporte (Fase C)
 * ----------------------------------------------------------------------------
 * Gestiona las secciones:
 *  - "mis-equipos" (exclusiva de Solicitante): asignaciones activas del usuario.
 *  - "solicitudes" (Administrador, Técnico y Solicitante): reporte de fallas,
 *    asignación de técnico, seguimiento y resolución.
 * ----------------------------------------------------------------------------
 */

(function (window) {
  'use strict';

  const TI = window.TI;
  const sesion = TI.auth.get();
  if (!sesion) return;

  const esc = TI.utils.escapeHtml;
  const esAdmin = TI.auth.isAdmin();
  const esTecnico = TI.auth.isTecnico();
  const esSolicitante = TI.auth.isSolicitante();

  let tablaMisEquipos = null;
  let tablaSolicitudes = null;
  let solicitudes = [];
  let solicitudEnGestion = null;
  let consultaIntervenciones = 0;
  let conectado = false;

  const solModalEl = document.getElementById('solModal');
  const solModal = solModalEl ? new bootstrap.Modal(solModalEl) : null;
  const solForm = document.getElementById('solForm');
  const solSelectEquipo = document.getElementById('solEquipo');

  const gestModalEl = document.getElementById('solModalGestion');
  const gestModal = gestModalEl ? new bootstrap.Modal(gestModalEl) : null;
  const gestForm = document.getElementById('solGestionForm');
  const gestEstado = document.getElementById('solGestionEstado');
  const gestTecnico = document.getElementById('solGestionTecnico');
  const gestIntervencionGroup = document.getElementById('solGestionIntervencionGroup');
  const gestIntervencion = document.getElementById('solGestionIntervencion');
  const gestIntervencionAyuda = document.getElementById('solGestionIntervencionAyuda');
  const gestSubmit = gestForm?.querySelector('button[type="submit"]');

  function prioridadBadge(label) {
    if (label === 'Alta') return '<span class="pill pill-coral">Alta</span>';
    if (label === 'Media') return '<span class="pill pill-ambar">Media</span>';
    return '<span class="pill pill-gris">Baja</span>';
  }

  function estadoBadge(label) {
    if (label === 'Resuelta') return '<span class="pill pill-menta">Resuelta</span>';
    if (label === 'En proceso') return '<span class="pill pill-azul">En proceso</span>';
    if (label === 'Cancelada') return '<span class="pill pill-gris">Cancelada</span>';
    return '<span class="pill pill-ambar">Pendiente</span>';
  }

  async function cargarMisEquipos() {
    if (!esSolicitante) return;
    const datos = await TI.data.listMisEquipos();
    if (!tablaMisEquipos) {
      tablaMisEquipos = new DataTable('#meqTabla', {
        data: datos,
        columns: [
          { data: 'equipoCodigo', render: (d) => `<strong>${esc(d)}</strong>` },
          { data: 'equipoDescripcion', render: (d) => esc(d || '—') },
          { data: 'facultadNombre', render: (d) => esc(d || '—') },
          { data: 'fechaEntrega', render: (d) => esc(TI.utils.formatDate(d)) },
          { data: 'fechaPrevista', render: (d) => esc(d ? TI.utils.formatDate(d) : 'Sin fecha') },
          {
            data: null,
            orderable: false,
            searchable: false,
            render: (_, __, row) =>
              `<button class="btn btn-sm btn-outline-warning btn-reportar-equipo" data-codigo="${esc(row.equipoCodigo)}">
                <i class="bi bi-life-preserver me-1"></i>Reportar falla</button>`,
          },
        ],
        order: [[3, 'desc']],
        language: {
          search: 'Buscar:',
          lengthMenu: 'Mostrar _MENU_ registros',
          info: 'Mostrando _START_–_END_ de _TOTAL_ equipos',
          infoEmpty: 'No tienes equipos asignados actualmente',
          zeroRecords: 'No se encontraron equipos',
          paginate: { first: 'Primero', last: 'Último', next: 'Siguiente', previous: 'Anterior' },
        },
      });
    } else {
      tablaMisEquipos.clear().rows.add(datos).draw();
    }
  }

  function accionesSolicitud(row) {
    const botones = [];
    if (esSolicitante && row.estadoCodigo === 'PENDIENTE') {
      botones.push(
        `<button class="btn btn-sm btn-outline-danger btn-sol-cancelar" data-id="${esc(row.id)}" title="Cancelar solicitud">
          <i class="bi bi-x-circle"></i></button>`
      );
    }
    if ((esAdmin || esTecnico) && row.estadoCodigo !== 'RESUELTA' && row.estadoCodigo !== 'CANCELADA') {
      botones.push(
        `<button class="btn btn-sm btn-outline-primary btn-sol-gestionar" data-id="${esc(row.id)}" title="Gestionar solicitud">
          <i class="bi bi-sliders"></i></button>`
      );
      botones.push(
        `<a class="btn btn-sm btn-outline-warning" href="panel.html?seccion=mantenimiento&equipo=${encodeURIComponent(
          row.equipoCodigo
        )}&solicitud=${Number(row.id)}" title="Registrar mantenimiento">
          <i class="bi bi-tools"></i></a>`
      );
    }
    return botones.join(' ') || '<span class="text-muted small">—</span>';
  }

  async function cargarSolicitudes(params) {
    solicitudes = await TI.data.listSolicitudes();

    if (!tablaSolicitudes) {
      tablaSolicitudes = new DataTable('#solTabla', {
        data: solicitudes,
        columns: [
          { data: 'id', render: (d) => `#${esc(d)}` },
          { data: 'equipoCodigo', render: (d) => `<strong>${esc(d)}</strong>` },
          { data: 'facultadNombre', render: (d) => esc(d || '—') },
          { data: 'solicitanteNombre', render: (d) => esc(d || '—') },
          { data: 'descripcion', render: (d) => esc(d || '—') },
          { data: 'prioridad', render: (d) => prioridadBadge(d) },
          { data: 'estado', render: (d) => estadoBadge(d) },
          { data: 'tecnicoAsignadoNombre', render: (d) => esc(d || 'Sin asignar') },
          {
            data: null,
            orderable: false,
            searchable: false,
            render: (_, __, row) => accionesSolicitud(row),
          },
        ],
        order: [[0, 'desc']],
        language: {
          search: 'Buscar:',
          lengthMenu: 'Mostrar _MENU_ registros',
          info: 'Mostrando _START_–_END_ de _TOTAL_ solicitudes',
          infoEmpty: 'Sin solicitudes registradas',
          zeroRecords: 'No se encontraron solicitudes',
          paginate: { first: 'Primero', last: 'Último', next: 'Siguiente', previous: 'Anterior' },
        },
      });
    } else {
      tablaSolicitudes.clear().rows.add(solicitudes).draw();
    }

    const equipoParam = params && typeof params.get === 'function' ? params.get('equipo') : '';
    if (equipoParam && (esSolicitante || esAdmin)) {
      await abrirModalNuevaSolicitud(equipoParam);
    }
  }

  async function poblarEquiposSolicitud(codigoPreseleccionado) {
    if (!solSelectEquipo) return;
    const lista = (await TI.data.listEquipos()).filter(
      (item) => item.estadoCodigo !== 'DADO_DE_BAJA'
    );
    const ayuda = document.getElementById('solEquipoAyuda');
    if (ayuda) {
      ayuda.textContent = esSolicitante
        ? 'Puede reportar equipos de su facultad.'
        : 'Puede reportar cualquier equipo registrado.';
    }
    const placeholder = lista.length
      ? 'Seleccione un equipo…'
      : esSolicitante
        ? 'No hay equipos disponibles en su facultad.'
        : 'No hay equipos disponibles.';
    const opciones = [`<option value="">${placeholder}</option>`];
    lista.forEach((item) => {
      const codigo = item.equipoCodigo || item.codigo;
      const desc = item.equipoDescripcion || item.descripcion || '';
      const facultad = item.facultadNombre || '—';
      opciones.push(
        `<option value="${esc(codigo)}">${esc(codigo)} — ${esc(desc)} · ${esc(facultad)}</option>`
      );
    });
    solSelectEquipo.innerHTML = opciones.join('');
    if (codigoPreseleccionado) {
      solSelectEquipo.value = TI.utils.normalizeCode(codigoPreseleccionado);
    }
  }

  async function abrirModalNuevaSolicitud(codigoPreseleccionado) {
    if (!solModal || !solForm) return;
    TI.ui.hideAlert('solModalAlert');
    solForm.reset();
    solForm.classList.remove('was-validated');
    await poblarEquiposSolicitud(codigoPreseleccionado);
    solModal.show();
  }

  async function guardarSolicitud(event) {
    event.preventDefault();
    TI.ui.hideAlert('solAlert');
    TI.ui.hideAlert('solModalAlert');

    if (!solForm.checkValidity()) {
      solForm.classList.add('was-validated');
      return;
    }

    try {
      const creada = await TI.data.createSolicitud({
        equipoCodigo: solSelectEquipo.value,
        prioridad: document.getElementById('solPrioridad').value,
        descripcion: document.getElementById('solDescripcion').value.trim(),
      });
      solModal.hide();
      TI.ui.showAlert('solAlert', `Solicitud #${creada.id} registrada correctamente.`, 'success');
      await cargarSolicitudes();
    } catch (err) {
      TI.ui.showAlert('solModalAlert', err.message, 'danger', { timeout: 0, scroll: false });
    }
  }

  async function cancelarSolicitud(id) {
    try {
      await TI.data.updateSolicitud(id, { estado: 'Cancelada' });
      TI.ui.showAlert('solAlert', `Solicitud #${id} cancelada.`, 'info');
      await cargarSolicitudes();
    } catch (err) {
      TI.ui.showAlert('solAlert', err.message, 'danger', { timeout: 0 });
    }
  }

  async function cargarIntervencionesParaResolver() {
    const consulta = ++consultaIntervenciones;
    const solicitud = solicitudEnGestion;
    const resolviendo = gestEstado.value === 'Resuelta';
    gestIntervencionGroup.classList.toggle('d-none', !resolviendo);
    gestIntervencion.disabled = true;
    gestIntervencion.replaceChildren(new Option('Seleccione una intervención…', ''));
    gestIntervencionAyuda.textContent = '';
    if (!resolviendo || !solicitud) return;

    gestIntervencionAyuda.textContent = 'Cargando intervenciones…';
    try {
      const registros = await TI.data.listMantenimientos({
        search: solicitud.equipoCodigo,
        tecnico: esAdmin ? gestTecnico.value : sesion.username,
      });
      if (consulta !== consultaIntervenciones) return;

      const opciones = registros.filter((registro) => {
        if (registro.equipoCodigo !== solicitud.equipoCodigo || registro.resultadoCodigo === 'EN_REPARACION') {
          return false;
        }
        if (registro.solicitudOrigenId) return registro.solicitudOrigenId === solicitud.id;
        // Si hubo un ingreso vinculado, la reparación final se registra después.
        return !solicitud.mantenimientoId || registro.id > solicitud.mantenimientoId;
      });
      for (const registro of opciones) {
        const fecha = TI.utils.formatDate(registro.fecha);
        const tecnico = registro.tecnicoNombre || registro.tecnico;
        const etiqueta = `#${registro.id} · ${fecha} · ${registro.tipo} · ${registro.resultado} · ${tecnico}`;
        gestIntervencion.add(new Option(etiqueta, registro.id));
      }
      gestIntervencion.disabled = opciones.length === 0;
      gestIntervencionAyuda.textContent = opciones.length
        ? ''
        : 'Registre la intervención final en Mantenimiento y vuelva a abrir la solicitud.';
    } catch (_) {
      if (consulta !== consultaIntervenciones) return;
      gestIntervencionAyuda.textContent = 'No se pudieron cargar las intervenciones. Vuelva a abrir la solicitud para reintentar.';
    }
  }

  async function abrirGestion(id) {
    const sol = solicitudes.find((s) => Number(s.id) === Number(id));
    if (!sol || !gestModal || gestSubmit.disabled) return;
    solicitudEnGestion = sol;
    TI.ui.hideAlert('solGestionAlert');
    document.getElementById('solGestionInfo').textContent =
      `#${sol.id} · ${sol.equipoCodigo} — ${sol.descripcion} · Facultad: ${sol.facultadNombre || '—'}`;
    const opcionesEstado = [`<option value="${esc(sol.estado)}">${esc(sol.estado)}</option>`];
    if (sol.estadoCodigo === 'PENDIENTE') {
      opcionesEstado.push('<option value="En proceso">En proceso</option>');
    }
    if (sol.estadoCodigo === 'EN_PROCESO' || (esAdmin && sol.estadoCodigo === 'PENDIENTE')) {
      opcionesEstado.push('<option value="Resuelta">Resuelta</option>');
    }
    if (esAdmin && sol.estadoCodigo !== 'CANCELADA') {
      opcionesEstado.push('<option value="Cancelada">Cancelada</option>');
    }
    gestEstado.innerHTML = opcionesEstado.join('');
    gestEstado.value = sol.estado;
    cargarIntervencionesParaResolver();

    const grupoTec = document.getElementById('solGestionTecnicoGroup');
    if (esAdmin && grupoTec && gestTecnico) {
      grupoTec.classList.remove('d-none');
      const tecnicoFijo = Boolean(sol.mantenimientoId && sol.tecnicoAsignado);
      const tecnicos = sol.facultadId && !tecnicoFijo
        ? await TI.data.listTecnicos({ facultad: sol.facultadId })
        : [];
      if (solicitudEnGestion !== sol) return;
      const opcionesTecnicos = [...tecnicos];
      if (
        sol.tecnicoAsignado &&
        !opcionesTecnicos.some((t) => t.username === sol.tecnicoAsignado)
      ) {
        opcionesTecnicos.push({
          username: sol.tecnicoAsignado,
          nombre: sol.tecnicoAsignadoNombre || sol.tecnicoAsignado,
        });
      }
      const opts = ['<option value="">Sin asignar</option>'];
      opcionesTecnicos.forEach((t) => {
        opts.push(`<option value="${esc(t.username)}">${esc(t.nombre || t.username)}</option>`);
      });
      gestTecnico.innerHTML = opts.join('');
      gestTecnico.value = sol.tecnicoAsignado || '';
      gestTecnico.dataset.inicial = sol.tecnicoAsignado || '';
      gestTecnico.disabled = tecnicoFijo;
    } else if (grupoTec) {
      grupoTec.classList.add('d-none');
    }
    gestModal.show();
  }

  async function guardarGestion(event) {
    event.preventDefault();
    if (!solicitudEnGestion || gestSubmit.disabled) return;
    TI.ui.hideAlert('solGestionAlert');

    const id = solicitudEnGestion.id;
    const payload = { estado: gestEstado.value };
    if (esAdmin && gestTecnico.value !== (gestTecnico.dataset.inicial || '')) {
      payload.tecnicoAsignado = gestTecnico.value || null;
    }
    if (payload.estado === 'Resuelta') {
      if (!gestIntervencion.value) {
        TI.ui.showAlert('solGestionAlert', 'Seleccione una intervención final.', 'warning', { timeout: 0 });
        return;
      }
      payload.mantenimientoId = Number(gestIntervencion.value);
    }

    gestSubmit.disabled = true;
    try {
      await TI.data.updateSolicitud(id, payload);
    } catch (err) {
      TI.ui.showAlert('solGestionAlert', err.message, 'danger', { timeout: 0, scroll: false });
      return;
    } finally {
      gestSubmit.disabled = false;
    }

    gestModal.hide();
    TI.ui.showAlert('solAlert', `Solicitud #${id} actualizada.`, 'success');
    await cargarSolicitudes().catch((err) => {
      TI.ui.showAlert('solAlert', `Solicitud #${id} actualizada. No se pudo recargar la lista: ${err.message}`, 'warning');
    });
  }

  function conectarEventos() {
    if (conectado) return;
    conectado = true;

    const btnNueva = document.getElementById('solBtnNueva');
    if (btnNueva) {
      btnNueva.addEventListener('click', () => abrirModalNuevaSolicitud(''));
    }
    if (solForm) solForm.addEventListener('submit', guardarSolicitud);
    if (gestForm) {
      gestForm.addEventListener('submit', guardarGestion);
      gestEstado.addEventListener('change', cargarIntervencionesParaResolver);
      gestTecnico.addEventListener('change', cargarIntervencionesParaResolver);
    }

    const meqTbody = document.querySelector('#meqTabla tbody');
    if (meqTbody) {
      meqTbody.addEventListener('click', (event) => {
        const btn = event.target.closest('.btn-reportar-equipo');
        if (!btn) return;
        const url = new URL(window.location.href);
        url.searchParams.set('seccion', 'solicitudes');
        url.searchParams.set('equipo', btn.dataset.codigo);
        window.history.pushState({ seccion: 'solicitudes' }, '', url.toString());
        TI.panel.mostrar('solicitudes');
      });
    }

    const solTbody = document.querySelector('#solTabla tbody');
    if (solTbody) {
      solTbody.addEventListener('click', (event) => {
        const btnCancelar = event.target.closest('.btn-sol-cancelar');
        if (btnCancelar) {
          cancelarSolicitud(btnCancelar.dataset.id);
          return;
        }
        const btnGest = event.target.closest('.btn-sol-gestionar');
        if (btnGest) {
          abrirGestion(btnGest.dataset.id).catch((err) => {
            TI.ui.showAlert('solAlert', err.message, 'danger', { timeout: 0 });
          });
        }
      });
    }
  }

  conectarEventos();

  if (TI.panel && typeof TI.panel.registrar === 'function') {
    TI.panel.registrar('mis-equipos', () => cargarMisEquipos());
    TI.panel.registrar('solicitudes', (params) => cargarSolicitudes(params));

    const actual = TI.panel.seccionActual();
    if (actual === 'mis-equipos') cargarMisEquipos();
    if (actual === 'solicitudes') cargarSolicitudes(TI.panel.params());
  }
})(window);
