/**
 * Sistema de Control TI — cliente HTTP de la API (Fase 2)
 * ----------------------------------------------------------------------------
 * Centraliza fetch(), cookies de sesión, CSRF, errores de DRF y el indicador
 * de carga. Las pantallas solo consumen TI.api; nunca leen localStorage.
 * ----------------------------------------------------------------------------
 */

(function (window) {
  'use strict';

  const TI = (window.TI = window.TI || {});
  const BASE = '/api';

  class ApiError extends Error {
    constructor(message, status, data) {
      super(message);
      this.name = 'ApiError';
      this.status = status;
      this.data = data;
    }
  }

  function getCookie(name) {
    const cookies = document.cookie ? document.cookie.split(';') : [];
    for (const cookie of cookies) {
      const [key, ...rest] = cookie.trim().split('=');
      if (key === name) return decodeURIComponent(rest.join('='));
    }
    return '';
  }

  function flattenErrors(data) {
    if (!data) return '';
    if (typeof data === 'string') return data;
    if (Array.isArray(data)) {
      return data.map((item) => flattenErrors(item)).filter(Boolean).join(' ');
    }
    if (typeof data === 'object') {
      if (typeof data.detail === 'string') return data.detail;
      const messages = [];
      for (const [field, value] of Object.entries(data)) {
        const text = flattenErrors(value);
        if (!text) continue;
        if (field === 'non_field_errors' || field === 'detail') {
          messages.push(text);
        } else {
          messages.push(text);
        }
      }
      return messages.join(' ');
    }
    return String(data);
  }

  let loader = null;
  let pending = 0;

  function ensureLoader() {
    if (typeof document === 'undefined' || !document.body) return null;
    if (loader) return loader;
    loader = document.getElementById('ti-loading-bar');
    if (!loader) {
      loader = document.createElement('div');
      loader.id = 'ti-loading-bar';
      loader.setAttribute('role', 'progressbar');
      loader.setAttribute('aria-label', 'Cargando datos');
      document.body.prepend(loader);
    }
    return loader;
  }

  function setLoading(active) {
    pending += active ? 1 : -1;
    if (pending < 0) pending = 0;
    const bar = ensureLoader();
    if (bar) bar.classList.toggle('active', pending > 0);
  }

  async function request(path, options) {
    const opts = Object.assign({ method: 'GET' }, options || {});
    const headers = Object.assign({ Accept: 'application/json' }, opts.headers || {});
    let body = opts.body;

    if (body !== undefined && !(body instanceof window.FormData)) {
      if (typeof body !== 'string') body = JSON.stringify(body);
      if (!headers['Content-Type']) headers['Content-Type'] = 'application/json';
    }

    const method = String(opts.method || 'GET').toUpperCase();
    if (!['GET', 'HEAD', 'OPTIONS', 'TRACE'].includes(method)) {
      const token = getCookie('csrftoken');
      if (token) headers['X-CSRFToken'] = token;
    }

    setLoading(true);
    let response;
    try {
      response = await window.fetch(`${BASE}${path}`, {
        method,
        credentials: 'same-origin',
        headers,
        body,
        keepalive: Boolean(opts.keepalive),
      });
    } catch (err) {
      throw new ApiError(
        'No se pudo conectar con el servidor. Verifique que Django esté activo.',
        0,
        null
      );
    } finally {
      setLoading(false);
    }

    let data = null;
    const text = await response.text();
    if (text) {
      try {
        data = JSON.parse(text);
      } catch (_err) {
        data = text;
      }
    }

    if (!response.ok) {
      const message =
        flattenErrors(data) || `La operación falló (HTTP ${response.status}).`;
      if (response.status === 401 && opts.redirectOn401 !== false) {
        const next = `${window.location.pathname}${window.location.search}`;
        window.location.assign(`/?next=${encodeURIComponent(next)}`);
      }
      throw new ApiError(message, response.status, data);
    }

    return data;
  }

  TI.api = {
    BASE,
    ApiError,
    request,
    get(path, options) {
      return request(path, Object.assign({}, options, { method: 'GET' }));
    },
    post(path, body, options) {
      return request(path, Object.assign({}, options, { method: 'POST', body }));
    },
    patch(path, body, options) {
      return request(path, Object.assign({}, options, { method: 'PATCH', body }));
    },
    delete(path, options) {
      return request(path, Object.assign({}, options, { method: 'DELETE' }));
    },
  };
})(window);
