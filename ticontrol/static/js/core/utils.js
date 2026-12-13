/**
 * Sistema de Control TI — utilidades compartidas (Fase 2)
 * ----------------------------------------------------------------------------
 * Centraliza helpers usados por todas las pantallas:
 *  - Fechas en horario local (evita el desfase de toISOString en UTC-5).
 *  - Escape de HTML para evitar XSS al pintar datos con innerHTML.
 *  - Alertas y badges consistentes.
 * ----------------------------------------------------------------------------
 */

(function (window) {
  'use strict';

  const TI = (window.TI = window.TI || {});

  // ---------- Utilidades generales ----------
  const utils = {
    /** Devuelve la fecha de hoy en formato YYYY-MM-DD usando la zona local. */
    hoyLocal() {
      const d = new Date();
      const pad = (n) => String(n).padStart(2, '0');
      return `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}`;
    },

    /** Convierte YYYY-MM-DD a DD/MM/YYYY para mostrar. */
    formatDate(value) {
      if (!value) return '—';
      const iso = String(value).slice(0, 10);
      const parts = iso.split('-');
      if (parts.length !== 3) return String(value);
      return `${parts[2]}/${parts[1]}/${parts[0]}`;
    },

    /** Helper para columnas DataTables: ISO para ordenar/filtrar, local para mostrar. */
    dateCell(value, type) {
      return type === 'display' ? utils.formatDate(value) : value || '';
    },

    /** Escapa texto antes de insertarlo en HTML. */
    escapeHtml(value) {
      return String(value ?? '').replace(/[&<>"']/g, (ch) => ({
        '&': '&amp;',
        '<': '&lt;',
        '>': '&gt;',
        '"': '&quot;',
        "'": '&#39;',
      }[ch]));
    },

    /** Normaliza códigos de equipo: sin espacios y en mayúsculas. */
    normalizeCode(value) {
      return String(value ?? '').trim().toUpperCase();
    },

    /** Indica si una fecha ISO es posterior a hoy (zona local). */
    isFutureDate(value) {
      return Boolean(value) && String(value) > utils.hoyLocal();
    },

    /** Clona objetos/arreglos para no exponer referencias internas. */
    clone(value) {
      if (value === null || value === undefined) return value;
      if (typeof structuredClone === 'function') {
        try {
          return structuredClone(value);
        } catch (_err) {
          /* fallback */
        }
      }
      return JSON.parse(JSON.stringify(value));
    },

    byId(id) {
      return document.getElementById(id);
    },
  };

  // ---------- Componentes de interfaz ----------
  const ui = {
    /**
     * Muestra una alerta Bootstrap.
     * @param {string|HTMLElement} target id o elemento
     * @param {string} message texto plano (no HTML)
     * @param {string} type success | danger | warning | info
     * @param {{timeout?: number, scroll?: boolean}} options
     */
    showAlert(target, message, type, options) {
      const box = typeof target === 'string' ? document.getElementById(target) : target;
      if (!box) return;
      const opts = Object.assign({ timeout: 4000, scroll: true }, options || {});

      if (box._tiAlertTimer) {
        clearTimeout(box._tiAlertTimer);
        box._tiAlertTimer = null;
      }

      box.className = `alert alert-${type || 'info'}`;
      box.textContent = message;
      if (opts.scroll) {
        box.scrollIntoView({ behavior: 'smooth', block: 'center' });
      }
      if (opts.timeout > 0) {
        box._tiAlertTimer = setTimeout(() => {
          box.className = 'alert d-none';
          box.textContent = '';
          box._tiAlertTimer = null;
        }, opts.timeout);
      }
    },

    hideAlert(target) {
      const box = typeof target === 'string' ? document.getElementById(target) : target;
      if (!box) return;
      if (box._tiAlertTimer) {
        clearTimeout(box._tiAlertTimer);
        box._tiAlertTimer = null;
      }
      box.className = 'alert d-none';
      box.textContent = '';
    },

    badge(text, color) {
      return `<span class="badge text-bg-${color || 'light'}">${utils.escapeHtml(text)}</span>`;
    },

    estadoBadge(estado) {
      const mapa = {
        'Operativo': 'pill pill-menta',
        'En reparación': 'pill pill-ambar',
        'Dado de baja': 'pill pill-gris',
      };
      const etiqueta = estado === 'En reparación' ? 'En mantenimiento' : estado;
      return `<span class="${mapa[estado] || 'pill pill-gris'}">${utils.escapeHtml(etiqueta)}</span>`;
    },

    asignacionBadge(activa, vencida) {
      if (activa && vencida) {
        return '<span class="pill pill-coral">Vencida</span>';
      }
      return activa
        ? '<span class="pill pill-iris">Activa</span>'
        : '<span class="pill pill-gris">Devuelta</span>';
    },
  };

  TI.utils = utils;
  TI.ui = ui;
})(window);
