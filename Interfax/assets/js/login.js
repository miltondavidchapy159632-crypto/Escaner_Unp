/**
 * Sistema de Control TI — login.js (Fase 0)
 * ----------------------------------------------------------------------------
 * Usa la sesión de demostración compartida (TI.auth). Al conectar Django, solo
 * hay que reemplazar TI.auth.login() por POST /api/auth/login/ y TI.auth.save()
 * por la sesión real del servidor.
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
      const user = await TI.auth.login(username, password);
      TI.auth.save(user, rememberInput.checked);
      redirigiendo = true;
      TI.ui.showAlert(
        'loginAlert',
        `Bienvenido, ${user.nombre}. Redirigiendo al sistema…`,
        'success',
        { timeout: 0, scroll: false }
      );
      window.setTimeout(() => {
        window.location.href = 'equipos.html';
      }, 650);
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
