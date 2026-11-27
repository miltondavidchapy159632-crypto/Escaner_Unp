/**
 * Sistema de Control TI — inicio de sesión (split-screen)
 * ----------------------------------------------------------------------------
 * La autenticación sigue siendo la misma: POST /api/auth/login/ con la sesión
 * de Django y la cookie CSRF que administra TI.api. Este archivo agrega:
 *  - Un perfil recordado local (solo correo, nombre y rol; nunca contraseña)
 *    para mostrar la vista rápida "Continuar".
 *  - El cambio suave entre la vista rápida y el formulario tradicional.
 *  - El acceso rápido mediante la Credential Management API del navegador.
 *    Si el navegador no la soporta o no tiene la credencial guardada, se
 *    muestra el formulario con el correo precargado.
 * ----------------------------------------------------------------------------
 */

(function (window) {
  'use strict';

  const TI = window.TI;
  if (!TI || !TI.auth) {
    console.warn('[TI] login.js necesita que TI.auth esté disponible.');
    return;
  }

  const REMEMBER_KEY = 'ti.login.profile.v2';
  const REMEMBER_TTL = 180 * 24 * 60 * 60 * 1000; // 180 días

  const form = document.getElementById('loginForm');
  const emailInput = document.getElementById('username');
  const passwordInput = document.getElementById('password');
  const toggleBtn = document.getElementById('togglePassword');
  const rememberInput = document.getElementById('remember');
  const loginBtn = document.getElementById('loginBtn');
  const btnText = document.getElementById('loginBtnText');
  const spinner = document.getElementById('loginSpinner');

  const quickView = document.getElementById('quickLoginView');
  const formView = document.getElementById('loginFormView');
  const quickAvatar = document.getElementById('quickAvatar');
  const quickName = document.getElementById('quickName');
  const quickMeta = document.getElementById('quickMeta');
  const quickFirstName = document.getElementById('quickFirstName');
  const quickContinue = document.getElementById('quickContinue');
  const quickContinueText = document.getElementById('quickContinueText');
  const quickContinueIcon = document.getElementById('quickContinueIcon');
  const quickSpinner = document.getElementById('quickSpinner');
  const switchProfile = document.getElementById('switchProfile');
  const backToQuick = document.getElementById('backToQuick');

  let remembered = readProfile();

  // ---------- Perfil recordado (solo datos visibles) ----------
  function normalizeRole(value) {
    const role = String(value || '')
      .normalize('NFD')
      .replace(/[\u0300-\u036f]/g, '')
      .toLowerCase();
    if (role === 'admin' || role === 'administrador') return 'administrador';
    if (role === 'tecnico') return 'tecnico';
    if (role === 'solicitante') return 'solicitante';
    return '';
  }

  function readProfile() {
    try {
      const raw = window.localStorage.getItem(REMEMBER_KEY);
      if (!raw) return null;
      const data = JSON.parse(raw);
      if (!data || !data.email) return null;
      const savedAt = Number(data.savedAt) || 0;
      if (savedAt && Date.now() - savedAt > REMEMBER_TTL) {
        window.localStorage.removeItem(REMEMBER_KEY);
        return null;
      }
      return {
        email: String(data.email).trim().toLowerCase(),
        nombre: String(data.nombre || data.email),
        rol: normalizeRole(data.rol),
        savedAt,
      };
    } catch (_err) {
      return null;
    }
  }

  function saveProfile(profile) {
    try {
      const data = {
        email: String(profile.email || '').trim().toLowerCase(),
        nombre: String(profile.nombre || profile.email || ''),
        rol: normalizeRole(profile.rol),
        savedAt: Date.now(),
      };
      if (!data.email) return null;
      window.localStorage.setItem(REMEMBER_KEY, JSON.stringify(data));
      return data;
    } catch (_err) {
      return null;
    }
  }

  function clearProfile() {
    try {
      window.localStorage.removeItem(REMEMBER_KEY);
    } catch (_err) {
      /* almacenamiento no disponible */
    }
  }

  function initials(name) {
    const parts = String(name || '')
      .trim()
      .split(/\s+/)
      .filter(Boolean);
    const value = parts
      .slice(0, 2)
      .map((part) => part.charAt(0))
      .join('')
      .toUpperCase();
    return value || 'TI';
  }

  function firstName(name) {
    const parts = String(name || '')
      .trim()
      .split(/\s+/)
      .filter(Boolean);
    return parts[0] || 'de nuevo';
  }

  function roleLabel(role) {
    if (role === 'administrador') return 'Administrador';
    if (role === 'tecnico') return 'Técnico';
    if (role === 'solicitante') return 'Solicitante';
    return 'Usuario';
  }

  function paintProfile(profile) {
    const displayName = profile.nombre || profile.email;
    quickAvatar.textContent = initials(displayName);
    quickName.textContent = displayName;
    quickMeta.textContent = `${profile.email} · ${roleLabel(profile.rol)}`;
    quickFirstName.textContent = firstName(displayName);
  }

  // ---------- Validación de campos ----------
  function markInvalidFields() {
    form.querySelectorAll('.login-field').forEach((field) => {
      const control = field.querySelector('.form-control');
      field.classList.toggle('has-error', Boolean(control && !control.checkValidity()));
    });
  }

  function resetValidation() {
    form.classList.remove('was-validated');
    form.querySelectorAll('.login-field.has-error').forEach((field) => {
      field.classList.remove('has-error');
    });
  }

  // ---------- Cambio de vista ----------
  function showView(name, options) {
    const opts = options || {};
    const isQuick = name === 'quick' && Boolean(remembered);

    quickView.hidden = !isQuick;
    formView.hidden = isQuick;
    backToQuick.classList.toggle('d-none', !remembered || isQuick);
    TI.ui.hideAlert('loginAlert');

    if (isQuick) {
      paintProfile(remembered);
      if (opts.focus) quickContinue.focus();
      return;
    }

    if (opts.focus) {
      window.requestAnimationFrame(() => {
        if (opts.focus === 'password' && emailInput.value.trim()) {
          passwordInput.focus();
        } else {
          emailInput.focus();
        }
      });
    }
  }

  // ---------- Acceso rápido con la credencial del navegador ----------
  function supportsPasswordCredentials() {
    return Boolean(
      window.PasswordCredential &&
        window.navigator.credentials &&
        typeof window.navigator.credentials.get === 'function'
    );
  }

  async function readBrowserCredential() {
    if (!supportsPasswordCredentials()) return null;
    try {
      const credential = await window.navigator.credentials.get({
        password: true,
        mediation: 'optional',
      });
      return credential && credential.password ? credential : null;
    } catch (err) {
      const silent = ['NotAllowedError', 'NotSupportedError', 'SecurityError', 'AbortError'];
      if (!err || !silent.includes(err.name)) {
        console.warn('[TI] No se pudo leer la credencial del navegador.', err);
      }
      return null;
    }
  }

  function storeBrowserCredential(email, password, displayName) {
    if (!rememberInput.checked) return;
    if (
      !window.PasswordCredential ||
      !window.navigator.credentials ||
      typeof window.navigator.credentials.store !== 'function'
    ) {
      return;
    }
    try {
      const credential = new window.PasswordCredential({
        id: email,
        password,
        name: displayName || email,
      });
      const result = window.navigator.credentials.store(credential);
      if (result && typeof result.catch === 'function') {
        result.catch(() => {
          /* el usuario o el navegador pueden rechazar el guardado */
        });
      }
    } catch (_err) {
      /* el acceso rápido simplemente usará el formulario */
    }
  }

  // ---------- Redirección posterior al login ----------
  function redirectAfterLogin(user) {
    TI.ui.showAlert(
      'loginAlert',
      `Bienvenido, ${user.nombre}. Redirigiendo al sistema…`,
      'success',
      { timeout: 0, scroll: false }
    );
    const params = new URLSearchParams(window.location.search);
    const next = params.get('next');
    const destino =
      next && next.startsWith('/') && !next.startsWith('//') ? next : 'panel.html';
    window.setTimeout(() => {
      window.location.assign(destino);
    }, 400);
  }

  // ---------- Mostrar / ocultar contraseña ----------
  toggleBtn.addEventListener('click', () => {
    const visible = passwordInput.type === 'text';
    passwordInput.type = visible ? 'password' : 'text';
    toggleBtn.innerHTML = visible
      ? '<i class="bi bi-eye"></i>'
      : '<i class="bi bi-eye-slash"></i>';
    toggleBtn.setAttribute(
      'aria-label',
      visible ? 'Mostrar contraseña' : 'Ocultar contraseña'
    );
    passwordInput.focus();
  });

  // ---------- Vista rápida ----------
  switchProfile.addEventListener('click', () => {
    emailInput.value = '';
    passwordInput.value = '';
    resetValidation();
    showView('form', { focus: 'email' });
  });

  backToQuick.addEventListener('click', () => {
    if (!remembered) return;
    passwordInput.value = '';
    resetValidation();
    showView('quick', { focus: true });
  });

  quickContinue.addEventListener('click', async () => {
    if (!remembered) return;

    TI.ui.hideAlert('loginAlert');
    setQuickLoading(true);
    let redirigiendo = false;

    try {
      const credential = await readBrowserCredential();
      const credentialEmail = String((credential && credential.id) || '')
        .trim()
        .toLowerCase();
      if (
        credential &&
        credential.password &&
        credentialEmail === remembered.email
      ) {
        const user = await TI.auth.login(credentialEmail, credential.password, true);
        remembered = saveProfile({
          email: user.email,
          nombre: user.nombre,
          rol: user.rol,
        });
        redirigiendo = true;
        redirectAfterLogin(user);
        return;
      }

      // Sin una credencial de esta cuenta: se continúa en el formulario con el
      // correo precargado. La contraseña la sigue validando Django.
      emailInput.value = remembered.email;
      passwordInput.value = '';
      resetValidation();
      showView('form', { focus: 'password' });
      TI.ui.showAlert(
        'loginAlert',
        `Confirma tu contraseña para continuar con ${remembered.email}.`,
        'info',
        { timeout: 7000, scroll: false }
      );
    } catch (err) {
      TI.ui.showAlert(
        'loginAlert',
        err.message || 'No se pudo iniciar sesión.',
        'danger',
        { timeout: 0, scroll: false }
      );
    } finally {
      if (!redirigiendo) setQuickLoading(false);
    }
  });

  // ---------- Formulario tradicional ----------
  form.addEventListener('submit', async (event) => {
    event.preventDefault();
    TI.ui.hideAlert('loginAlert');

    if (!form.checkValidity()) {
      form.classList.add('was-validated');
      markInvalidFields();
      return;
    }

    const email = emailInput.value.trim();
    const password = passwordInput.value;
    let redirigiendo = false;

    setLoading(true);

    try {
      const user = await TI.auth.login(email, password, rememberInput.checked);

      if (rememberInput.checked) {
        remembered = saveProfile({
          email: user.email,
          nombre: user.nombre,
          rol: user.rol,
        });
        storeBrowserCredential(user.email, password, user.nombre);
      } else {
        clearProfile();
        remembered = null;
      }

      redirigiendo = true;
      redirectAfterLogin(user);
    } catch (err) {
      TI.ui.showAlert(
        'loginAlert',
        err.message || 'No se pudo iniciar sesión.',
        'danger',
        { timeout: 0, scroll: false }
      );
    } finally {
      if (!redirigiendo) setLoading(false);
    }
  });

  form.addEventListener('input', () => {
    if (form.classList.contains('was-validated')) markInvalidFields();
  });

  function setLoading(loading) {
    loginBtn.disabled = loading;
    spinner.classList.toggle('d-none', !loading);
    btnText.innerHTML = loading
      ? 'Verificando…'
      : '<i class="bi bi-box-arrow-in-right" aria-hidden="true"></i>Ingresar';
  }

  function setQuickLoading(loading) {
    quickContinue.disabled = loading;
    switchProfile.disabled = loading;
    quickSpinner.classList.toggle('d-none', !loading);
    quickContinueIcon.classList.toggle('d-none', loading);
    quickContinueText.textContent = loading ? 'Verificando…' : 'Continuar';
  }

  // ---------- Estado inicial ----------
  if (remembered) {
    // Si el perfil ya estaba recordado, el formulario conserva esa preferencia
    // al usar "Usar otro perfil" o al continuar sin credencial del navegador.
    rememberInput.checked = true;
    showView('quick');
  } else {
    showView('form');
  }
})(window);
