/**
 * Sistema de Control TI — etiquetas Code128 (Fase 3)
 * ----------------------------------------------------------------------------
 * Genera una etiqueta imprimible con el código de inventario y datos de
 * identificación del equipo. JsBarcode se sirve localmente; el área de
 * impresión se oculta en pantalla y solo se muestra en @media print.
 * ----------------------------------------------------------------------------
 */

(function (window) {
  'use strict';

  const TI = window.TI;
  const esc = TI.utils.escapeHtml;

  function normalizar(equipo) {
    if (!equipo || !equipo.codigo) {
      throw new Error('No hay datos suficientes para generar la etiqueta.');
    }

    const marcaModelo = [equipo.marca, equipo.modelo]
      .filter((value) => String(value || '').trim())
      .join(' ');

    return {
      codigo: TI.utils.normalizeCode(equipo.codigo),
      tipo: String(equipo.tipo || 'Equipo'),
      marcaModelo: marcaModelo || 'Sin marca/modelo',
      serie: String(equipo.serie || 'Sin serie'),
      ubicacion: String(equipo.ubicacion || 'Sin ubicación'),
    };
  }

  function obtenerArea() {
    let area = document.getElementById('etiquetaImpresion');
    if (area) return area;

    area = document.createElement('section');
    area.id = 'etiquetaImpresion';
    area.className = 'asset-label-print';
    area.setAttribute('aria-hidden', 'true');
    document.body.appendChild(area);
    return area;
  }

  function render(equipo) {
    const data = normalizar(equipo);
    const area = obtenerArea();

    area.innerHTML = `
      <article class="asset-label" data-codigo="${esc(data.codigo)}">
        <header class="asset-label-head">
          <span class="asset-label-brand">Control TI</span>
          <span class="asset-label-kind">Inventario informático</span>
        </header>
        <div class="asset-label-code">${esc(data.codigo)}</div>
        <svg class="asset-label-barcode" role="img"
             aria-label="Código de barras Code128 del equipo ${esc(data.codigo)}"></svg>
        <dl class="asset-label-meta">
          <div>
            <dt>Tipo</dt>
            <dd>${esc(data.tipo)}</dd>
          </div>
          <div>
            <dt>Marca / modelo</dt>
            <dd>${esc(data.marcaModelo)}</dd>
          </div>
          <div>
            <dt>Serie</dt>
            <dd>${esc(data.serie)}</dd>
          </div>
          <div>
            <dt>Ubicación</dt>
            <dd>${esc(data.ubicacion)}</dd>
          </div>
        </dl>
        <footer class="asset-label-foot">Sistema de Control TI · Etiqueta de inventario</footer>
      </article>`;

    if (typeof window.JsBarcode !== 'function') {
      throw new Error('No se pudo cargar JsBarcode. Verifique los archivos estáticos.');
    }

    const svg = area.querySelector('.asset-label-barcode');
    try {
      window.JsBarcode(svg, data.codigo, {
        format: 'CODE128',
        width: 2,
        height: 64,
        margin: 0,
        displayValue: true,
        text: data.codigo,
        font: 'Arial',
        fontSize: 16,
        textMargin: 2,
        lineColor: '#000000',
        background: '#ffffff',
        valid: function (valid) {
          if (!valid) throw new Error('El código no es válido para Code128.');
        },
      });
    } catch (err) {
      throw new Error(`No se pudo generar el código de barras: ${err.message}`);
    }

    return area.querySelector('.asset-label');
  }

  function print(equipo) {
    const label = render(equipo);
    window.print();
    return label;
  }

  TI.labels = { render, print };
})(window);
