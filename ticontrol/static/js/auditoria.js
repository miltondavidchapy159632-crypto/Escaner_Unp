/**
 * Sistema de Control TI — auditoria.js (solo Administrador)
 * ----------------------------------------------------------------------------
 * Bitácora unificada de trazabilidad y control patrimonial:
 *  - Eventos consolidados de los módulos de negocio.
 *  - Usuarios con sus accesos, dispositivos, IP y acciones.
 *  - Detalle por usuario con sesiones y actividad paginadas.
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
  let eventosConectado = false;

  const usuariosEstado = {
    pagina: 1,
    tamano: 20,
    total: 0,
    tieneAnterior: false,
    tieneSiguiente: false,
    cargando: false,
    cargado: false,
  };

  const modalEstado = {
    username: '',
    sesiones: { pagina: 1, total: 0, tieneAnterior: false, tieneSiguiente: false },
    actividad: { pagina: 1, total: 0, tieneAnterior: false, tieneSiguiente: false },
  };

  function moduloBadge(modulo, label) {
    const mapa = {
      auth: 'pill-iris',
      perfil: 'pill-azul',
      equipo: 'pill-iris',
      asignacion: 'pill-azul',
      devolucion: 'pill-menta',
      mantenimiento: 'pill-ambar',
      solicitud: 'pill-coral',
      usuario: 'pill-gris',
      facultad: 'pill-gris',
      auditoria: 'pill-iris',
      sistema: 'pill-gris',
    };
    const clave = String(modulo || '').toLowerCase();
    return `<span class="pill ${mapa[clave] || 'pill-gris'}">${esc(label || modulo || '—')}</span>`;
  }

  function rolBadge(rol, label) {
    const mapa = {
      ADMIN: 'pill-iris',
      TECNICO: 'pill-azul',
      SOLICITANTE: 'pill-menta',
    };
    return `<span class="pill ${mapa[rol] || 'pill-gris'}">${esc(label || rol || '—')}</span>`;
  }

  function estadoUsuario(activo) {
    return activo
      ? '<span class="pill pill-menta">Activo</span>'
      : '<span class="pill pill-gris">Inactivo</span>';
  }

  function estadoSesion(estado) {
    const mapa = {
      ACTIVA: 'pill-menta',
      CERRADA: 'pill-gris',
      EXPIRADA: 'pill-ambar',
    };
    return `<span class="pill ${mapa[estado] || 'pill-gris'}">${esc(estado || '—')}</span>`;
  }

  function origenBadge(origen, label) {
    const mapa = {
      WEB: 'pill-azul',
      FLUTTER_ANDROID: 'pill-iris',
      FLUTTER_WINDOWS: 'pill-iris',
      FLUTTER_WEB: 'pill-iris',
      API: 'pill-gris',
      DESCONOCIDO: 'pill-gris',
    };
    return `<span class="pill ${mapa[origen] || 'pill-gris'}">${esc(label || origen || '—')}</span>`;
  }

  function resultadoBadge(resultado, label) {
    const mapa = {
      EXITO: 'pill-menta',
      FALLO: 'pill-coral',
      BLOQUEADO: 'pill-ambar',
    };
    return `<span class="pill ${mapa[resultado] || 'pill-gris'}">${esc(label || resultado || '—')}</span>`;
  }

  function fechaHora(valor) {
    if (!valor) return '—';
    const texto = String(valor);
    const partes = texto.split('T');
    const fecha = TI.utils.formatDate(partes[0]);
    const hora = (partes[1] || '').slice(0, 5);
    return hora ? `${fecha} ${hora}` : fecha;
  }

  function duracion(segundos) {
    if (segundos === null || segundos === undefined || segundos === '') return '—';
    const total = Number(segundos);
    if (!Number.isFinite(total) || total < 0) return '—';
    if (total < 60) return `${total}s`;
    const minutos = Math.floor(total / 60);
    if (minutos < 60) return `${minutos}m ${total % 60}s`;
    return `${Math.floor(minutos / 60)}h ${minutos % 60}m`;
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

  async function cargarEventos() {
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

  function pintarResumenUsuarios(resumen) {
    const r = resumen || {};
    const total = document.getElementById('audUsuariosKpiTotal');
    const activos = document.getElementById('audUsuariosKpiActivos');
    const acciones = document.getElementById('audUsuariosKpiAcciones');
    if (total) total.textContent = String(r.totalUsuarios || 0);
    if (activos) activos.textContent = String(r.conSesionActiva || 0);
    if (acciones) acciones.textContent = String(r.accionesPeriodo || 0);
  }

  function leerFiltrosUsuarios() {
    const params = {
      page: usuariosEstado.pagina,
      pageSize: usuariosEstado.tamano,
    };
    const search = (document.getElementById('audUsuariosBuscar') || {}).value || '';
    const rol = (document.getElementById('audUsuariosRol') || {}).value || '';
    const activo = (document.getElementById('audUsuariosActivo') || {}).value || '';
    const desde = (document.getElementById('audUsuariosDesde') || {}).value || '';
    const hasta = (document.getElementById('audUsuariosHasta') || {}).value || '';
    if (search.trim()) params.search = search.trim();
    if (rol) params.rol = rol;
    if (activo) params.activo = activo;
    if (desde) params.desde = desde;
    if (hasta) params.hasta = hasta;
    return params;
  }

  function pintarTablaUsuarios(filas) {
    const tbody = document.querySelector('#audUsuariosTabla tbody');
    if (!tbody) return;
    if (!filas.length) {
      tbody.innerHTML =
        '<tr><td colspan="13" class="text-center text-muted py-4">' +
        'No se encontraron usuarios para los filtros seleccionados.</td></tr>';
      return;
    }
    tbody.innerHTML = filas
      .map((u) => {
        const username = String(u.username || '');
        return `
          <tr>
            <td><strong>${esc(username)}</strong></td>
            <td>${esc(u.nombre || '—')}</td>
            <td>${rolBadge(u.rol, u.rolLabel)}</td>
            <td>${esc(u.facultad || '—')}</td>
            <td>${estadoUsuario(Boolean(u.activo))}</td>
            <td>${fechaHora(u.ultimoAcceso)}</td>
            <td>${fechaHora(u.ultimaActividad)}</td>
            <td>${esc(u.ultimaIp || '—')}</td>
            <td>${esc(u.ultimoDispositivo || 'Desconocido')}</td>
            <td class="text-end">${Number(u.sesionesActivas || 0)}</td>
            <td class="text-end">${Number(u.acciones || 0)}</td>
            <td>${esc(u.ultimaAccion || 'Sin actividad')}</td>
            <td class="text-end">
              <button class="btn btn-sm btn-outline-primary" type="button"
                      data-aud-ver="1" data-usuario="${esc(username)}"
                      aria-label="Ver actividad de ${esc(username)}">
                <i class="bi bi-eye me-1"></i>Ver
              </button>
            </td>
          </tr>`;
      })
      .join('');
  }

  function actualizarPaginacionUsuarios() {
    const info = document.getElementById('audUsuariosInfo');
    const prev = document.getElementById('audUsuariosPrev');
    const next = document.getElementById('audUsuariosNext');
    const total = usuariosEstado.total;
    const inicio = total === 0 ? 0 : (usuariosEstado.pagina - 1) * usuariosEstado.tamano + 1;
    const fin = Math.min(usuariosEstado.pagina * usuariosEstado.tamano, total);
    if (info) {
      info.textContent = total
        ? `Mostrando ${inicio}–${fin} de ${total} usuarios`
        : 'Sin usuarios para mostrar';
    }
    if (prev) prev.disabled = !usuariosEstado.tieneAnterior;
    if (next) next.disabled = !usuariosEstado.tieneSiguiente;
  }

  async function cargarUsuarios() {
    if (usuariosEstado.cargando) return;
    usuariosEstado.cargando = true;
    TI.ui.hideAlert('audUsuariosAlert');
    const btn = document.getElementById('audUsuariosBtnFiltrar');
    if (btn) btn.disabled = true;
    try {
      const data = await TI.data.getAuditoriaUsuarios(leerFiltrosUsuarios());
      usuariosEstado.cargado = true;
      usuariosEstado.total = Number(data.count || 0);
      usuariosEstado.tieneAnterior = Boolean(data.previous);
      usuariosEstado.tieneSiguiente = Boolean(data.next);
      pintarResumenUsuarios(data.resumen || {});
      pintarTablaUsuarios(Array.isArray(data.results) ? data.results : []);
      actualizarPaginacionUsuarios();
    } catch (err) {
      TI.ui.showAlert(
        'audUsuariosAlert',
        `No se pudieron cargar los usuarios: ${err.message}`,
        'danger',
        { timeout: 0 }
      );
    } finally {
      usuariosEstado.cargando = false;
      if (btn) btn.disabled = false;
    }
  }

  function pintarDetalleUsuario(usuario, resumen) {
    const u = usuario || {};
    const r = resumen || {};
    const titulo = document.getElementById('audUsuarioModalTitulo');
    const subtitulo = document.getElementById('audUsuarioModalSubtitulo');
    if (titulo) titulo.textContent = `Actividad de @${u.username || modalEstado.username}`;
    if (subtitulo) {
      subtitulo.textContent = [u.nombre, u.rolLabel, u.facultad].filter(Boolean).join(' · ');
    }
    const datos = document.getElementById('audUsuarioDatos');
    if (datos) {
      const campos = [
        ['Usuario', `@${u.username || modalEstado.username}`],
        ['Nombre', u.nombre || '—'],
        ['Correo', u.email || '—'],
        ['Rol', u.rolLabel || u.rol || '—'],
        ['Facultad', u.facultad || '—'],
        ['Estado', u.activo ? 'Activo' : 'Inactivo'],
        ['Registro', fechaHora(u.fechaRegistro)],
        ['Último acceso', fechaHora(u.ultimoAcceso)],
      ];
      datos.innerHTML = campos
        .map(
          ([etiqueta, valor]) => `
            <div class="col-sm-6 col-lg-3">
              <div class="border rounded p-2 h-100">
                <div class="text-muted small">${esc(etiqueta)}</div>
                <div class="fw-semibold text-break">${esc(valor)}</div>
              </div>
            </div>`
        )
        .join('');
    }
    const kpiSesiones = document.getElementById('audUsuarioKpiSesiones');
    const kpiActivas = document.getElementById('audUsuarioKpiActivas');
    const kpiAcciones = document.getElementById('audUsuarioKpiAcciones');
    if (kpiSesiones) kpiSesiones.textContent = String(r.sesiones || 0);
    if (kpiActivas) kpiActivas.textContent = String(r.sesionesActivas || 0);
    if (kpiAcciones) kpiAcciones.textContent = String(r.acciones || 0);
  }

  function pintarTablaSesiones(filas) {
    const tbody = document.querySelector('#audUsuarioSesionesTabla tbody');
    if (!tbody) return;
    if (!filas.length) {
      tbody.innerHTML =
        '<tr><td colspan="9" class="text-center text-muted py-3">' +
        'Sin sesiones registradas.</td></tr>';
      return;
    }
    tbody.innerHTML = filas
      .map(
        (s) => `
          <tr>
            <td>${fechaHora(s.iniciadaEn)}</td>
            <td>${fechaHora(s.cerradaEn)}</td>
            <td>${duracion(s.duracionSegundos)}</td>
            <td>${origenBadge(s.origen, s.origenLabel)}</td>
            <td>${esc(s.ip || '—')}</td>
            <td>${esc(s.dispositivo || '—')}</td>
            <td>${esc([s.navegador, s.sistemaOperativo].filter(Boolean).join(' · ') || '—')}</td>
            <td>${estadoSesion(s.estado)}</td>
            <td>${esc(s.motivoCierreLabel || '—')}</td>
          </tr>`
      )
      .join('');
  }

  function pintarTablaActividad(filas) {
    const tbody = document.querySelector('#audUsuarioActividadTabla tbody');
    if (!tbody) return;
    if (!filas.length) {
      tbody.innerHTML =
        '<tr><td colspan="8" class="text-center text-muted py-3">' +
        'Sin actividad registrada.</td></tr>';
      return;
    }
    tbody.innerHTML = filas
      .map(
        (e) => `
          <tr>
            <td>${fechaHora(e.fecha)}</td>
            <td>${moduloBadge(e.modulo, e.moduloLabel)}</td>
            <td>${esc(e.accionLabel || e.accion || '—')}</td>
            <td>${esc(e.referencia || '—')}</td>
            <td>${esc(e.detalle || '—')}</td>
            <td>${resultadoBadge(e.resultado, e.resultadoLabel)}</td>
            <td>${esc(e.ip || '—')}</td>
            <td>${esc(e.dispositivo || '—')}</td>
          </tr>`
      )
      .join('');
  }

  function actualizarPaginacionModal(tipo) {
    const estado = modalEstado[tipo];
    const prefijo = tipo === 'sesiones' ? 'audUsuarioSesiones' : 'audUsuarioActividad';
    const info = document.getElementById(`${prefijo}Info`);
    const prev = document.getElementById(`${prefijo}Prev`);
    const next = document.getElementById(`${prefijo}Next`);
    const inicio = estado.total === 0 ? 0 : (estado.pagina - 1) * 10 + 1;
    const fin = Math.min(estado.pagina * 10, estado.total);
    if (info) {
      info.textContent = estado.total
        ? `Mostrando ${inicio}–${fin} de ${estado.total}`
        : 'Sin registros';
    }
    if (prev) prev.disabled = !estado.tieneAnterior;
    if (next) next.disabled = !estado.tieneSiguiente;
  }

  async function cargarSesionesModal() {
    try {
      const params = { page: modalEstado.sesiones.pagina, pageSize: 10 };
      const estado = (document.getElementById('audUsuarioSesionesEstado') || {}).value || '';
      if (estado) params.estado = estado;
      const data = await TI.data.getAuditoriaSesiones(modalEstado.username, params);
      modalEstado.sesiones.total = Number(data.count || 0);
      modalEstado.sesiones.tieneAnterior = Boolean(data.previous);
      modalEstado.sesiones.tieneSiguiente = Boolean(data.next);
      pintarTablaSesiones(Array.isArray(data.results) ? data.results : []);
      actualizarPaginacionModal('sesiones');
    } catch (err) {
      TI.ui.showAlert(
        'audUsuarioModalAlert',
        `No se pudieron cargar las sesiones: ${err.message}`,
        'danger',
        { timeout: 0 }
      );
    }
  }

  async function cargarActividadModal() {
    try {
      const params = { page: modalEstado.actividad.pagina, pageSize: 10 };
      const modulo = (document.getElementById('audUsuarioActividadModulo') || {}).value || '';
      const resultado =
        (document.getElementById('audUsuarioActividadResultado') || {}).value || '';
      if (modulo) params.modulo = modulo;
      if (resultado) params.resultado = resultado;
      const data = await TI.data.getAuditoriaActividad(modalEstado.username, params);
      modalEstado.actividad.total = Number(data.count || 0);
      modalEstado.actividad.tieneAnterior = Boolean(data.previous);
      modalEstado.actividad.tieneSiguiente = Boolean(data.next);
      pintarTablaActividad(Array.isArray(data.results) ? data.results : []);
      actualizarPaginacionModal('actividad');
    } catch (err) {
      TI.ui.showAlert(
        'audUsuarioModalAlert',
        `No se pudo cargar la actividad: ${err.message}`,
        'danger',
        { timeout: 0 }
      );
    }
  }

  async function abrirUsuario(username) {
    modalEstado.username = username;
    modalEstado.sesiones = {
      pagina: 1,
      total: 0,
      tieneAnterior: false,
      tieneSiguiente: false,
    };
    modalEstado.actividad = {
      pagina: 1,
      total: 0,
      tieneAnterior: false,
      tieneSiguiente: false,
    };
    TI.ui.hideAlert('audUsuarioModalAlert');
    const modal = document.getElementById('audUsuarioModal');
    if (modal && window.bootstrap) {
      window.bootstrap.Modal.getOrCreateInstance(modal).show();
    }
    const titulo = document.getElementById('audUsuarioModalTitulo');
    if (titulo) titulo.textContent = `Actividad de @${username}`;
    const subtitulo = document.getElementById('audUsuarioModalSubtitulo');
    if (subtitulo) subtitulo.textContent = 'Cargando datos…';
    const datos = document.getElementById('audUsuarioDatos');
    if (datos) datos.innerHTML = '<div class="col-12 text-muted">Cargando datos del usuario…</div>';
    pintarTablaSesiones([]);
    pintarTablaActividad([]);

    try {
      const data = await TI.data.getAuditoriaUsuario(username);
      pintarDetalleUsuario(data.usuario || {}, data.resumen || {});
      await Promise.all([cargarSesionesModal(), cargarActividadModal()]);
    } catch (err) {
      TI.ui.showAlert(
        'audUsuarioModalAlert',
        `No se pudo cargar el detalle del usuario: ${err.message}`,
        'danger',
        { timeout: 0 }
      );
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
    if (eventosConectado) return;
    eventosConectado = true;
    const btnFiltrar = document.getElementById('audBtnFiltrar');
    const btnExportar = document.getElementById('audBtnExportarCsv');
    if (btnFiltrar) btnFiltrar.addEventListener('click', cargarEventos);
    if (btnExportar) btnExportar.addEventListener('click', exportarCsv);
  }

  function conectarUsuarios() {
    const btnFiltrar = document.getElementById('audUsuariosBtnFiltrar');
    const btnActualizar = document.getElementById('audUsuariosBtnActualizar');
    const buscar = document.getElementById('audUsuariosBuscar');
    const tamano = document.getElementById('audUsuariosPageSize');
    const prev = document.getElementById('audUsuariosPrev');
    const next = document.getElementById('audUsuariosNext');
    const tab = document.getElementById('audUsuariosTab');
    const tbody = document.querySelector('#audUsuariosTabla tbody');

    if (btnFiltrar) {
      btnFiltrar.addEventListener('click', () => {
        usuariosEstado.pagina = 1;
        cargarUsuarios();
      });
    }
    if (btnActualizar) {
      btnActualizar.addEventListener('click', () => cargarUsuarios());
    }
    if (buscar) {
      buscar.addEventListener('keydown', (event) => {
        if (event.key === 'Enter') {
          event.preventDefault();
          usuariosEstado.pagina = 1;
          cargarUsuarios();
        }
      });
    }
    if (tamano) {
      tamano.addEventListener('change', () => {
        usuariosEstado.tamano = Number(tamano.value) || 20;
        usuariosEstado.pagina = 1;
        cargarUsuarios();
      });
    }
    if (prev) {
      prev.addEventListener('click', () => {
        if (!usuariosEstado.tieneAnterior) return;
        usuariosEstado.pagina = Math.max(1, usuariosEstado.pagina - 1);
        cargarUsuarios();
      });
    }
    if (next) {
      next.addEventListener('click', () => {
        if (!usuariosEstado.tieneSiguiente) return;
        usuariosEstado.pagina += 1;
        cargarUsuarios();
      });
    }
    if (tab) {
      tab.addEventListener('shown.bs.tab', () => {
        if (!usuariosEstado.cargado) cargarUsuarios();
      });
    }
    if (tbody) {
      tbody.addEventListener('click', (event) => {
        const boton = event.target.closest('[data-aud-ver]');
        if (!boton) return;
        abrirUsuario(boton.getAttribute('data-usuario') || '');
      });
    }

    const sesionesFiltrar = document.getElementById('audUsuarioSesionesFiltrar');
    const sesionesPrev = document.getElementById('audUsuarioSesionesPrev');
    const sesionesNext = document.getElementById('audUsuarioSesionesNext');
    const actividadFiltrar = document.getElementById('audUsuarioActividadFiltrar');
    const actividadPrev = document.getElementById('audUsuarioActividadPrev');
    const actividadNext = document.getElementById('audUsuarioActividadNext');

    if (sesionesFiltrar) {
      sesionesFiltrar.addEventListener('click', () => {
        modalEstado.sesiones.pagina = 1;
        cargarSesionesModal();
      });
    }
    if (sesionesPrev) {
      sesionesPrev.addEventListener('click', () => {
        if (!modalEstado.sesiones.tieneAnterior) return;
        modalEstado.sesiones.pagina = Math.max(1, modalEstado.sesiones.pagina - 1);
        cargarSesionesModal();
      });
    }
    if (sesionesNext) {
      sesionesNext.addEventListener('click', () => {
        if (!modalEstado.sesiones.tieneSiguiente) return;
        modalEstado.sesiones.pagina += 1;
        cargarSesionesModal();
      });
    }
    if (actividadFiltrar) {
      actividadFiltrar.addEventListener('click', () => {
        modalEstado.actividad.pagina = 1;
        cargarActividadModal();
      });
    }
    if (actividadPrev) {
      actividadPrev.addEventListener('click', () => {
        if (!modalEstado.actividad.tieneAnterior) return;
        modalEstado.actividad.pagina = Math.max(1, modalEstado.actividad.pagina - 1);
        cargarActividadModal();
      });
    }
    if (actividadNext) {
      actividadNext.addEventListener('click', () => {
        if (!modalEstado.actividad.tieneSiguiente) return;
        modalEstado.actividad.pagina += 1;
        cargarActividadModal();
      });
    }
  }

  conectarEventos();
  conectarUsuarios();

  if (TI.panel && typeof TI.panel.registrar === 'function') {
    TI.panel.registrar('auditoria', () => {
      cargarEventos();
      if (usuariosEstado.cargado) cargarUsuarios();
    });
    if (TI.panel.seccionActual() === 'auditoria') {
      cargarEventos();
    }
  }
})(window);
