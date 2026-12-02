/**
 * Sistema de Control TI — dashboard.js
 * ----------------------------------------------------------------------------
 * Tablero de control claro y ejecutivo. Primero un resumen en lenguaje natural,
 * luego indicadores grandes, dos gráficos y las últimas intervenciones. Los
 * detalles secundarios (tipos de equipo, responsables y técnicos) quedan dentro de un
 * bloque plegable para no saturar la pantalla.
 *
 * El backend entrega los datos según el rol: el administrador ve el panorama
 * completo; el técnico ve el inventario de sus facultades y sus intervenciones.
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
  const esTecnico = TI.auth.isTecnico();
  const esc = TI.utils.escapeHtml;
  const fmt = new Intl.NumberFormat('es-EC');

  const filtroFacultad = document.getElementById('dashFacultadFiltro');
  const selectFacultad = document.getElementById('dashFacultad');
  let filtroFacultadConectado = false;

  const PALETA = {
    menta: 'var(--ct-exito)',
    ambar: 'var(--ct-aviso)',
    azul: 'var(--ct-info)',
    iris: 'var(--ct-turquesa)',
    coral: 'var(--ct-peligro)',
    gris: 'var(--ct-gris-texto)',
  };

  const TILES = {
    iris: { bg: 'rgba(45, 212, 191, 0.14)', color: 'var(--ct-acento-texto)' },
    menta: { bg: 'rgba(52, 211, 153, 0.14)', color: 'var(--ct-exito-texto)' },
    ambar: { bg: 'rgba(251, 191, 36, 0.14)', color: 'var(--ct-aviso-texto)' },
    azul: { bg: 'rgba(56, 189, 248, 0.14)', color: 'var(--ct-info-texto)' },
    coral: { bg: 'rgba(248, 113, 113, 0.14)', color: 'var(--ct-peligro-texto)' },
    gris: { bg: 'rgba(148, 163, 184, 0.14)', color: 'var(--ct-gris-texto)' },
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
            <button type="button" class="btn btn-sm btn-outline-secondary" data-ir-seccion="asignaciones">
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
            <button type="button" class="btn btn-sm btn-outline-secondary" data-ir-seccion="asignaciones">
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
          <button type="button" class="btn btn-sm btn-outline-secondary" data-ir-seccion="asignaciones">
            Ir a asignaciones<i class="bi bi-arrow-right ms-1" aria-hidden="true"></i>
          </button>
        </article>`;
    }

    return `
      <article class="dash-focus dash-focus--info">
        <span class="dash-focus-icon"><i class="bi bi-tools" aria-hidden="true"></i></span>
        <div class="dash-focus-copy">
          <span class="dash-focus-eyebrow">Espacio de trabajo</span>
          <h2>Consulta el inventario de tus facultades y registra tus intervenciones</h2>
          <p>Desde Mantenimiento puedes actualizar el estado técnico de cada equipo.</p>
        </div>
        <button type="button" class="btn btn-sm btn-outline-secondary" data-ir-seccion="mantenimiento">
          Ir a mantenimiento<i class="bi bi-arrow-right ms-1" aria-hidden="true"></i>
        </button>
      </article>`;
  }

  function donutCard(equipos) {
    const total = num(equipos.total);
    const operativos = num(equipos.operativos);
    const partes = [
      { etiqueta: 'Operativos', valor: operativos, color: PALETA.menta },
      { etiqueta: 'En mantenimiento', valor: num(equipos.reparacion), color: PALETA.ambar },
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
      : 'var(--ct-pista)';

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

  function resumenFacultades(facultades, opciones = {}) {
    const completo = opciones.completo !== false;
    const filas = Array.isArray(facultades) ? facultades : [];
    const facultadesReales = filas.filter(
      (fila) => fila.facultadId !== null && fila.facultadId !== undefined && fila.facultadId !== ''
    );
    const suma = (campo) => filas.reduce((total, fila) => total + (Number(fila[campo]) || 0), 0);
    const total = suma('total');
    const operativos = suma('operativos');
    const mantenimiento = suma('enMantenimiento');
    const dadosDeBaja = suma('dadosDeBaja');
    const disponibles = suma('disponibles');
    const activas = facultadesReales.filter((fila) => fila.activo !== false).length;
    const equiposFacultades = facultadesReales.reduce(
      (sumaTotal, fila) => sumaTotal + (Number(fila.total) || 0),
      0
    );
    const promedio = facultadesReales.length ? Math.round(equiposFacultades / facultadesReales.length) : 0;
    const porcentaje = (parte, totalComparar) =>
      totalComparar > 0 ? Math.round(((Number(parte) || 0) / Number(totalComparar)) * 100) : 0;
    const ancho = (parte, totalComparar) =>
      totalComparar > 0 ? (((Number(parte) || 0) / Number(totalComparar)) * 100).toFixed(2) : '0.00';

    const indicador = (etiqueta, valor, nota, clase) => `
      <div class="faculty-overview-metric ${clase}">
        <span>${esc(etiqueta)}</span>
        <strong>${n(valor)}</strong>
        <small>${esc(nota)}</small>
      </div>`;

    const tarjetas = filas.length
      ? filas
          .map((fila) => {
            const totalFacultad = Number(fila.total) || 0;
            const sinFacultad =
              fila.facultadId === null || fila.facultadId === undefined || fila.facultadId === '';
            const nombre = fila.facultadNombre || (sinFacultad ? 'Sin facultad' : 'Facultad sin nombre');
            const inactiva = !sinFacultad && fila.activo === false;
            const etiqueta = sinFacultad
              ? '<span class="pill pill-ambar">Sin asignar</span>'
              : inactiva
                ? '<span class="pill pill-gris">Inactiva</span>'
                : '';
            const accion = sinFacultad
              ? '<span class="faculty-unassigned"><i class="bi bi-info-circle me-1"></i>Requiere asignación</span>'
              : `<button type="button" class="btn btn-sm btn-outline-primary faculty-action"
                  data-ir-seccion="equipos" data-facultad="${esc(fila.facultadId)}"
                  aria-label="Ver inventario de ${esc(nombre)}">
                  Ver inventario <i class="bi bi-arrow-right ms-1"></i>
                </button>`;

            return `<article class="faculty-card ${sinFacultad ? 'faculty-card--unassigned' : ''} ${
              inactiva ? 'faculty-card--inactive' : ''
            } ${totalFacultad === 0 ? 'faculty-card--empty' : ''}" data-faculty-card>
              <div class="faculty-card-head">
                <div class="faculty-identity">
                  <span class="faculty-code" aria-hidden="true">${esc(fila.facultadCodigo || '—')}</span>
                  <div>
                    <h3>${esc(nombre)} ${etiqueta}</h3>
                    <p>${totalFacultad ? `${n(totalFacultad)} equipos registrados` : 'Sin equipos registrados'}</p>
                  </div>
                </div>
                <div class="faculty-total">
                  <strong>${n(totalFacultad)}</strong>
                  <span>equipos</span>
                </div>
              </div>
              <div class="faculty-status-label">
                <span>Disponibilidad operativa</span>
                <strong>${porcentaje(fila.operativos, totalFacultad)}%</strong>
              </div>
              <div class="stacked-bar faculty-bar" role="img"
                aria-label="${esc(
                  `${nombre}: ${n(fila.operativos)} operativos, ${n(
                    fila.enMantenimiento
                  )} en mantenimiento y ${n(fila.dadosDeBaja)} dados de baja`
                )}">
                <span style="width: ${ancho(fila.operativos, totalFacultad)}%; background: ${PALETA.menta}"></span>
                <span style="width: ${ancho(fila.enMantenimiento, totalFacultad)}%; background: ${PALETA.ambar}"></span>
                <span style="width: ${ancho(fila.dadosDeBaja, totalFacultad)}%; background: ${PALETA.coral}"></span>
              </div>
              <dl class="faculty-metrics">
                <div class="faculty-metric faculty-metric--success">
                  <dt><i style="background: ${PALETA.menta}"></i>Operativos</dt>
                  <dd>${n(fila.operativos)}</dd>
                </div>
                <div class="faculty-metric faculty-metric--warning">
                  <dt><i style="background: ${PALETA.ambar}"></i>Mantenimiento</dt>
                  <dd>${n(fila.enMantenimiento)}</dd>
                </div>
                <div class="faculty-metric faculty-metric--danger">
                  <dt><i style="background: ${PALETA.coral}"></i>Dados de baja</dt>
                  <dd>${n(fila.dadosDeBaja)}</dd>
                </div>
              </dl>
              <div class="faculty-card-foot">
                <span class="faculty-available"><i class="bi bi-box-seam me-1"></i>${cant(
                  fila.disponibles,
                  'disponible',
                  'disponibles'
                )}</span>
                ${accion}
              </div>
            </article>`;
          })
          .join('')
      : '<div class="chart-empty">No hay facultades registradas.</div>';

    const tituloId = completo ? 'facultyResumenTitle' : 'facultyOverviewTitle';

    return `<section class="chart-card faculty-overview ${
      completo ? 'faculty-overview--full' : 'faculty-overview--compact'
    } mb-3" aria-labelledby="${tituloId}">
      <header class="chart-head">
        <div>
          <h2 class="chart-title" id="${tituloId}">Resumen de facultades</h2>
          <p class="chart-sub">${
            completo
              ? 'Detalle del inventario y acceso por facultad'
              : 'Estado global del inventario de todas las facultades'
          }</p>
        </div>
        <span class="faculty-scope"><i class="bi bi-buildings me-1"></i>Vista global</span>
      </header>
      <div class="faculty-overview-metrics">
        ${indicador('Facultades', facultadesReales.length, `${n(activas)} activas`, 'faculty-overview-metric--iris')}
        ${indicador('Equipos', total, `Promedio ${n(promedio)} por facultad`, 'faculty-overview-metric--blue')}
        ${indicador(
          'Operativos',
          operativos,
          `${porcentaje(operativos, total)}% del inventario`,
          'faculty-overview-metric--success'
        )}
        ${indicador('Disponibles', disponibles, 'Sin asignación activa', 'faculty-overview-metric--neutral')}
      </div>
      <div class="faculty-global-status">
        <div class="faculty-status-label">
          <span>Estado general del inventario</span>
          <strong>${n(total)} equipos</strong>
        </div>
        <div class="stacked-bar faculty-global-bar" role="img"
          aria-label="${esc(
            `Inventario general: ${n(operativos)} operativos, ${n(
              mantenimiento
            )} en mantenimiento y ${n(dadosDeBaja)} dados de baja`
          )}">
          <span style="width: ${ancho(operativos, total)}%; background: ${PALETA.menta}"></span>
          <span style="width: ${ancho(mantenimiento, total)}%; background: ${PALETA.ambar}"></span>
          <span style="width: ${ancho(dadosDeBaja, total)}%; background: ${PALETA.coral}"></span>
        </div>
        <div class="stacked-legend faculty-legend" aria-hidden="true">
          <span><i style="background: ${PALETA.menta}"></i>Operativos <strong>${n(operativos)}</strong> · ${porcentaje(
            operativos,
            total
          )}%</span>
          <span><i style="background: ${PALETA.ambar}"></i>Mantenimiento <strong>${n(mantenimiento)}</strong> · ${porcentaje(
            mantenimiento,
            total
          )}%</span>
          <span><i style="background: ${PALETA.coral}"></i>Dados de baja <strong>${n(dadosDeBaja)}</strong> · ${porcentaje(
            dadosDeBaja,
            total
          )}%</span>
        </div>
      </div>
      ${
        completo
          ? `<div class="faculty-grid">${tarjetas}</div>`
          : `<footer class="faculty-overview-foot">
              <p>Consulta el detalle de cada facultad y su inventario desde el módulo Facultades.</p>
              <button type="button" class="btn btn-sm btn-outline-primary"
                data-ir-seccion="facultades" data-vista="resumen">
                Ver resumen completo <i class="bi bi-arrow-right ms-1"></i>
              </button>
            </footer>`
      }
    </section>`;
  }

  function detallesCard(equipos, responsables, tecnicos) {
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
                'Responsables con más equipos',
                'Asignaciones activas por responsable',
                responsables,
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
  function actualizarFiltroFacultad() {
    if (!filtroFacultad || !selectFacultad) return;
    filtroFacultad.classList.toggle('d-none', !esTecnico);
    selectFacultad.disabled = !esTecnico;
  }

  function poblarFacultadesTecnico(facultades) {
    if (!selectFacultad) return;
    const seleccionada = selectFacultad.value;
    const opciones = ['<option value="">Todas mis facultades</option>'];
    (Array.isArray(facultades) ? facultades : []).forEach((facultad) => {
      if (!facultad || facultad.id === null || facultad.id === undefined || facultad.id === '') {
        return;
      }
      opciones.push(
        `<option value="${esc(facultad.id)}">${esc(
          facultad.nombre || 'Facultad sin nombre'
        )}${facultad.activo === false ? ' (inactiva)' : ''}</option>`
      );
    });
    selectFacultad.innerHTML = opciones.join('');
    if (Array.from(selectFacultad.options).some((option) => option.value === seleccionada)) {
      selectFacultad.value = seleccionada;
    }
  }

  function conectarFiltroFacultad() {
    if (!esTecnico || !selectFacultad || filtroFacultadConectado) return;
    selectFacultad.addEventListener('change', refrescar);
    filtroFacultadConectado = true;
  }

  function actualizarCabecera() {
    actualizarFiltroFacultad();
    const nombre = sesion.nombre || sesion.username;
    document.getElementById('dashSaludo').textContent = `Hola, ${nombre}`;
    document.getElementById('dashSubtitulo').textContent = esAdmin
      ? 'Este es el estado actual de tu inventario y tus operaciones.'
      : esSolicitante
        ? 'Consulta tus equipos asignados y el estado de tus solicitudes.'
        : 'Este es el estado actual del inventario de tus facultades y tu actividad.';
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
    conectarFiltroFacultad();
    document.querySelectorAll(
      '#dashboardCards [data-ir-seccion], #dashboardCards [data-dash-nav]'
    ).forEach((boton) => {
      boton.addEventListener('click', () => {
        const destino = boton.dataset.irSeccion || boton.dataset.dashNav;
        if (!destino || !TI.panel || typeof TI.panel.mostrar !== 'function') return;
        const url = new URL(window.location.href);
        url.searchParams.set('seccion', destino);
        ['codigo', 'equipo', 'solicitud', 'facultad', 'estado', 'vista'].forEach((param) =>
          url.searchParams.delete(param)
        );
        ['facultad', 'estado', 'vista'].forEach((param) => {
          const valor = boton.dataset[param];
          if (valor !== undefined && valor !== '') {
            url.searchParams.set(param, valor);
          }
        });
        window.history.pushState({ seccion: destino }, '', url.toString());
        TI.panel.mostrar(destino);
      });
    });
  }

  function renderAdmin(stats, facultades) {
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
        ${kpi('bi-wrench', 'ambar', equipos.reparacion, 'En mantenimiento', 'Requieren atención')}
        ${kpi('bi-arrow-left-right', 'azul', asignaciones.activas, 'Asignaciones activas', `${n(asignaciones.disponibles)} equipos disponibles`)}
      </div>`
    );

    html += resumenFacultades(facultades, { completo: false });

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

    html += detallesCard(equipos, stats.responsables || [], stats.tecnicos || []);

    document.getElementById('dashboardCards').innerHTML = html;
  }

  function renderTecnico(stats) {
    const equipos = stats.equipos || {};
    const mantenimientos = stats.mantenimientos || {};

    let html = '';

    html += focoOperativo(stats);

    html += seccion(
      'Indicadores principales',
      'Inventario de tus facultades y tu trabajo',
      `<div class="row g-3">
        ${kpi('bi-hdd-stack', 'iris', equipos.total, 'Equipos registrados', 'En tus facultades')}
        ${kpi('bi-check-circle', 'menta', equipos.operativos, 'Equipos operativos', `${n(equipos.porcentajeOperativo)}% del inventario`)}
        ${kpi('bi-wrench', 'ambar', equipos.reparacion, 'En mantenimiento', 'Requieren atención')}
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
    const inventario = stats.inventario || {};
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
        <button type="button" class="btn btn-sm btn-primary" data-ir-seccion="equipos">Ver inventario</button>
        <button type="button" class="btn btn-sm btn-outline-secondary" data-dash-nav="mis-equipos">Ver mis equipos</button>
        <button type="button" class="btn btn-sm btn-outline-secondary" data-dash-nav="solicitudes">Mis solicitudes</button>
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

    html += seccion(
      'Inventario de tu facultad',
      sesion.facultadNombre || 'Consulta el inventario de tu facultad',
      `<div class="row g-3">
        ${kpi('bi-hdd-stack', 'iris', inventario.total, 'Equipos registrados', 'En tu facultad')}
        ${kpi('bi-check-circle', 'menta', inventario.operativos, 'Operativos', 'Listos para uso')}
        ${kpi('bi-wrench', 'ambar', inventario.enMantenimiento, 'En mantenimiento', 'Requieren atención')}
        ${kpi('bi-arrow-left-right', 'gris', inventario.dadosDeBaja, 'Dados de baja', 'Fuera de servicio')}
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
    actualizarCabecera();
    if (esAdmin) {
      const [stats, facultades] = await Promise.all([
        TI.data.stats(),
        TI.data.statsFacultades(),
      ]);
      renderAdmin(stats, facultades);
    } else if (esTecnico) {
      const facultades = await TI.data.listFacultades();
      poblarFacultadesTecnico(facultades);
      const seleccionada = selectFacultad ? selectFacultad.value : '';
      const stats = seleccionada
        ? await TI.data.stats({ facultad: seleccionada })
        : await TI.data.stats();
      renderTecnico(stats);
    } else {
      const stats = await TI.data.stats();
      if (stats.alcance === 'solicitante' || esSolicitante) renderSolicitante(stats);
      else renderTecnico(stats);
    }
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

  TI.resumenFacultades = resumenFacultades;

  if (TI.panel && typeof TI.panel.registrar === 'function') {
    TI.panel.registrar('dashboard', refrescar);
  }

  if (!TI.panel || TI.panel.seccionActual() === 'dashboard') {
    refrescar();
  }
})(window);
