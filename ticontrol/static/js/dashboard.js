/**
 * Sistema de Control TI — dashboard.js
 * ----------------------------------------------------------------------------
 * Tablero de control claro y ejecutivo. Primero un resumen en lenguaje natural,
 * luego indicadores grandes, dos gráficos y las últimas intervenciones. Los
 * detalles secundarios (tipos de equipo, áreas y técnicos) quedan dentro de un
 * bloque plegable para no saturar la pantalla.
 *
 * El backend entrega los datos según el rol: el administrador ve el panorama
 * completo; el técnico ve el inventario general y solo sus intervenciones.
 * Los gráficos son CSS/SVG nativo, sin librerías externas ni internet.
 * ----------------------------------------------------------------------------
 */

(function (window) {
  'use strict';

  const TI = window.TI;
  const sesion = TI.auth.get();
  if (!sesion) return;

  const esAdmin = TI.auth.isAdmin();
  const esSolicitante = TI.auth.isSolicitante();
  const esc = TI.utils.escapeHtml;
  const fmt = new Intl.NumberFormat('es-EC');

  const PALETA = {
    menta: '#34d399',
    ambar: '#fbbf24',
    azul: '#38bdf8',
    iris: '#2dd4bf',
    coral: '#f87171',
    gris: '#94a3b8',
  };

  const TILES = {
    iris: { bg: 'rgba(45, 212, 191, 0.14)', color: '#2dd4bf' },
    menta: { bg: 'rgba(52, 211, 153, 0.14)', color: '#4ade9b' },
    ambar: { bg: 'rgba(251, 191, 36, 0.14)', color: '#fcd34d' },
    azul: { bg: 'rgba(56, 189, 248, 0.14)', color: '#6fd0f8' },
    coral: { bg: 'rgba(248, 113, 113, 0.14)', color: '#fb8b8b' },
    gris: { bg: 'rgba(148, 163, 184, 0.14)', color: '#94a3b8' },
  };

  // --------------------------------------------------------------------------
  // Formato
  // --------------------------------------------------------------------------
  function num(valor) {
    return Number(valor) || 0;
  }

  function n(valor) {
    return fmt.format(num(valor));
  }

  function fuerte(valor, texto) {
    return `<strong>${n(valor)}</strong> ${esc(texto)}`;
  }

  function cant(valor, singular, plural) {
    const cantidad = num(valor);
    return `${n(cantidad)} ${cantidad === 1 ? singular : plural}`;
  }

  function cantFuerte(valor, singular, plural) {
    const cantidad = num(valor);
    return `<strong>${n(cantidad)}</strong> ${esc(cantidad === 1 ? singular : plural)}`;
  }

  function fechaCorta(iso) {
    const partes = String(iso || '').slice(0, 10).split('-');
    if (partes.length !== 3) return '—';
    return `${partes[2]}/${partes[1]}/${partes[0]}`;
  }

  function fechaLarga(fecha) {
    return fecha.toLocaleDateString('es-EC', {
      weekday: 'long',
      day: '2-digit',
      month: 'long',
      year: 'numeric',
    });
  }

  function iniciales(nombre) {
    return (
      String(nombre || '')
        .trim()
        .split(/\s+/)
        .filter(Boolean)
        .slice(0, 2)
        .map((parte) => parte.charAt(0))
        .join('')
        .toUpperCase() || '?'
    );
  }

  function tonoResultado(texto) {
    const valor = String(texto || '').toLowerCase();
    if (valor.includes('operativo')) return 'pill-menta';
    if (valor.includes('repar')) return 'pill-ambar';
    if (valor.includes('baja')) return 'pill-gris';
    return 'pill-iris';
  }

  function ordenarMayor(filas) {
    return (filas || [])
      .filter((fila) => num(fila.total) > 0)
      .sort((a, b) => num(b.total) - num(a.total));
  }

  // --------------------------------------------------------------------------
  // Componentes
  // --------------------------------------------------------------------------
  function seccion(titulo, detalle, contenido) {
    return `
      <section class="dash-section">
        <div class="dash-section-head">
          <h2>${esc(titulo)}</h2>
          ${detalle ? `<span>${esc(detalle)}</span>` : ''}
        </div>
        ${contenido}
      </section>`;
  }

  function kpi(icono, tile, valor, etiqueta, pie) {
    const t = TILES[tile] || TILES.iris;
    return `
      <div class="col-6 col-xl-3">
        <div class="kpi-card kpi-card--${tile}">
          <span class="kpi-accent"></span>
          <span class="stat-icon" style="background:${t.bg}; color:${t.color}">
            <i class="bi ${icono}"></i>
          </span>
          <div class="min-width-0">
            <div class="kpi-value">${n(valor)}</div>
            <div class="kpi-label">${esc(etiqueta)}</div>
            ${pie ? `<div class="kpi-foot">${esc(pie)}</div>` : ''}
          </div>
        </div>
      </div>`;
  }

  function focoOperativo(stats) {
    if (esAdmin) {
      const asignaciones = stats.asignaciones || {};
      const vencidas = num(asignaciones.vencidas);
      const porVencer = num(asignaciones.porVencer);

      if (vencidas) {
        return `
          <article class="dash-focus dash-focus--danger">
            <span class="dash-focus-icon"><i class="bi bi-exclamation-octagon" aria-hidden="true"></i></span>
            <div class="dash-focus-copy">
              <span class="dash-focus-eyebrow">Requiere seguimiento</span>
              <h2>Hay ${cantFuerte(vencidas, 'devolución vencida', 'devoluciones vencidas')}</h2>
              <p>Revisa las asignaciones para actualizar su estado.</p>
            </div>
            <button type="button" class="btn btn-sm btn-outline-light" data-ir-seccion="asignaciones">
              Ver asignaciones<i class="bi bi-arrow-right ms-1" aria-hidden="true"></i>
            </button>
          </article>`;
      }

      if (porVencer) {
        return `
          <article class="dash-focus dash-focus--warning">
            <span class="dash-focus-icon"><i class="bi bi-clock-history" aria-hidden="true"></i></span>
            <div class="dash-focus-copy">
              <span class="dash-focus-eyebrow">Próximas devoluciones</span>
              <h2>${cantFuerte(porVencer, 'devolución vence en los próximos 7 días', 'devoluciones vencen en los próximos 7 días')}</h2>
              <p>Anticípate al vencimiento y confirma la entrega con el responsable.</p>
            </div>
            <button type="button" class="btn btn-sm btn-outline-light" data-ir-seccion="asignaciones">
              Revisar asignaciones<i class="bi bi-arrow-right ms-1" aria-hidden="true"></i>
            </button>
          </article>`;
      }

      return `
        <article class="dash-focus dash-focus--ok">
          <span class="dash-focus-icon"><i class="bi bi-check2-circle" aria-hidden="true"></i></span>
          <div class="dash-focus-copy">
            <span class="dash-focus-eyebrow">Operación al día</span>
            <h2>No hay devoluciones vencidas ni próximas a vencer</h2>
            <p>Puedes revisar el inventario o registrar una nueva asignación.</p>
          </div>
          <button type="button" class="btn btn-sm btn-outline-light" data-ir-seccion="asignaciones">
            Ir a asignaciones<i class="bi bi-arrow-right ms-1" aria-hidden="true"></i>
          </button>
        </article>`;
    }

    return `
      <article class="dash-focus dash-focus--info">
        <span class="dash-focus-icon"><i class="bi bi-tools" aria-hidden="true"></i></span>
        <div class="dash-focus-copy">
          <span class="dash-focus-eyebrow">Espacio de trabajo</span>
          <h2>Consulta el inventario y registra tus intervenciones</h2>
          <p>Desde Mantenimiento puedes actualizar el estado técnico de cada equipo.</p>
        </div>
        <button type="button" class="btn btn-sm btn-outline-light" data-ir-seccion="mantenimiento">
          Ir a mantenimiento<i class="bi bi-arrow-right ms-1" aria-hidden="true"></i>
        </button>
      </article>`;
  }

  function donutCard(equipos) {
    const total = num(equipos.total);
    const operativos = num(equipos.operativos);
    const partes = [
      { etiqueta: 'Operativos', valor: operativos, color: PALETA.menta },
      { etiqueta: 'En reparación', valor: num(equipos.reparacion), color: PALETA.ambar },
      { etiqueta: 'Dados de baja', valor: num(equipos.baja), color: PALETA.gris },
    ].filter((parte) => parte.valor > 0);

    let acumulado = 0;
    const segmentos = partes.map((parte) => {
      const inicio = total ? (acumulado / total) * 100 : 0;
      acumulado += parte.valor;
      const fin = total ? (acumulado / total) * 100 : 0;
      return `${parte.color} ${inicio}% ${fin}%`;
    });
    const fondo = segmentos.length
      ? `conic-gradient(${segmentos.join(',')})`
      : 'rgba(148, 163, 184, 0.16)';

    const leyenda = partes.length
      ? partes
          .map((parte) => {
            const pct = total ? Math.round((parte.valor * 100) / total) : 0;
            return `
              <li>
                <span class="legend-dot" style="background:${parte.color}"></span>
                <span class="legend-name">${esc(parte.etiqueta)}</span>
                <span class="legend-value">${n(parte.valor)} <small>${pct}%</small></span>
              </li>`;
          })
          .join('')
      : '<li class="chart-empty">Sin equipos registrados.</li>';

    return `
      <article class="chart-card h-100">
        <header class="chart-head">
          <div>
            <h2 class="chart-title">Estado del inventario</h2>
            <p class="chart-sub">Cómo se distribuyen los equipos registrados</p>
          </div>
          <span class="pill pill-iris">${n(equipos.porcentajeOperativo)}% operativo</span>
        </header>
        <div class="donut-wrap">
          <div class="donut" style="background:${fondo}">
            <div class="donut-hole">
              <span class="donut-value">${n(total)}</span>
              <span class="donut-caption">equipos</span>
            </div>
          </div>
          <ul class="legend">${leyenda}</ul>
        </div>
        <p class="chart-note">
          ${fuerte(operativos, 'equipos están operativos')} de ${n(total)} registrados.
        </p>
      </article>`;
  }

  function columnasCard(datos, titulo, subtitulo, nota) {
    const total = datos.reduce((suma, fila) => suma + num(fila.total), 0);
    const max = Math.max(1, ...datos.map((fila) => num(fila.total)));
    const cuerpo = datos.length
      ? datos
          .map((fila) => {
            const altura = Math.max(6, Math.round((num(fila.total) * 100) / max));
            return `
              <div class="column-item" title="${esc(fila.etiqueta)}: ${n(fila.total)}">
                <span class="column-value">${n(fila.total)}</span>
                <div class="column-track">
                  <span class="column-bar" style="height:${altura}%"></span>
                </div>
                <span class="column-label">${esc(fila.etiqueta)}</span>
              </div>`;
          })
          .join('')
      : '<p class="chart-empty">Aún no hay intervenciones registradas.</p>';

    return `
      <article class="chart-card h-100">
        <header class="chart-head">
          <div>
            <h2 class="chart-title">${esc(titulo)}</h2>
            <p class="chart-sub">${esc(subtitulo)}</p>
          </div>
          <span class="pill pill-azul">${n(total)} total</span>
        </header>
        <div class="column-chart">${cuerpo}</div>
        ${nota ? `<p class="chart-note">${nota}</p>` : ''}
      </article>`;
  }

  function barrasCard(titulo, subtitulo, filas, color, vacio) {
    const max = Math.max(1, ...filas.map((fila) => num(fila.total)));
    const cuerpo = filas.length
      ? filas
          .map(
            (fila) => `
            <div class="bar-row">
              <div class="bar-top">
                <span>${esc(fila.etiqueta)}</span>
                <strong>${n(fila.total)}</strong>
              </div>
              <div class="bar-track">
                <span class="bar-fill" style="width:${Math.max(
                  4,
                  Math.round((num(fila.total) * 100) / max)
                )}%;background:${color}"></span>
              </div>
            </div>`
          )
          .join('')
      : `<p class="chart-empty">${esc(vacio)}</p>`;

    return `
      <article class="chart-card h-100">
        <header class="chart-head">
          <div>
            <h2 class="chart-title">${esc(titulo)}</h2>
            <p class="chart-sub">${esc(subtitulo)}</p>
          </div>
        </header>
        <div class="bar-list">${cuerpo}</div>
      </article>`;
  }

  function rankCard(titulo, subtitulo, filas, conAvatar) {
    const max = Math.max(1, ...filas.map((fila) => num(fila.total)));
    const cuerpo = filas.length
      ? filas
          .map(
            (fila) => `
            <li class="${conAvatar ? 'tech-item' : 'rank-item'}">
              ${
                conAvatar
                  ? `<span class="tech-avatar">${esc(iniciales(fila.nombre))}</span>
                     <div class="tech-meta">
                       <div class="tech-name">${esc(fila.nombre)}</div>
                       <div class="rank-bar">
                         <span style="width:${Math.max(
                           4,
                           Math.round((num(fila.total) * 100) / max)
                         )}%"></span>
                       </div>
                     </div>`
                  : `<span class="rank-name">${esc(fila.nombre)}</span>
                     <span class="rank-value">${n(fila.total)}</span>
                     <span class="rank-bar">
                       <span style="width:${Math.max(
                         4,
                         Math.round((num(fila.total) * 100) / max)
                       )}%"></span>
                     </span>`
              }
              ${conAvatar ? `<span class="rank-value">${n(fila.total)}</span>` : ''}
            </li>`
          )
          .join('')
      : '<li class="chart-empty">Sin datos para mostrar.</li>';

    return `
      <article class="chart-card h-100">
        <header class="chart-head">
          <div>
            <h2 class="chart-title">${esc(titulo)}</h2>
            <p class="chart-sub">${esc(subtitulo)}</p>
          </div>
        </header>
        <ul class="rank-list ${conAvatar ? 'tech-list' : ''}">${cuerpo}</ul>
      </article>`;
  }

  function asignacionesCard(asignaciones, equipos) {
    const total = num(equipos.total);
    const asignados = num(asignaciones.asignados);
    const disponibles = num(asignaciones.disponibles);
    const fuera = Math.max(0, total - asignados - disponibles);
    const segmentos = [
      { nombre: 'Asignados', valor: asignados, color: PALETA.azul },
      { nombre: 'Disponibles', valor: disponibles, color: PALETA.menta },
      { nombre: 'No disponibles', valor: fuera, color: PALETA.gris },
    ].filter((segmento) => segmento.valor > 0);
    const barra = segmentos
      .map((segmento) => {
        const pct = total ? Math.round((segmento.valor * 100) / total) : 0;
        return `<span style="width:${pct}%;background:${segmento.color}" title="${esc(
          segmento.nombre
        )}: ${n(segmento.valor)}"></span>`;
      })
      .join('');
    const leyenda = segmentos
      .map(
        (segmento) => `
        <span><i style="background:${segmento.color}"></i>${esc(
          segmento.nombre
        )} · ${n(segmento.valor)}</span>`
      )
      .join('');

    const filas = [
      ['Equipos disponibles para entregar', asignaciones.disponibles],
      ['Equipos entregados actualmente', asignaciones.asignados],
      ['Asignaciones activas', asignaciones.activas],
      ['Devoluciones registradas', asignaciones.devueltas],
    ]
      .map(
        ([etiqueta, valor]) => `
        <div class="stat-row">
          <span>${esc(etiqueta)}</span>
          <strong>${n(valor)}</strong>
        </div>`
      )
      .join('');

    const vencidas = num(asignaciones.vencidas);
    const porVencer = num(asignaciones.porVencer);
    let aviso = '<p class="card-note card-note--ok">Sin devoluciones pendientes de seguimiento.</p>';
    if (vencidas) {
      aviso = `<p class="card-note card-note--danger">
        ${cantFuerte(
          vencidas,
          'devolución está vencida',
          'devoluciones están vencidas'
        )} y requieren seguimiento.
      </p>`;
    } else if (porVencer) {
      aviso = `<p class="card-note card-note--warning">
        ${cantFuerte(
          porVencer,
          'devolución vence en los próximos 7 días',
          'devoluciones vencen en los próximos 7 días'
        )}.
      </p>`;
    }

    return `
      <article class="chart-card h-100">
        <header class="chart-head">
          <div>
            <h2 class="chart-title">Asignaciones de equipos</h2>
            <p class="chart-sub">Equipos entregados y disponibles</p>
          </div>
        </header>
        <div class="stat-list">${filas}</div>
        <div class="stacked-bar">${barra}</div>
        <div class="stacked-legend">${leyenda}</div>
        ${aviso}
      </article>`;
  }

  function tablaMantenimientos(eventos, titulo, subtitulo, conTecnico) {
    const filas = eventos.length
      ? eventos
          .map(
            (evento) => `
            <tr>
              <td class="text-nowrap">${fechaCorta(evento.fecha)}</td>
              <td><strong>${esc(evento.titulo)}</strong></td>
              <td class="col-tipo">${esc(evento.detalle)}</td>
              ${
                conTecnico
                  ? `<td class="col-tecnico">${esc(evento.responsable)}</td>`
                  : ''
              }
              <td class="text-end">
                <span class="pill ${tonoResultado(evento.resultado)}">${esc(
                  evento.resultado
                )}</span>
              </td>
            </tr>`
          )
          .join('')
      : `<tr><td colspan="${conTecnico ? 5 : 4}" class="text-center text-muted py-4">
           Aún no hay intervenciones registradas.
         </td></tr>`;

    return `
      <article class="chart-card h-100">
        <header class="chart-head">
          <div>
            <h2 class="chart-title">${esc(titulo)}</h2>
            <p class="chart-sub">${esc(subtitulo)}</p>
          </div>
        </header>
        <div class="table-responsive">
          <table class="table table-sm align-middle simple-table mb-0">
            <thead>
              <tr>
                <th>Fecha</th>
                <th>Equipo</th>
                <th class="col-tipo">Tipo</th>
                ${conTecnico ? '<th class="col-tecnico">Técnico</th>' : ''}
                <th class="text-end">Resultado</th>
              </tr>
            </thead>
            <tbody>${filas}</tbody>
          </table>
        </div>
      </article>`;
  }

  function detallesCard(equipos, areas, tecnicos) {
    const tipos = ordenarMayor(equipos.porTipo);
    return `
      <details class="details-card">
        <summary>
          <span><i class="bi bi-grid-3x3-gap"></i> Ver más detalles del sistema</span>
          <i class="bi bi-chevron-down details-chevron"></i>
        </summary>
        <div class="details-body">
          <div class="row g-3">
            <div class="col-lg-4">
              ${barrasCard(
                'Equipos por tipo',
                'Composición del parque informático',
                tipos,
                PALETA.iris,
                'Sin equipos registrados.'
              )}
            </div>
            <div class="col-lg-4">
              ${rankCard(
                'Áreas con más equipos',
                'Responsables con asignación activa',
                areas,
                false
              )}
            </div>
            <div class="col-lg-4">
              ${rankCard(
                'Intervenciones por técnico',
                'Carga de trabajo registrada',
                tecnicos,
                true
              )}
            </div>
          </div>
        </div>
      </details>`;
  }

  // --------------------------------------------------------------------------
  // Render
  // --------------------------------------------------------------------------
  function actualizarCabecera() {
    const nombre = sesion.nombre || sesion.username;
    document.getElementById('dashSaludo').textContent = `Hola, ${nombre}`;
    document.getElementById('dashSubtitulo').textContent = esAdmin
      ? 'Este es el estado actual de tu inventario y tus operaciones.'
      : esSolicitante
        ? 'Consulta tus equipos asignados y el estado de tus solicitudes.'
        : 'Este es el estado actual del inventario y tu actividad.';
    document.getElementById('dashEstado').textContent = esAdmin
      ? 'Panel administrativo · datos en tiempo real'
      : esSolicitante
        ? 'Portal del solicitante · datos en tiempo real'
        : 'Sesión técnica · tus intervenciones en tiempo real';

    const rol = document.getElementById('dashRolPill');
    if (rol) {
      rol.textContent = esAdmin ? 'Administrador' : esSolicitante ? 'Solicitante' : 'Técnico';
      rol.className = `pill ${esAdmin ? 'pill-iris' : esSolicitante ? 'pill-menta' : 'pill-azul'}`;
    }
    const fecha = document.getElementById('dashFecha');
    if (fecha) fecha.textContent = fechaLarga(new Date());
  }

  function conectarAcciones() {
    document.querySelectorAll('[data-ir-seccion], [data-dash-nav]').forEach((boton) => {
      boton.addEventListener('click', () => {
        const destino = boton.dataset.irSeccion || boton.dataset.dashNav;
        if (!destino || !TI.panel || typeof TI.panel.mostrar !== 'function') return;
        const url = new URL(window.location.href);
        url.searchParams.set('seccion', destino);
        ['codigo', 'equipo', 'solicitud'].forEach((param) => url.searchParams.delete(param));
        window.history.pushState({ seccion: destino }, '', url.toString());
        TI.panel.mostrar(destino);
      });
    });
  }

  function renderAdmin(stats) {
    const equipos = stats.equipos || {};
    const mantenimientos = stats.mantenimientos || {};
    const asignaciones = stats.asignaciones || {};
    const usuarios = stats.usuarios || {};

    let html = '';

    html += focoOperativo(stats);

    html += seccion(
      'Indicadores principales',
      cant(usuarios.tecnicos, 'técnico activo', 'técnicos activos'),
      `<div class="row g-3">
        ${kpi('bi-hdd-stack', 'iris', equipos.total, 'Equipos registrados', 'En todo el inventario')}
        ${kpi('bi-check-circle', 'menta', equipos.operativos, 'Equipos operativos', `${n(equipos.porcentajeOperativo)}% del inventario`)}
        ${kpi('bi-wrench', 'ambar', equipos.reparacion, 'En reparación', 'Requieren atención')}
        ${kpi('bi-arrow-left-right', 'azul', asignaciones.activas, 'Asignaciones activas', `${n(asignaciones.disponibles)} equipos disponibles`)}
      </div>`
    );

    html += `<div class="row g-3 mb-3">
      <div class="col-xl-6">${donutCard(equipos)}</div>
      <div class="col-xl-6">${columnasCard(
        mantenimientos.porMes || [],
        'Mantenimientos por mes',
        'Actividad técnica de los últimos meses',
        `En total hay ${cant(
          mantenimientos.total,
          'intervención',
          'intervenciones'
        )}.`
      )}</div>
    </div>`;

    html += `<div class="row g-3">
      <div class="col-xl-5">${asignacionesCard(asignaciones, equipos)}</div>
      <div class="col-xl-7">${tablaMantenimientos(
        mantenimientos.recientes || [],
        'Últimas intervenciones',
        'Los 5 mantenimientos más recientes',
        true
      )}</div>
    </div>`;

    html += detallesCard(equipos, stats.areas || [], stats.tecnicos || []);

    document.getElementById('dashboardCards').innerHTML = html;
  }

  function renderTecnico(stats) {
    const equipos = stats.equipos || {};
    const mantenimientos = stats.mantenimientos || {};

    let html = '';

    html += focoOperativo(stats);

    html += seccion(
      'Indicadores principales',
      'Inventario general y tu trabajo',
      `<div class="row g-3">
        ${kpi('bi-hdd-stack', 'iris', equipos.total, 'Equipos registrados', 'En todo el inventario')}
        ${kpi('bi-check-circle', 'menta', equipos.operativos, 'Equipos operativos', `${n(equipos.porcentajeOperativo)}% del inventario`)}
        ${kpi('bi-wrench', 'ambar', equipos.reparacion, 'En reparación', 'Requieren atención')}
        ${kpi('bi-clipboard-data', 'azul', mantenimientos.total, 'Mis intervenciones', 'Registradas por ti')}
      </div>`
    );

    html += `<div class="row g-3 mb-3">
      <div class="col-xl-6">${donutCard(equipos)}</div>
      <div class="col-xl-6">${columnasCard(
        mantenimientos.porMes || [],
        'Mis intervenciones por mes',
        'Tu actividad técnica reciente',
        `Tienes ${cant(
          mantenimientos.total,
          'intervención registrada',
          'intervenciones registradas'
        )}.`
      )}</div>
    </div>`;

    html += tablaMantenimientos(
      mantenimientos.recientes || [],
      'Mis últimas intervenciones',
      'Los 5 mantenimientos más recientes',
      false
    );

    document.getElementById('dashboardCards').innerHTML = html;
  }

  function renderSolicitante(stats) {
    const solicitudes = stats.solicitudes || {};
    const recientes = stats.recientes || [];

    let html = '';
    html += `<section class="dash-focus dash-focus--solicitante">
      <span class="dash-focus-icon"><i class="bi bi-life-preserver" aria-hidden="true"></i></span>
      <div class="dash-focus-copy">
        <span class="dash-focus-eyebrow">Portal del solicitante</span>
        <h2>Consulta tus equipos y da seguimiento a tus solicitudes</h2>
        <p>Encuentra aquí el estado de tus reportes y accede rápidamente a tus equipos asignados.</p>
      </div>
      <div class="dash-focus-actions">
        <button type="button" class="btn btn-sm btn-primary" data-dash-nav="mis-equipos">Ver mis equipos</button>
        <button type="button" class="btn btn-sm btn-outline-light" data-dash-nav="solicitudes">Mis solicitudes</button>
      </div>
    </section>`;

    html += seccion(
      'Indicadores personales',
      'Tus equipos asignados y reportes de soporte',
      `<div class="row g-3">
        ${kpi('bi-laptop', 'iris', stats.equiposAsignados, 'Mis equipos', 'Asignados actualmente')}
        ${kpi('bi-hourglass-split', 'ambar', solicitudes.pendientes, 'Pendientes', 'En espera de atención')}
        ${kpi('bi-tools', 'azul', solicitudes.enProceso, 'En proceso', 'Atendidas por TI')}
        ${kpi('bi-check-circle', 'menta', solicitudes.resueltas, 'Resueltas', 'Solicitudes cerradas')}
      </div>`
    );

    const filas = recientes.length
      ? recientes.map((s) => `<tr>
          <td><strong>${esc(s.equipoCodigo)}</strong></td>
          <td>${esc(s.prioridad)}</td>
          <td>${esc(s.estado)}</td>
          <td>${esc(s.tecnicoAsignadoNombre || 'Sin asignar')}</td>
        </tr>`).join('')
      : '<tr><td colspan="4" class="text-muted text-center py-3">Aún no registras solicitudes de soporte.</td></tr>';

    html += `<div class="dash-panel">
      <div class="dash-panel-head">
        <div>
          <h3 class="dash-panel-title">Tus últimas solicitudes</h3>
          <p class="dash-panel-sub">Seguimiento de fallas reportadas</p>
        </div>
        <button type="button" class="btn btn-sm btn-outline-primary" data-dash-nav="solicitudes">Ir a solicitudes</button>
      </div>
      <div class="table-responsive">
        <table class="table table-sm align-middle mb-0">
          <thead><tr><th>Equipo</th><th>Prioridad</th><th>Estado</th><th>Técnico</th></tr></thead>
          <tbody>${filas}</tbody>
        </table>
      </div>
    </div>`;

    document.getElementById('dashboardCards').innerHTML = html;
  }

  async function cargar() {
    const stats = await TI.data.stats();
    actualizarCabecera();
    if (esAdmin) renderAdmin(stats);
    else if (stats.alcance === 'solicitante' || TI.auth.isSolicitante()) renderSolicitante(stats);
    else renderTecnico(stats);
    conectarAcciones();
  }

  async function refrescar() {
    TI.ui.hideAlert('dashAlert');
    try {
      await cargar();
    } catch (err) {
      TI.ui.showAlert('dashAlert', `No se pudo cargar el panel: ${err.message}`, 'danger', {
        timeout: 0,
      });
    }
  }

  if (TI.panel && typeof TI.panel.registrar === 'function') {
    TI.panel.registrar('dashboard', refrescar);
  }

  if (!TI.panel || TI.panel.seccionActual() === 'dashboard') {
    refrescar();
  }
})(window);
