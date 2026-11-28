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
  const THEME_STORAGE_KEY = 'ticontrol-theme';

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
          : rolRaw === 'solicitante'
            ? 'solicitante'
            : '';
    if (!rol) return null;
    return {
      username: String(user.username),
      rol,
      nombre: String(user.nombre || user.nombreCompleto || user.username),
      email: String(user.email || ''),
      facultadNombre: String(user.facultadNombre || ''),
      facultades: Array.isArray(user.facultades)
        ? user.facultades
            .filter((facultad) => facultad && facultad.id)
            .map((facultad) => ({
              id: Number(facultad.id),
              nombre: String(facultad.nombre || ''),
            }))
        : [],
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

  function isTecnico() {
    return Boolean(currentUser && currentUser.rol === 'tecnico');
  }

  function isSolicitante() {
    return Boolean(currentUser && currentUser.rol === 'solicitante');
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
        throw new Error('Correo o contraseña incorrectos.');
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

  function leerTema() {
    try {
      const guardado = window.localStorage.getItem(THEME_STORAGE_KEY);
      if (guardado === 'light' || guardado === 'dark') return guardado;
    } catch (err) {}
    return document.documentElement.dataset.bsTheme === 'light' ? 'light' : 'dark';
  }

  function aplicarTema(tema, guardar) {
    const valor = tema === 'light' ? 'light' : 'dark';
    document.documentElement.dataset.bsTheme = valor;
    document.documentElement.style.colorScheme = valor;

    const themeColor = document.querySelector('meta[name="theme-color"]');
    if (themeColor) {
      themeColor.content = valor === 'light' ? '#f4f7fb' : '#0d1017';
    }

    document.querySelectorAll('[data-theme-option]').forEach((boton) => {
      const activo = boton.dataset.themeOption === valor;
      boton.classList.toggle('is-active', activo);
      boton.setAttribute('aria-checked', String(activo));
    });

    if (guardar) {
      try {
        window.localStorage.setItem(THEME_STORAGE_KEY, valor);
      } catch (err) {}
    }
  }

  function initTema() {
    aplicarTema(leerTema(), false);
    document.querySelectorAll('[data-theme-option]').forEach((boton) => {
      boton.addEventListener('click', () => {
        aplicarTema(boton.dataset.themeOption, true);
      });
    });
  }

  /**
   * Menú desplegable del usuario: apertura/cierre con clic, Escape, clic
   * fuera y navegación con flechas. El estado visual se controla con
   * `.is-open` y `aria-expanded` para mantener la accesibilidad.
   */
  function initUserMenu() {
    const menu = document.querySelector('[data-user-menu]');
    if (!menu) return;
    const toggle = menu.querySelector('[data-user-menu-toggle]');
    const panel = menu.querySelector('.user-menu-panel');
    if (!toggle || !panel) return;

    const items = Array.from(panel.querySelectorAll('[data-user-menu-item]'));
    let abierto = false;

    function pintarEstado() {
      menu.classList.toggle('is-open', abierto);
      toggle.setAttribute('aria-expanded', String(abierto));
      panel.setAttribute('aria-hidden', String(!abierto));
    }

    function abrir(enfocarPrimero) {
      if (abierto) return;
      abierto = true;
      pintarEstado();
      if (enfocarPrimero && items[0]) {
        window.requestAnimationFrame(() => {
          items[0].focus({ preventScroll: true });
        });
      }
    }

    function cerrar(devolverFoco) {
      if (!abierto) return;
      abierto = false;
      pintarEstado();
      if (devolverFoco) {
        toggle.focus({ preventScroll: true });
      }
    }

    toggle.addEventListener('click', () => {
      if (abierto) {
        cerrar(false);
      } else {
        abrir(false);
      }
    });

    toggle.addEventListener('keydown', (event) => {
      if (event.key === 'ArrowDown') {
        event.preventDefault();
        abrir(true);
      }
    });

    panel.addEventListener('keydown', (event) => {
      const navegables = ['ArrowDown', 'ArrowUp', 'Home', 'End'];
      if (!navegables.includes(event.key) || items.length === 0) return;
      event.preventDefault();
      const actual = items.indexOf(document.activeElement);
      let destino = 0;
      if (event.key === 'ArrowUp') {
        destino = actual <= 0 ? items.length - 1 : actual - 1;
      } else if (event.key === 'ArrowDown') {
        destino = actual === items.length - 1 ? 0 : actual + 1;
      } else if (event.key === 'End') {
        destino = items.length - 1;
      }
      items[destino].focus({ preventScroll: true });
    });

    panel.addEventListener('click', (event) => {
      if (event.target.closest('[data-user-menu-item]') && !event.target.closest('[data-theme-option]')) {
        cerrar(false);
      }
    });

    document.addEventListener('click', (event) => {
      if (abierto && !menu.contains(event.target)) {
        cerrar(false);
      }
    });

    document.addEventListener('keydown', (event) => {
      if (abierto && event.key === 'Escape') {
        event.preventDefault();
        cerrar(true);
      }
    });
  }

  /** Pinta nombre/rol, oculta acciones de admin y conecta los enlaces de salida. */
  function initUI() {
    const user = currentUser;
    if (!user) return null;
    const rolLabel =
      user.rol === 'administrador'
        ? 'Administrador'
        : user.rol === 'solicitante'
          ? 'Solicitante'
          : 'Técnico';

    document.querySelectorAll('[data-user-name], #userName').forEach((el) => {
      el.textContent = user.nombre;
    });
    document.querySelectorAll('[data-user-role], #userRol').forEach((el) => {
      el.textContent = rolLabel;
    });
    document.querySelectorAll('[data-user-email]').forEach((el) => {
      el.textContent = user.email || 'Sin correo registrado';
    });
    const facultadTexto =
      user.rol === 'tecnico'
        ? user.facultades.length
          ? `Facultades: ${user.facultades.map((facultad) => facultad.nombre).join(', ')}`
          : 'Sin facultades asignadas'
        : user.facultadNombre
          ? `Facultad: ${user.facultadNombre}`
          : '';
    document.querySelectorAll('[data-user-facultad]').forEach((el) => {
      el.textContent = facultadTexto;
      el.classList.toggle('d-none', !facultadTexto);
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
    document.querySelectorAll('[data-roles]').forEach((el) => {
      const permitidos = String(el.dataset.roles || '')
        .split(',')
        .map((r) => limpiarRol(r.trim()))
        .map((r) => (r === 'admin' ? 'administrador' : r))
        .filter(Boolean);
      el.classList.toggle('d-none', !permitidos.includes(user.rol));
    });
    document.querySelectorAll('[data-logout]').forEach((el) => {
      el.addEventListener('click', (event) => {
        event.preventDefault();
        logout();
      });
    });
    initUserMenu();
    initTema();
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
    isTecnico,
    isSolicitante,
    requireAuth,
    login,
    logout,
    initUI,
  };

  TI.auth.initUI();
})(window);
