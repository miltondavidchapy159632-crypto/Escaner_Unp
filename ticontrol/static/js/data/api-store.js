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

  const data = {
    mode: 'api',

    // ---------- Catálogos ----------
    listEquipos() {
      return api.get('/equipos/');
    },

    getEquipo(codigo) {
      return api.get(`/equipos/${codigoUrl(codigo)}/`);
    },

    listEmpleados() {
      return api.get('/empleados/');
    },

    listAreas() {
      return api.get('/areas/');
    },

    listTecnicos() {
      return api.get('/tecnicos/');
    },

    // ---------- Equipos ----------
    createEquipo(payload) {
      return api.post('/equipos/', payload);
    },

    updateEquipo(codigo, payload) {
      return api.patch(`/equipos/${codigoUrl(codigo)}/`, payload);
    },

    // ---------- Asignaciones ----------
    listAsignaciones() {
      return api.get('/asignaciones/');
    },

    getAsignacion(id) {
      return api.get(`/asignaciones/${idUrl(id)}/`);
    },

    equiposDisponibles() {
      return api.get('/equipos/disponibles/');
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
    listMantenimientos() {
      return api.get('/mantenimientos/');
    },

    getMantenimiento(id) {
      return api.get(`/mantenimientos/${idUrl(id)}/`);
    },

    createMantenimiento(payload) {
      return api.post('/mantenimientos/', payload);
    },

    // ---------- Mis equipos y Solicitudes ----------
    listMisEquipos() {
      return api.get('/mis-equipos/');
    },

    listSolicitudes() {
      return api.get('/solicitudes/');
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
    listUsuarios() {
      return api.get('/usuarios/');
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
    stats() {
      return api.get('/estadisticas/');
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

    // ---------- Utilidades de presentación ----------
    nombreEmpleado() {
      return '—';
    },

    detalleEmpleado() {
      return '—';
    },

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
