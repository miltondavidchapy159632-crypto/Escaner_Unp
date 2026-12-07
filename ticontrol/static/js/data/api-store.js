/**
 * Sistema de Control TI — repositorio de datos conectado a Django (Fase 2)
 * ----------------------------------------------------------------------------
 * Mantiene exactamente la interfaz asíncrona que usaban las pantallas de la
 * Fase 0 (TI.data), pero ahora cada operación se ejecuta contra la API real.
 * La fuente de verdad es PostgreSQL; el navegador no persiste datos.
 * ----------------------------------------------------------------------------
 */

(function (window) {
  'use strict';

  const TI = window.TI;
  const api = TI.api;

  function codigoUrl(codigo) {
    return encodeURIComponent(TI.utils.normalizeCode(codigo));
  }

  function idUrl(id) {
    return encodeURIComponent(Number(id));
  }

  function conQuery(path, params) {
    if (!params) return path;
    const qs = new URLSearchParams();
    Object.entries(params).forEach(([clave, valor]) => {
      if (valor !== '' && valor !== null && valor !== undefined) {
        qs.set(clave, String(valor));
      }
    });
    const query = qs.toString();
    return `${path}${query ? `?${query}` : ''}`;
  }

  const data = {
    mode: 'api',

    // ---------- Catálogos ----------
    listEquipos(params) {
      return api.get(conQuery('/equipos/', params));
    },

    getEquipo(codigo) {
      return api.get(`/equipos/${codigoUrl(codigo)}/`);
    },

    listTecnicos(params) {
      return api.get(conQuery('/tecnicos/', params));
    },

    listFacultades(params) {
      return api.get(conQuery('/facultades/', params));
    },

    createFacultad(payload) {
      return api.post('/facultades/', payload);
    },

    updateFacultad(id, payload) {
      return api.patch(`/facultades/${idUrl(id)}/`, payload);
    },

    // ---------- Equipos ----------
    createEquipo(payload) {
      return api.post('/equipos/', payload);
    },

    updateEquipo(codigo, payload) {
      return api.patch(`/equipos/${codigoUrl(codigo)}/`, payload);
    },

    // ---------- Asignaciones ----------
    listAsignaciones(params) {
      return api.get(conQuery('/asignaciones/', params));
    },

    getAsignacion(id) {
      return api.get(`/asignaciones/${idUrl(id)}/`);
    },

    equiposDisponibles(params) {
      return api.get(conQuery('/equipos/disponibles/', params));
    },

    createAsignacion(payload) {
      const body = Object.assign({}, payload, {
        fechaPrevista: payload.fechaPrevista || null,
      });
      return api.post('/asignaciones/', body);
    },

    devolverAsignacion(id, payload) {
      return api.post(`/asignaciones/${idUrl(id)}/devolver/`, payload);
    },

    // ---------- Mantenimientos ----------
    listMantenimientos(params) {
      return api.get(conQuery('/mantenimientos/', params));
    },

    getMantenimiento(id) {
      return api.get(`/mantenimientos/${idUrl(id)}/`);
    },

    createMantenimiento(payload) {
      return api.post('/mantenimientos/', payload);
    },

    // ---------- Mis equipos y Solicitudes ----------
    listMisEquipos(params) {
      return api.get(conQuery('/mis-equipos/', params));
    },

    listSolicitudes(params) {
      return api.get(conQuery('/solicitudes/', params));
    },

    getSolicitud(id) {
      return api.get(`/solicitudes/${idUrl(id)}/`);
    },

    createSolicitud(payload) {
      return api.post('/solicitudes/', payload);
    },

    updateSolicitud(id, payload) {
      return api.patch(`/solicitudes/${idUrl(id)}/`, payload);
    },

    // ---------- Usuarios (solo administración) ----------
    listUsuarios(params) {
      return api.get(conQuery('/usuarios/', params));
    },

    listSolicitantes(params) {
      return api.get(conQuery('/usuarios/', Object.assign({ rol: 'SOLICITANTE' }, params)));
    },

    createUsuario(payload) {
      return api.post('/usuarios/', payload);
    },

    updateUsuario(username, payload) {
      return api.patch(`/usuarios/${encodeURIComponent(username)}/`, payload);
    },

    // ---------- Ficha completa / escáner ----------
    getFichaEquipo(codigo) {
      return api.get(`/escaner/${codigoUrl(codigo)}/`);
    },

    // ---------- Estadísticas ----------
    stats(params) {
      return api.get(conQuery('/estadisticas/', params));
    },

    statsFacultades() {
      return api.get('/estadisticas/facultades/');
    },

    // ---------- Auditoría (solo administración) ----------
    getAuditoria(params) {
      const qs = new URLSearchParams();
      if (params && params.tipo) qs.set('tipo', params.tipo);
      if (params && params.desde) qs.set('desde', params.desde);
      if (params && params.hasta) qs.set('hasta', params.hasta);
      const query = qs.toString();
      return api.get(`/auditoria/${query ? `?${query}` : ''}`);
    },

    getAuditoriaUsuarios(params) {
      return api.get(conQuery('/auditoria/usuarios/', params));
    },

    getAuditoriaUsuario(username) {
      return api.get(`/auditoria/usuarios/${encodeURIComponent(username)}/`);
    },

    getAuditoriaSesiones(username, params) {
      return api.get(
        conQuery(
          `/auditoria/usuarios/${encodeURIComponent(username)}/sesiones/`,
          params
        )
      );
    },

    getAuditoriaActividad(username, params) {
      return api.get(
        conQuery(
          `/auditoria/usuarios/${encodeURIComponent(username)}/actividad/`,
          params
        )
      );
    },

    // ---------- Utilidades de presentación ----------
    nombreUsuario(username) {
      return username || '—';
    },

    descripcionEquipo() {
      return '—';
    },

    reset() {
      return Promise.reject(
        new Error(
          'Los datos ahora están en PostgreSQL. Use "python manage.py seed_demo --reset" para reiniciar la demo.'
        )
      );
    },
  };

  TI.data = data;
})(window);
