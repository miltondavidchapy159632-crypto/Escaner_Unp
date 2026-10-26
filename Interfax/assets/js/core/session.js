/**
 * Sistema de Control TI — sesión de demostración (Fase 0)
 * ----------------------------------------------------------------------------
 * Guarda el usuario en sessionStorage o localStorage (Recordarme), pinta la
 * barra superior y oculta acciones de administrador. En la Fase 1/2 se
 * reemplaza por la sesión real de Django; el frontend solo consume TI.auth.
 *
 * Aviso: esto NO es seguridad real. La autorización definitiva va en Django.
 * ----------------------------------------------------------------------------
 */

(function (window) {
  'use strict';

  const TI = window.TI;
  const SESSION_KEY = 'ti_user';
  const ROLES = ['administrador', 'tecnico'];

  function readFrom(storage) {
    try {
      const raw = storage.getItem(SESSION_KEY);
      if (!raw) return null;
      const user = JSON.parse(raw);
      if (!user || !user.username || !ROLES.includes(user.rol)) return null;
      return {
        username: String(user.username),
        rol: user.rol,
        nombre: user.nombre || user.username,
      };
    } catch (_err) {
      return null;
    }
  }

  function get() {
    return readFrom(window.sessionStorage) || readFrom(window.localStorage);
  }

  function clear() {
    try {
      window.sessionStorage.removeItem(SESSION_KEY);
    } catch (_err) {
      /* ignorar */
    }
    try {
      window.localStorage.removeItem(SESSION_KEY);
    } catch (_err) {
      /* ignorar */
    }
  }

  function save(user, remember) {
    const clean = {
      username: String(user.username),
      rol: user.rol,
      nombre: user.nombre || user.username,
    };
    if (!ROLES.includes(clean.rol)) {
      throw new Error('El rol del usuario no es válido.');
    }
    clear();
    try {
      const storage = remember ? window.localStorage : window.sessionStorage;
      storage.setItem(SESSION_KEY, JSON.stringify(clean));
    } catch (_err) {
      throw new Error(
        'El navegador bloqueó el almacenamiento de sesión. Abra el proyecto con http://localhost y habilite el almacenamiento.'
      );
    }
    return clean;
  }

  function isAdmin() {
    const user = get();
    return Boolean(user && user.rol === 'administrador');
  }

  function requireAuth() {
    const user = get();
    if (!user) {
      window.location.replace('index.html');
      return null;
    }
    return user;
  }

  /** Login simulado; en la Fase 2 se cambia por POST /api/auth/login/. */
  async function login(username, password) {
    await new Promise((resolve) => setTimeout(resolve, 550));
    const normalized = String(username ?? '').trim().toLowerCase();
    const usuarios = (window.TI_MOCK_DATA && window.TI_MOCK_DATA.usuarios) || [];
    const user = usuarios.find(
      (u) =>
        String(u.username).toLowerCase() === normalized &&
        u.password === password &&
        u.activo !== false
    );
    if (!user) {
      throw new Error('Usuario o contraseña incorrectos.');
    }
    return { username: user.username, rol: user.rol, nombre: user.nombre };
  }

  function logout() {
    clear();
    window.location.replace('index.html');
  }

  /** Pinta nombre/rol, oculta acciones de admin y conecta los enlaces de salida. */
  function initUI() {
    const user = get();
    if (!user) return null;
    const rolLabel = user.rol === 'administrador' ? 'Administrador' : 'Técnico';

    document.querySelectorAll('[data-user-name]').forEach((el) => {
      el.textContent = user.nombre;
    });
    document.querySelectorAll('[data-user-role]').forEach((el) => {
      el.textContent = rolLabel;
    });
    // Compatibilidad con los ids usados en las pantallas actuales.
    document.querySelectorAll('#userName').forEach((el) => {
      el.textContent = user.nombre;
    });
    document.querySelectorAll('#userRol').forEach((el) => {
      el.textContent = rolLabel;
    });
    document.querySelectorAll('[data-admin-only]').forEach((el) => {
      el.classList.toggle('d-none', user.rol !== 'administrador');
    });
    document.querySelectorAll('[data-logout]').forEach((el) => {
      el.addEventListener('click', (event) => {
        event.preventDefault();
        logout();
      });
    });
    return user;
  }

  TI.auth = {
    KEY: SESSION_KEY,
    get,
    save,
    clear,
    isAdmin,
    requireAuth,
    login,
    logout,
    initUI,
  };

  TI.auth.initUI();
})(window);
