/**
 * Sistema de Control TI — inicio de sesión con Django (Fase 2)
 * ----------------------------------------------------------------------------
 * Envía las credenciales a POST /api/auth/login/. Django crea la sesión y
 * devuelve el usuario; el navegador no almacena la contraseña ni el usuario.
 * ----------------------------------------------------------------------------
 */

(function (window) {
  'use strict';

  const TI = window.TI;
  const form = document.getElementById('loginForm');
  const usernameInput = document.getElementById('username');
  const passwordInput = document.getElementById('password');
  const toggleBtn = document.getElementById('togglePassword');
  const rememberInput = document.getElementById('remember');
  const loginBtn = document.getElementById('loginBtn');
  const btnText = document.getElementById('loginBtnText');
  const spinner = document.getElementById('loginSpinner');

  // --- Mostrar / ocultar contraseña ---
  toggleBtn.addEventListener('click', () => {
    const visible = passwordInput.type === 'text';
    passwordInput.type = visible ? 'password' : 'text';
    toggleBtn.innerHTML = visible
      ? '<i class="bi bi-eye"></i>'
      : '<i class="bi bi-eye-slash"></i>';
    toggleBtn.setAttribute('aria-label', visible ? 'Mostrar contraseña' : 'Ocultar contraseña');
    passwordInput.focus();
  });

  // --- Envío del formulario ---
  form.addEventListener('submit', async (event) => {
    event.preventDefault();
    TI.ui.hideAlert('loginAlert');

    if (!form.checkValidity()) {
      form.classList.add('was-validated');
      return;
    }

    const username = usernameInput.value.trim();
    const password = passwordInput.value;
    let redirigiendo = false;

    setLoading(true);

    try {
      const user = await TI.auth.login(username, password, rememberInput.checked);
      redirigiendo = true;
      TI.ui.showAlert(
        'loginAlert',
        `Bienvenido, ${user.nombre}. Redirigiendo al sistema…`,
        'success',
        { timeout: 0, scroll: false }
      );
      const params = new URLSearchParams(window.location.search);
      const next = params.get('next');
      const destino =
        next && next.startsWith('/') && !next.startsWith('//')
          ? next
          : 'equipos.html';
      window.setTimeout(() => {
        window.location.assign(destino);
      }, 400);
    } catch (err) {
      TI.ui.showAlert('loginAlert', err.message || 'No se pudo iniciar sesión.', 'danger', {
        timeout: 0,
        scroll: false,
      });
    } finally {
      if (!redirigiendo) setLoading(false);
    }
  });

  function setLoading(loading) {
    loginBtn.disabled = loading;
    spinner.classList.toggle('d-none', !loading);
    btnText.innerHTML = loading
      ? 'Verificando…'
      : '<i class="bi bi-box-arrow-in-right me-1"></i>Ingresar';
  }
})(window);
