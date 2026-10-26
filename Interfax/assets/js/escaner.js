/**
 * Sistema de Control TI — escaner.js (Fase 0)
 * ----------------------------------------------------------------------------
 * - Consulta la ficha real del repositorio demo (equipo + responsable + historial).
 * - Usa BarcodeDetector cuando el navegador lo soporta; si no, mantiene cámara
 *   como vista previa y deja lector USB / ingreso manual.
 * - Los enlaces "Ver en inventario" y "Registrar mantenimiento" llevan el código
 *   para que las otras pantallas abran directamente la ficha correspondiente.
 * ----------------------------------------------------------------------------
 */

(function (window) {
  'use strict';

  const TI = window.TI;
  const sesion = TI.auth.get();
  if (!sesion) return;

  const esc = TI.utils.escapeHtml;
  const viewport = document.getElementById('viewport');
  const video = document.getElementById('camera');
  const placeholder = document.getElementById('cameraPlaceholder');
  const status = document.getElementById('cameraStatus');
  const btnCamara = document.getElementById('btnCamara');
  const alertBox = document.getElementById('pageAlert');
  const ficha = document.getElementById('fichaEquipo');
  const fichaCodigo = document.getElementById('fichaCodigo');
  const fichaEstado = document.getElementById('fichaEstado');
  const fichaBody = document.getElementById('fichaBody');
  const btnVerInventario = document.getElementById('btnVerInventario');
  const btnRegistrarMantenimiento = document.getElementById('btnRegistrarMantenimiento');
  const codigoManual = document.getElementById('codigoManual');

  let stream = null;
  let camaraActiva = false;
  let detector = null;
  let scanTimer = null;
  let ultimoCodigo = '';
  let buscando = false;

  const soportaDetector = 'BarcodeDetector' in window;

  btnCamara.addEventListener('click', async () => {
    if (camaraActiva) {
      detenerCamara();
      return;
    }
    await iniciarCamara();
  });

  document.getElementById('btnSimular').addEventListener('click', () => {
    const manual = TI.utils.normalizeCode(codigoManual.value);
    detenerDeteccion();
    viewport.classList.add('scanning');
    status.textContent = 'Leyendo código…';
    window.setTimeout(() => {
      viewport.classList.remove('scanning');
      buscarEquipo(manual || 'TI-LAP-001');
    }, 1200);
  });

  document.getElementById('btnBuscar').addEventListener('click', () => {
    const codigo = TI.utils.normalizeCode(codigoManual.value);
    if (!codigo) {
      TI.ui.showAlert(alertBox, 'Escriba o escanee un código primero (ej. TI-LAP-001).', 'warning');
      return;
    }
    detenerDeteccion();
    buscarEquipo(codigo);
  });

  codigoManual.addEventListener('keydown', (event) => {
    if (event.key === 'Enter') {
      event.preventDefault();
      document.getElementById('btnBuscar').click();
    }
  });

  document.getElementById('btnNuevoEscaneo').addEventListener('click', () => {
    ficha.classList.add('d-none');
    codigoManual.value = '';
    TI.ui.hideAlert(alertBox);
    ultimoCodigo = '';
    status.textContent = camaraActiva
      ? 'Cámara activa. Apunte al siguiente código.'
      : 'Toque “Activar cámara” o use el lector USB / ingreso manual.';
    window.scrollTo({ top: 0, behavior: 'smooth' });
    if (camaraActiva && detector) iniciarDeteccion();
  });

  window.addEventListener('beforeunload', () => {
    detenerDeteccion();
    if (stream) stream.getTracks().forEach((track) => track.stop());
  });

  // ---------- Cámara ----------
  async function iniciarCamara() {
    if (!navigator.mediaDevices || !navigator.mediaDevices.getUserMedia) {
      TI.ui.showAlert(
        alertBox,
        'Este navegador no permite acceder a la cámara. Use el lector USB o el ingreso manual.',
        'warning'
      );
      status.textContent = 'Cámara no disponible.';
      return;
    }

    try {
      stream = await navigator.mediaDevices.getUserMedia({
        video: { facingMode: 'environment' },
        audio: false,
      });
      video.srcObject = stream;
      await video.play();
      if (video.readyState < 2) {
        await new Promise((resolve) => {
          video.addEventListener('loadeddata', resolve, { once: true });
        });
      }
      video.classList.remove('d-none');
      placeholder.classList.add('d-none');
      camaraActiva = true;
      btnCamara.innerHTML = '<i class="bi bi-camera-video-off me-1"></i>Detener cámara';

      if (soportaDetector) {
        try {
          detector = new window.BarcodeDetector({
            formats: ['code_128', 'code_39', 'ean_13', 'qr_code'],
          });
          status.textContent = 'Cámara activa. Apunte al código de barras.';
          iniciarDeteccion();
        } catch (err) {
          console.warn('BarcodeDetector no disponible:', err);
          detector = null;
          status.textContent =
            'Cámara activa. Este navegador no decodifica automáticamente; use el lector USB o el ingreso manual.';
        }
      } else {
        status.textContent =
          'Cámara activa. Este navegador no decodifica automáticamente; use el lector USB o el ingreso manual.';
      }
    } catch (err) {
      console.warn(err);
      TI.ui.showAlert(
        alertBox,
        'No se pudo acceder a la cámara. Use el lector USB o el ingreso manual.',
        'warning'
      );
      status.textContent = 'Cámara no disponible en este dispositivo/navegador.';
      detenerCamara();
    }
  }

  function detenerCamara() {
    detenerDeteccion();
    if (stream) {
      stream.getTracks().forEach((track) => track.stop());
      stream = null;
    }
    camaraActiva = false;
    detector = null;
    video.srcObject = null;
    video.classList.add('d-none');
    placeholder.classList.remove('d-none');
    btnCamara.innerHTML = '<i class="bi bi-camera-video me-1"></i>Activar cámara';
    status.textContent = 'Toque “Activar cámara” o use el lector USB / ingreso manual.';
  }

  function iniciarDeteccion() {
    detenerDeteccion();
    if (!detector || !camaraActiva) return;
    ultimoCodigo = '';

    const detectar = async () => {
      if (!detector || !camaraActiva) return;
      try {
        const codigos = await detector.detect(video);
        if (codigos && codigos.length) {
          const codigo = TI.utils.normalizeCode(codigos[0].rawValue);
          if (codigo && codigo !== ultimoCodigo) {
            ultimoCodigo = codigo;
            beep();
            vibrar();
            detenerDeteccion();
            await buscarEquipo(codigo);
            return;
          }
        }
      } catch (err) {
        // El video puede no estar listo en el primer intento; se reintenta.
      }
      scanTimer = window.setTimeout(detectar, 350);
    };

    detectar();
  }

  function detenerDeteccion() {
    if (scanTimer) {
      window.clearTimeout(scanTimer);
      scanTimer = null;
    }
  }

  // ---------- Consulta ----------
  async function buscarEquipo(codigo) {
    if (buscando) return;
    buscando = true;
    TI.ui.hideAlert(alertBox);

    try {
      const fichaData = await TI.data.getFichaEquipo(codigo);
      const eq = fichaData.equipo;
      const activa = fichaData.asignacionActiva;
      const historial = fichaData.historial;

      fichaCodigo.textContent = eq.codigo;
      fichaEstado.innerHTML = TI.ui.estadoBadge(eq.estado);

      const responsableHtml = activa
        ? `<dt class="col-5">Responsable</dt><dd class="col-7">${esc(activa.empleadoDetalle)}</dd>
           <dt class="col-5">Entrega</dt><dd class="col-7">${esc(
             TI.utils.formatDate(activa.fechaEntrega)
           )}</dd>
           <dt class="col-5">Devolución prevista</dt><dd class="col-7">${esc(
             TI.utils.formatDate(activa.fechaPrevista)
           )}</dd>`
        : '<dt class="col-5">Responsable</dt><dd class="col-7">Sin asignación activa</dd>';

      const historialHtml = historial.length
        ? `<ul class="list-group list-group-flush">
             ${historial
               .map(
                 (m) => `<li class="list-group-item px-0 d-flex justify-content-between align-items-start gap-2">
                   <span>
                     <strong>${esc(TI.utils.formatDate(m.fecha))}</strong> · ${esc(m.tipo)}
                     <span class="d-block small text-muted">${esc(m.tecnicoNombre)}</span>
                   </span>
                   ${TI.ui.estadoBadge(m.resultado)}
                 </li>`
               )
               .join('')}
           </ul>`
        : '<p class="text-muted mb-0">Sin mantenimientos registrados.</p>';

      fichaBody.innerHTML = `
        <dl class="row mb-3">
          <dt class="col-5">Tipo</dt><dd class="col-7">${esc(eq.tipo)}</dd>
          <dt class="col-5">Marca / Modelo</dt><dd class="col-7">${esc(eq.marca)} ${esc(eq.modelo)}</dd>
          <dt class="col-5">Serie</dt><dd class="col-7">${esc(eq.serie)}</dd>
          <dt class="col-5">Adquisición</dt><dd class="col-7">${esc(
            TI.utils.formatDate(eq.fechaAdquisicion)
          )}</dd>
          <dt class="col-5">Ubicación</dt><dd class="col-7">${esc(eq.ubicacion || '—')}</dd>
          ${responsableHtml}
        </dl>
        <h3 class="h6"><i class="bi bi-clock-history me-1"></i>Historial de mantenimiento</h3>
        ${historialHtml}`;

      btnVerInventario.href = `equipos.html?codigo=${encodeURIComponent(eq.codigo)}`;
      const puedeMantener = eq.estado !== 'Dado de baja';
      btnRegistrarMantenimiento.classList.toggle('disabled', !puedeMantener);
      btnRegistrarMantenimiento.setAttribute('aria-disabled', String(!puedeMantener));
      btnRegistrarMantenimiento.href = puedeMantener
        ? `mantenimiento.html?equipo=${encodeURIComponent(eq.codigo)}`
        : '#';

      ficha.classList.remove('d-none');
      ficha.scrollIntoView({ behavior: 'smooth', block: 'start' });
      status.textContent = `Equipo ${eq.codigo} encontrado.`;
    } catch (err) {
      ficha.classList.add('d-none');
      TI.ui.showAlert(alertBox, err.message, 'danger');
      status.textContent = 'Código no encontrado. Intente de nuevo.';
    } finally {
      buscando = false;
    }
  }

  // ---------- Feedback ----------
  function beep() {
    try {
      const Ctx = window.AudioContext || window.webkitAudioContext;
      if (!Ctx) return;
      const ctx = new Ctx();
      const osc = ctx.createOscillator();
      const gain = ctx.createGain();
      osc.frequency.value = 880;
      gain.gain.value = 0.05;
      osc.connect(gain);
      gain.connect(ctx.destination);
      osc.start();
      window.setTimeout(() => {
        osc.stop();
        ctx.close();
      }, 120);
    } catch (_err) {
      /* el sonido es opcional */
    }
  }

  function vibrar() {
    try {
      if (navigator.vibrate) navigator.vibrate(80);
    } catch (_err) {
      /* opcional */
    }
  }
})(window);
