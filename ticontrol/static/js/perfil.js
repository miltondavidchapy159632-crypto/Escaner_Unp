/**
 * Sistema de Control TI — Mi perfil
 * ----------------------------------------------------------------------------
 * Una sola sección personal para todos los roles. El backend filtra siempre
 * por la sesión autenticada; el navegador solo decide cómo presentar los datos
 * que recibe. Incluye la autoedición de datos y el cambio de contraseña.
 * ----------------------------------------------------------------------------
 */

(function (window) {
  'use strict';

  const TI = window.TI;
  const sesion = TI.auth.get();
  if (!sesion) return;

  const esc = TI.utils.escapeHtml;
  const fmt = new Intl.NumberFormat('es-EC');
  const fmtFechaHora = new Intl.DateTimeFormat('es-EC', {
    dateStyle: 'medium',
    timeStyle: 'short',
  });

  const contenidoEl = document.getElementById('perfilContenido');
  const cargandoEl = document.getElementById('perfilCargando');
  if (!contenidoEl || !cargandoEl) return;

  const tarjetasEl = document.getElementById('perfilTarjetas');
  const bloquesEl = document.getElementById('perfilBloques');
  const facultadEl = document.getElementById('perfilFacultad');
  const accesosEl = document.getElementById('perfilAccesos');

  const editarModalEl = document.getElementById('perfilEditarModal');
  const editarForm = document.getElementById('perfilEditarForm');
  const editarModal =
    editarModalEl && window.bootstrap && window.bootstrap.Modal
      ? window.bootstrap.Modal.getOrCreateInstance(editarModalEl)
      : null;
  const editarBtn = document.getElementById('perfilBtnEditar');

  const passwordModalEl = document.getElementById('perfilPasswordModal');
  const passwordForm = document.getElementById('perfilPasswordForm');
  const passwordModal =
    passwordModalEl && window.bootstrap && window.bootstrap.Modal
      ? window.bootstrap.Modal.getOrCreateInstance(passwordModalEl)
      : null;

  const PARAMETROS_SECCION = ['codigo', 'equipo', 'solicitud', 'facultad', 'estado'];
  const ICONO_VALIDO = /^bi-[a-z0-9-]+$/;
  const TONOS = new Set(['iris', 'menta', 'ambar', 'azul', 'coral', 'gris']);
  let cargando = false;
  let perfilActual = null;

  function icono(valor, respaldo) {
    const texto = String(valor || '');
    return ICONO_VALIDO.test(texto) ? texto : respaldo || 'bi-activity';
  }

  function tono(valor) {
    const texto = String(valor || '');
    return TONOS.has(texto) ? texto : 'iris';
  }

  function iniciales(nombre) {
    const partes = String(nombre || '')
      .trim()
      .split(/\s+/)
      .filter(Boolean);
    return (
      partes
        .slice(0, 2)
        .map((parte) => parte.charAt(0))
        .join('')
        .toUpperCase() || '?'
    );
  }

  function fecha(valor) {
    return valor ? TI.utils.formatDate(valor) : '—';
  }

  function fechaHora(valor) {
    if (!valor) return 'Sin registro';
    const fechaObj = new Date(valor);
    if (Number.isNaN(fechaObj.getTime())) return '—';
    return fmtFechaHora.format(fechaObj);
  }

  function conFacultad(items) {
    return items.some((item) => item && item.facultadNombre);
  }

  function celdaFacultad(item, visible) {
    return visible ? `<td>${esc(item.facultadNombre || '—')}</td>` : '';
  }

  function badgeEstadoSolicitud(estado, codigo) {
    const mapa = {
      PENDIENTE: 'pill-ambar',
      EN_PROCESO: 'pill-azul',
      RESUELTA: 'pill-menta',
      CANCELADA: 'pill-gris',
    };
    return `<span class="pill ${mapa[codigo] || 'pill-gris'}">${esc(
      estado || codigo || '—'
    )}</span>`;
  }

  function badgePrioridad(prioridad) {
    const mapa = {
      Alta: 'pill-coral',
      Media: 'pill-ambar',
      Baja: 'pill-gris',
    };
    return `<span class="pill ${mapa[prioridad] || 'pill-gris'}">${esc(
      prioridad || 'Baja'
    )}</span>`;
  }

  function badgeResultado(resultado, codigo) {
    const mapa = {
      OPERATIVO: 'pill-menta',
      EN_REPARACION: 'pill-ambar',
      DADO_DE_BAJA: 'pill-gris',
      ACTIVA: 'pill-iris',
      DEVUELTA: 'pill-gris',
    };
    return `<span class="pill ${mapa[codigo] || 'pill-gris'}">${esc(
      resultado || codigo || '—'
    )}</span>`;
  }

  function estadoVacio(iconoValor, texto) {
    return `<div class="perfil-empty">
      <i class="bi ${icono(iconoValor, 'bi-inbox')}" aria-hidden="true"></i>
      <p class="mb-0">${esc(texto)}</p>
    </div>`;
  }

  function encabezadoBloque(titulo, subtitulo, accion) {
    return `<div class="perfil-bloque-head">
      <div>
        <h3 class="h6 mb-0">${esc(titulo)}</h3>
        <p class="perfil-bloque-sub mb-0">${esc(subtitulo || '')}</p>
      </div>
      ${accion || ''}
    </div>`;
  }

  function bloque(titulo, subtitulo, contenido, accion) {
    return `<section class="content-card p-3">
      ${encabezadoBloque(titulo, subtitulo, accion)}
      ${contenido}
    </section>`;
  }

  function accionSeccion(seccion, texto, iconoValor) {
    return `<a class="btn btn-sm btn-outline-secondary" href="panel.html?seccion=${seccion}"
      data-nav-seccion="${seccion}">
      <i class="bi ${icono(iconoValor, 'bi-arrow-right')} me-1"></i>${esc(texto)}
    </a>`;
  }

  function tablaEquipos(equipos) {
    if (!equipos.length) {
      return estadoVacio(
        'bi-laptop',
        'No tienes equipos asignados actualmente.'
      );
    }

    const mostrarFacultad = conFacultad(equipos);
    const filas = equipos
      .map((equipo) => {
        const vencida =
          equipo.fechaPrevista && equipo.fechaPrevista < TI.utils.hoyLocal();
        return `<tr>
          <td>
            <strong>${esc(equipo.equipoCodigo)}</strong>
            <div class="perfil-celda-sub">${esc(
              equipo.equipoDescripcion || 'Equipo'
            )}</div>
          </td>
          ${celdaFacultad(equipo, mostrarFacultad)}
          <td>${esc(fecha(equipo.fechaEntrega))}</td>
          <td>${esc(fecha(equipo.fechaPrevista))}</td>
          <td>
            <span class="pill ${
              vencida ? 'pill-coral' : 'pill-menta'
            }">${vencida ? 'Devolución vencida' : 'Activa'}</span>
          </td>
        </tr>`;
      })
      .join('');

    return `<div class="table-responsive">
      <table class="table table-sm align-middle perfil-tabla mb-0">
        <thead>
          <tr>
            <th>Equipo</th>
            ${mostrarFacultad ? '<th>Facultad</th>' : ''}
            <th>Entrega</th>
            <th>Devolución prevista</th>
            <th>Estado</th>
          </tr>
        </thead>
        <tbody>${filas}</tbody>
      </table>
    </div>`;
  }

  function tablaSolicitudes(solicitudes) {
    if (!solicitudes.length) {
      return estadoVacio(
        'bi-life-preserver',
        'No hay solicitudes para mostrar en este momento.'
      );
    }

    const mostrarFacultad = conFacultad(solicitudes);
    const filas = solicitudes
      .map(
        (solicitud) => `<tr>
          <td><strong>#${esc(solicitud.id)}</strong></td>
          <td>
            <strong>${esc(solicitud.equipoCodigo)}</strong>
            <div class="perfil-celda-sub">${esc(
              solicitud.equipoDescripcion || ''
            )}</div>
          </td>
          ${celdaFacultad(solicitud, mostrarFacultad)}
          <td>
            <span class="perfil-descripcion" title="${esc(
              solicitud.descripcion || ''
            )}">${esc(solicitud.descripcion || '—')}</span>
          </td>
          <td>${badgePrioridad(solicitud.prioridad)}</td>
          <td>${badgeEstadoSolicitud(
            solicitud.estado,
            solicitud.estadoCodigo
          )}</td>
          <td>${esc(solicitud.tecnicoAsignadoNombre || 'Sin asignar')}</td>
          <td>${esc(fecha(solicitud.creadoEn))}</td>
        </tr>`
      )
      .join('');

    return `<div class="table-responsive">
      <table class="table table-sm align-middle perfil-tabla mb-0">
        <thead>
          <tr>
            <th>#</th>
            <th>Equipo</th>
            ${mostrarFacultad ? '<th>Facultad</th>' : ''}
            <th>Descripción</th>
            <th>Prioridad</th>
            <th>Estado</th>
            <th>Técnico</th>
            <th>Registrada</th>
          </tr>
        </thead>
        <tbody>${filas}</tbody>
      </table>
    </div>`;
  }

  function tablaIntervenciones(intervenciones) {
    if (!intervenciones.length) {
      return estadoVacio(
        'bi-tools',
        'Todavía no tienes intervenciones registradas.'
      );
    }

    const mostrarFacultad = conFacultad(intervenciones);
    const filas = intervenciones
      .map(
        (intervencion) => `<tr>
          <td>${esc(fecha(intervencion.fecha))}</td>
          <td>
            <strong>${esc(intervencion.equipoCodigo)}</strong>
            <div class="perfil-celda-sub">${esc(
              intervencion.equipoDescripcion || ''
            )}</div>
          </td>
          ${celdaFacultad(intervencion, mostrarFacultad)}
          <td>${esc(intervencion.tipo || '—')}</td>
          <td>${badgeResultado(
            intervencion.resultado,
            intervencion.resultadoCodigo
          )}</td>
          <td>
            <span class="perfil-descripcion" title="${esc(
              intervencion.descripcion || ''
            )}">${esc(intervencion.descripcion || '—')}</span>
          </td>
        </tr>`
      )
      .join('');

    return `<div class="table-responsive">
      <table class="table table-sm align-middle perfil-tabla mb-0">
        <thead>
          <tr>
            <th>Fecha</th>
            <th>Equipo</th>
            ${mostrarFacultad ? '<th>Facultad</th>' : ''}
            <th>Tipo</th>
            <th>Resultado</th>
            <th>Descripción</th>
          </tr>
        </thead>
        <tbody>${filas}</tbody>
      </table>
    </div>`;
  }

  function listaActividad(actividad) {
    if (!actividad.length) {
      return estadoVacio(
        'bi-activity',
        'Aún no hay movimientos registrados con tu cuenta.'
      );
    }

    const filas = actividad
      .map(
        (evento) => `<li>
          <span class="perfil-timeline-icon">
            <i class="bi ${icono(evento.icono, 'bi-activity')}" aria-hidden="true"></i>
          </span>
          <div class="perfil-timeline-body">
            <div class="d-flex align-items-start justify-content-between gap-2 flex-wrap">
              <strong>${esc(evento.titulo || '—')}</strong>
              ${badgeResultado(evento.resultado, evento.resultadoCodigo)}
            </div>
            <p class="mb-0">${esc(evento.detalle || '')}</p>
          </div>
          <time class="perfil-timeline-fecha" datetime="${esc(
            evento.fecha || ''
          )}">${esc(fecha(evento.fecha))}</time>
        </li>`
      )
      .join('');

    return `<ol class="perfil-timeline mb-0">${filas}</ol>`;
  }

  function pintarTarjetas(tarjetas) {
    if (!tarjetasEl) return;
    const items = Array.isArray(tarjetas) ? tarjetas : [];
    tarjetasEl.innerHTML = items
      .map(
        (item) => `<div class="col-6 col-xl-3">
          <div class="content-card perfil-stat perfil-stat--${tono(
            item.tono
          )} h-100 p-3">
            <span class="perfil-stat-icon">
              <i class="bi ${icono(item.icono)}" aria-hidden="true"></i>
            </span>
            <div class="min-w-0">
              <div class="perfil-stat-value">${esc(
                fmt.format(Number(item.valor) || 0)
              )}</div>
              <div class="perfil-stat-label">${esc(item.etiqueta || '')}</div>
            </div>
          </div>
        </div>`
      )
      .join('');
  }

  function pintarCabecera(usuario) {
    const nombre = usuario.nombre || usuario.username;
    document.getElementById('perfilAvatar').textContent = iniciales(nombre);
    document.getElementById('perfilNombre').textContent = nombre;
    document.getElementById('perfilUsername').textContent = `@${
      usuario.username
    }`;
    document.getElementById('perfilEmail').textContent =
      usuario.email || 'Sin correo registrado';
    document.getElementById('perfilRol').innerHTML = `<span class="pill pill-iris">${esc(
      usuario.rolLabel || ''
    )}</span>`;
    document.getElementById('perfilEstadoCuenta').innerHTML = usuario.activo
      ? '<span class="pill pill-menta">Cuenta activa</span>'
      : '<span class="pill pill-coral">Cuenta inactiva</span>';
    document.getElementById('perfilCreado').textContent = fechaHora(
      usuario.fechaRegistro
    );
    document.getElementById('perfilUltimoAcceso').textContent = fechaHora(
      usuario.ultimoAcceso
    );
  }

  function pintarFacultad(usuario = {}) {
    if (!facultadEl) return;

    const filas = [];
    if (usuario.facultadNombre) {
      filas.push(['Facultad de la cuenta', usuario.facultadNombre]);
    }
    if (String(usuario.rol || '').toUpperCase() === 'TECNICO') {
      const facultades = Array.isArray(usuario.facultades)
        ? usuario.facultades.filter((facultad) => facultad && facultad.nombre)
        : [];
      filas.push([
        'Coberturas',
        facultades.length
          ? facultades.map((facultad) => facultad.nombre).join(', ')
          : 'Sin facultades asignadas',
      ]);
    }

    facultadEl.classList.toggle('d-none', !filas.length);
    facultadEl.innerHTML = filas.length
      ? `<h3 class="h6 mb-2">
          <i class="bi bi-building me-1"></i>Facultad y cobertura
        </h3>
        <dl class="perfil-dl mb-0">
          ${filas
            .map(
              ([etiqueta, valor]) => `<div>
                <dt>${esc(etiqueta)}</dt>
                <dd>${esc(valor)}</dd>
              </div>`
            )
            .join('')}
        </dl>`
      : '';
  }

  function pintarAccesos(rol) {
    if (!accesosEl) return;
    const mapa = {
      ADMIN: [
        ['asignaciones', 'Asignaciones', 'bi-arrow-left-right'],
        ['usuarios', 'Usuarios', 'bi-people'],
        ['facultades', 'Facultades', 'bi-building'],
        ['auditoria', 'Auditoría', 'bi-shield-check'],
      ],
      TECNICO: [
        ['mantenimiento', 'Mantenimiento', 'bi-tools'],
        ['solicitudes', 'Solicitudes', 'bi-life-preserver'],
        ['equipos', 'Inventario', 'bi-hdd-stack'],
      ],
      SOLICITANTE: [
        ['mis-equipos', 'Mis equipos', 'bi-laptop'],
        ['equipos', 'Inventario', 'bi-hdd-stack'],
        ['solicitudes', 'Solicitudes', 'bi-life-preserver'],
        ['escaner', 'Escáner', 'bi-upc-scan'],
      ],
    };
    const enlaces = mapa[String(rol || '').toUpperCase()] || [];
    accesosEl.innerHTML = enlaces
      .map(
        ([seccion, texto, iconoValor]) => `<a class="perfil-acceso"
          href="panel.html?seccion=${seccion}" data-nav-seccion="${seccion}">
          <i class="bi ${icono(iconoValor)}" aria-hidden="true"></i>
          <span>${esc(texto)}</span>
          <i class="bi bi-chevron-right ms-auto" aria-hidden="true"></i>
        </a>`
      )
      .join('');
  }

  function pintarBloques(datos) {
    if (!bloquesEl) return;
    const rol = String(datos.usuario.rol || '').toUpperCase();
    const partes = [];
    const equipos = Array.isArray(datos.equipos) ? datos.equipos : [];

    if (equipos.length || rol === 'SOLICITANTE') {
      partes.push(
        bloque(
          'Equipos a cargo',
          'Asignaciones activas bajo tu responsabilidad',
          tablaEquipos(equipos),
          rol === 'SOLICITANTE'
            ? accionSeccion('mis-equipos', 'Ver detalle', 'bi-arrow-right')
            : ''
        )
      );
    }

    if (rol === 'SOLICITANTE') {
      partes.push(
        bloque(
          'Mis solicitudes',
          'Últimos reportes de soporte registrados',
          tablaSolicitudes(Array.isArray(datos.solicitudes) ? datos.solicitudes : []),
          accionSeccion('solicitudes', 'Ver todas', 'bi-arrow-right')
        )
      );
    } else if (rol === 'TECNICO') {
      partes.push(
        bloque(
          'Solicitudes asignadas',
          'Casos abiertos que requieren tu atención',
          tablaSolicitudes(
            Array.isArray(datos.solicitudesAsignadas)
              ? datos.solicitudesAsignadas
              : []
          ),
          accionSeccion('solicitudes', 'Ver todas', 'bi-arrow-right')
        )
      );
      partes.push(
        bloque(
          'Últimas intervenciones',
          'Trabajo técnico registrado con tu cuenta',
          tablaIntervenciones(
            Array.isArray(datos.intervenciones) ? datos.intervenciones : []
          ),
          accionSeccion('mantenimiento', 'Ver todas', 'bi-arrow-right')
        )
      );
    } else if (rol === 'ADMIN') {
      partes.push(
        bloque(
          'Actividad administrativa',
          'Movimientos registrados con tu cuenta',
          listaActividad(Array.isArray(datos.actividad) ? datos.actividad : []),
          accionSeccion('auditoria', 'Ver auditoría', 'bi-arrow-right')
        )
      );
    }

    bloquesEl.innerHTML = partes.join('');
  }

  function pintar(datos) {
    if (!datos || !datos.usuario) {
      throw new Error('El servidor devolvió un perfil incompleto.');
    }
    perfilActual = datos;
    pintarCabecera(datos.usuario);
    pintarTarjetas(datos.tarjetas);
    pintarFacultad(datos.usuario);
    pintarAccesos(datos.usuario.rol);
    pintarBloques(datos);
    contenidoEl.classList.remove('d-none');
    if (editarBtn) editarBtn.disabled = false;
  }

  function actualizarIdentidad(usuario) {
    const nombre = usuario.nombre || usuario.username;
    const email = usuario.email || 'Sin correo registrado';
    if (sesion) {
      sesion.nombre = nombre;
      sesion.email = usuario.email || '';
    }
    document.querySelectorAll('[data-user-name], #userName').forEach((el) => {
      el.textContent = nombre;
    });
    document.querySelectorAll('[data-user-email]').forEach((el) => {
      el.textContent = email;
    });
    document.querySelectorAll('[data-user-avatar]').forEach((el) => {
      el.textContent = iniciales(nombre);
    });
  }

  function abrirEdicion() {
    if (!perfilActual || !editarModal || !editarForm) return;
    const usuario = perfilActual.usuario;
    document.getElementById('perfilEditarUsername').value = usuario.username;
    document.getElementById('perfilEditarNombres').value = usuario.nombres || '';
    document.getElementById('perfilEditarApellidos').value = usuario.apellidos || '';
    document.getElementById('perfilEditarEmail').value = usuario.email || '';
    editarForm.classList.remove('was-validated');
    TI.ui.hideAlert('perfilEditarAlert');
    editarModal.show();
  }

  async function guardarEdicion(event) {
    event.preventDefault();
    if (!editarForm) return;
    TI.ui.hideAlert('perfilEditarAlert');

    if (!editarForm.checkValidity()) {
      editarForm.classList.add('was-validated');
      return;
    }

    const boton = document.getElementById('perfilEditarBtn');
    const contenidoOriginal = boton ? boton.innerHTML : '';
    if (boton) {
      boton.disabled = true;
      boton.innerHTML =
        '<span class="spinner-border spinner-border-sm me-1"></span>Guardando…';
    }

    try {
      const datos = await TI.api.patch('/perfil/', {
        first_name: document.getElementById('perfilEditarNombres').value.trim(),
        last_name: document.getElementById('perfilEditarApellidos').value.trim(),
        email: document.getElementById('perfilEditarEmail').value.trim(),
      });
      pintar(datos);
      actualizarIdentidad(datos.usuario);
      if (editarModal) editarModal.hide();
      editarForm.reset();
      editarForm.classList.remove('was-validated');
      TI.ui.showAlert('perfilAlert', 'Tus datos se actualizaron correctamente.', 'success');
    } catch (error) {
      TI.ui.showAlert('perfilEditarAlert', error.message, 'danger', {
        timeout: 0,
        scroll: false,
      });
    } finally {
      if (boton) {
        boton.disabled = false;
        boton.innerHTML = contenidoOriginal;
      }
    }
  }

  async function cargar() {
    if (cargando) return;
    cargando = true;
    perfilActual = null;
    if (editarBtn) editarBtn.disabled = true;
    TI.ui.hideAlert('perfilAlert');
    cargandoEl.classList.remove('d-none');
    contenidoEl.classList.add('d-none');

    try {
      const datos = await TI.api.get('/perfil/');
      pintar(datos);
    } catch (error) {
      TI.ui.showAlert(
        'perfilAlert',
        `No se pudo cargar tu perfil: ${error.message}`,
        'danger',
        { timeout: 0 }
      );
    } finally {
      cargandoEl.classList.add('d-none');
      cargando = false;
    }
  }

  function abrirPassword() {
    if (!passwordModal || !passwordForm) return;
    passwordForm.reset();
    passwordForm.classList.remove('was-validated');
    TI.ui.hideAlert('perfilPasswordAlert');
    passwordModal.show();
  }

  async function guardarPassword(event) {
    event.preventDefault();
    if (!passwordForm) return;
    TI.ui.hideAlert('perfilPasswordAlert');

    if (!passwordForm.checkValidity()) {
      passwordForm.classList.add('was-validated');
      return;
    }

    const actual = document.getElementById('perfilPasswordActual').value;
    const nueva = document.getElementById('perfilPasswordNueva').value;
    const confirmacion = document.getElementById(
      'perfilPasswordConfirmacion'
    ).value;

    if (nueva !== confirmacion) {
      TI.ui.showAlert(
        'perfilPasswordAlert',
        'La confirmación no coincide con la nueva contraseña.',
        'warning',
        { timeout: 0, scroll: false }
      );
      return;
    }

    const boton = document.getElementById('perfilPasswordBtn');
    const contenidoOriginal = boton ? boton.innerHTML : '';
    if (boton) {
      boton.disabled = true;
      boton.innerHTML =
        '<span class="spinner-border spinner-border-sm me-1" aria-hidden="true"></span>Actualizando…';
    }

    try {
      await TI.api.post('/auth/password/', {
        passwordActual: actual,
        passwordNueva: nueva,
        passwordConfirmacion: confirmacion,
      });
      if (passwordModal) passwordModal.hide();
      passwordForm.reset();
      TI.ui.showAlert(
        'perfilAlert',
        'Contraseña actualizada correctamente.',
        'success'
      );
    } catch (error) {
      TI.ui.showAlert('perfilPasswordAlert', error.message, 'danger', {
        timeout: 0,
        scroll: false,
      });
    } finally {
      if (boton) {
        boton.disabled = false;
        boton.innerHTML = contenidoOriginal;
      }
    }
  }

  function navegarDesdePerfil(event) {
    const enlace = event.target.closest('[data-nav-seccion]');
    if (!enlace || !contenidoEl.contains(enlace)) return;
    if (!TI.panel || typeof TI.panel.mostrar !== 'function') return;

    event.preventDefault();
    const destino = enlace.dataset.navSeccion;
    const url = new URL(window.location.href);
    url.searchParams.set('seccion', destino);
    PARAMETROS_SECCION.forEach((parametro) => url.searchParams.delete(parametro));
    window.history.pushState({ seccion: destino }, '', url.toString());
    TI.panel.mostrar(destino);
  }

  if (editarBtn) {
    editarBtn.addEventListener('click', abrirEdicion);
  }

  if (editarForm) {
    editarForm.addEventListener('submit', guardarEdicion);
  }

  if (editarModalEl) {
    editarModalEl.addEventListener('hidden.bs.modal', () => {
      if (editarForm) {
        editarForm.reset();
        editarForm.classList.remove('was-validated');
      }
      TI.ui.hideAlert('perfilEditarAlert');
    });
  }

  document.querySelectorAll('#perfilBtnPassword, #perfilBtnPassword2').forEach(
    (boton) => boton.addEventListener('click', abrirPassword)
  );

  if (passwordForm) {
    passwordForm.addEventListener('submit', guardarPassword);
  }

  if (passwordModalEl) {
    passwordModalEl.addEventListener('hidden.bs.modal', () => {
      if (passwordForm) {
        passwordForm.reset();
        passwordForm.classList.remove('was-validated');
      }
      TI.ui.hideAlert('perfilPasswordAlert');
    });
  }

  contenidoEl.addEventListener('click', navegarDesdePerfil);

  if (TI.panel && typeof TI.panel.registrar === 'function') {
    TI.panel.registrar('perfil', cargar);
    if (TI.panel.seccionActual() === 'perfil') {
      cargar();
    }
  }
})(window);
