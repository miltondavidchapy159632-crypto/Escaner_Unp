/**
 * Sistema de Control TI — sesión de Django (Fase 2)
 * ----------------------------------------------------------------------------
 * La sesión real vive en una cookie HttpOnly administrada por Django. El
 * servidor renderiza el usuario en cada pantalla protegida para que la barra
 * superior y los controles de rol estén disponibles desde el primer render.
 * La sesión no se guarda en localStorage; la pantalla de acceso puede recordar
 * un perfil no sensible (usuario, nombre y rol) para el selector de cuentas.
 * ----------------------------------------------------------------------------
 */

(function (window) {
  'use strict';

  const TI = window.TI;

  function limpiarRol(valor) {
    return String(valor || '')
      .normalize('NFD')
      .replace(/[\u0300-\u036f]/g, '')
      .toLowerCase();
  }

  function normalizar(user) {
    if (!user || !user.username) return null;
    const rolRaw = limpiarRol(user.rol || user.rolCodigo);
    const rol =
      rolRaw === 'admin' || rolRaw === 'administrador'
        ? 'administrador'
        : rolRaw === 'tecnico'
          ? 'tecnico'
          : '';
    if (!rol) return null;
    return {
      username: String(user.username),
      rol,
      nombre: String(user.nombre || user.nombreCompleto || user.username),
    };
  }

  function leerBootstrap() {
    const node = document.getElementById('ti-user-data');
    if (node) {
      try {
        return normalizar(JSON.parse(node.textContent));
      } catch (err) {
        console.warn('[TI] No se pudo leer el usuario de la plantilla.', err);
      }
    }
    return normalizar(window.TI_BOOTSTRAP_USER);
  }

  let currentUser = leerBootstrap();

  function get() {
    return currentUser;
  }

  function isAdmin() {
    return Boolean(currentUser && currentUser.rol === 'administrador');
  }

  function clear() {
    currentUser = null;
  }

  async function login(username, password, remember) {
    try {
      const data = await TI.api.post(
        '/auth/login/',
        {
          username: String(username || '').trim(),
          password,
          remember: Boolean(remember),
        },
        { redirectOn401: false }
      );
      currentUser = normalizar(data && data.user);
      if (!currentUser) {
        throw new Error('El servidor devolvió un usuario no válido.');
      }
      return currentUser;
    } catch (err) {
      if (err && err.status === 401) {
        throw new Error('Usuario o contraseña incorrectos.');
      }
      throw err;
    }
  }

  async function logout() {
    try {
      await TI.api.post(
        '/auth/logout/',
        {},
        { redirectOn401: false, keepalive: true }
      );
    } catch (err) {
      console.warn('[TI] La sesión ya no estaba activa o no se pudo cerrar.', err);
    }
    currentUser = null;
    // Deja que fetch cierre la conexión antes de navegar; evita un aborted
    // cosmético en las herramientas de red y asegura el cierre de sesión.
    await new Promise((resolve) => window.setTimeout(resolve, 100));
    window.location.replace('/');
  }

  function requireAuth() {
    if (!currentUser) {
      window.location.replace('/');
      return null;
    }
    return currentUser;
  }

  /** Pinta nombre/rol, oculta acciones de admin y conecta los enlaces de salida. */
  function initUI() {
    const user = currentUser;
    if (!user) return null;
    const rolLabel = user.rol === 'administrador' ? 'Administrador' : 'Técnico';

    document.querySelectorAll('[data-user-name], #userName').forEach((el) => {
      el.textContent = user.nombre;
    });
    document.querySelectorAll('[data-user-role], #userRol').forEach((el) => {
      el.textContent = rolLabel;
    });
    document.querySelectorAll('[data-user-avatar]').forEach((el) => {
      const partes = String(user.nombre || user.username)
        .trim()
        .split(/\s+/)
        .filter(Boolean);
      const iniciales = partes
        .slice(0, 2)
        .map((p) => p.charAt(0))
        .join('')
        .toUpperCase();
      el.textContent = iniciales || '?';
    });
    document.querySelectorAll('[data-admin-only]').forEach((el) => {
      el.classList.toggle('d-none', !isAdmin());
    });
    document.querySelectorAll('[data-logout]').forEach((el) => {
      el.addEventListener('click', (event) => {
        event.preventDefault();
        logout();
      });
    });
    return user;
  }

  // Compatibilidad mínima con las pantallas de la Fase 0: la sesión ya no se
  // guarda en el navegador; save() solo devuelve el usuario ya autenticado.
  function save() {
    return currentUser;
  }

  TI.auth = {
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
