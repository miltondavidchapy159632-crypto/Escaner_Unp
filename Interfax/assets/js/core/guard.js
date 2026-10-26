/**
 * Sistema de Control TI — guardia de sesión (Fase 0)
 * ----------------------------------------------------------------------------
 * Se carga en el <head> de las pantallas protegidas para redirigir al login
 * antes de pintar contenido. La autorización real se hará en Django (Fase 1).
 * ----------------------------------------------------------------------------
 */

(function (window) {
  'use strict';

  const KEY = 'ti_user';
  const ROLES = ['administrador', 'tecnico'];

  function leer(storage) {
    try {
      const raw = storage.getItem(KEY);
      if (!raw) return null;
      const user = JSON.parse(raw);
      if (!user || !user.username || !ROLES.includes(user.rol)) return null;
      return user;
    } catch (_err) {
      return null;
    }
  }

  const user = leer(window.sessionStorage) || leer(window.localStorage);
  if (!user) {
    try {
      window.sessionStorage.removeItem(KEY);
      window.localStorage.removeItem(KEY);
    } catch (_err) {
      /* ignorar */
    }
    window.location.replace('index.html');
  }
})(window);
