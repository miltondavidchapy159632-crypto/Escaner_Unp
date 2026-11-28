/**
 * Sistema de Control TI — escaner.js (pantalla única, Fase 3)
 * ----------------------------------------------------------------------------
 * - Consulta la ficha real en la API de Django (equipo + responsable + historial).
 * - Usa BarcodeDetector cuando el navegador lo soporta y ZXing como respaldo
 *   local cuando no está disponible. Mantiene lector USB e ingreso manual.
 * - Genera etiquetas Code128 con JsBarcode desde la ficha encontrada.
 * - Los enlaces "Ver en inventario" y "Registrar mantenimiento" navegan a la
 *   sección correspondiente del panel con el código del equipo.
 * - El panel apaga la cámara automáticamente al salir de la sección.
 * ----------------------------------------------------------------------------
 */

(function (window) {
  'use strict';

  const TI = window.TI;
  const sesion = TI.auth.get();
  if (!sesion) return;

  const esc = TI.utils.escapeHtml;
  const viewport = document.getElementById('escViewport');
  const video = document.getElementById('escCamera');
  const placeholder = document.getElementById('escCameraPlaceholder');
  const status = document.getElementById('escCameraStatus');
  const btnCamara = document.getElementById('escBtnCamara');
  const alertBox = document.getElementById('escAlert');
  const ficha = document.getElementById('escFichaEquipo');
  const fichaCodigo = document.getElementById('escFichaCodigo');
  const fichaEstado = document.getElementById('escFichaEstado');
  const fichaBody = document.getElementById('escFichaBody');
  const btnVerInventario = document.getElementById('escBtnVerInventario');
  const btnRegistrarMantenimiento = document.getElementById('escBtnRegistrarMantenimiento');
  const btnImprimirEtiqueta = document.getElementById('escBtnEtiqueta');
  const codigoManual = document.getElementById('escCodigoManual');

  let stream = null;
  let camaraActiva = false;
  let detector = null;
  let zxingReader = null;
  let zxingCanvas = null;
  let motor = 'none';
  let scanTimer = null;
  let ultimoCodigo = '';
  let buscando = false;
  let fichaActual = null;

  const soportaDetector = typeof window.BarcodeDetector === 'function';
  const soportaZXing = Boolean(
    window.ZXing &&
      window.ZXing.MultiFormatReader &&
      window.ZXing.BinaryBitmap &&
      window.ZXing.HTMLCanvasElementLuminanceSource
  );

  /**
   * Elige el motor de decodificación disponible. BarcodeDetector es nativo y
   * rápido; ZXing cubre navegadores que aún no lo implementan.
   */
  function prepararLector() {
    if (soportaDetector) {
      try {
        detector = new window.BarcodeDetector({
          formats: ['code_128', 'code_39', 'ean_13', 'qr_code'],
        });
        motor = 'barcode-detector';
        viewport.dataset.scanEngine = motor;
        status.textContent = 'Cámara activa. Escaneo con BarcodeDetector.';
        iniciarDeteccion();
        return;
      } catch (err) {
        console.warn('BarcodeDetector no disponible:', err);
        detector = null;
      }
    }

    if (soportaZXing) {
      motor = 'zxing';
      viewport.dataset.scanEngine = motor;
      status.textContent = 'Cámara activa. Escaneo con ZXing (compatibilidad ampliada).';
      iniciarDeteccion();
      return;
    }

    motor = 'none';
    viewport.dataset.scanEngine = motor;
    status.textContent =
      'Cámara activa. Este navegador no decodifica automáticamente; use el lector USB o el ingreso manual.';
  }

  btnCamara.addEventListener('click', async () => {
    if (camaraActiva) {
      detenerCamara();
      return;
    }
    await iniciarCamara();
  });

  document.getElementById('escBtnSimular').addEventListener('click', () => {
    const manual = TI.utils.normalizeCode(codigoManual.value);
    detenerDeteccion();
    viewport.classList.add('scanning');
    status.textContent = 'Leyendo código…';
    window.setTimeout(() => {
      viewport.classList.remove('scanning');
      buscarEquipo(manual || 'TI-LAP-001');
    }, 1200);
  });

  document.getElementById('escBtnBuscar').addEventListener('click', () => {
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
      document.getElementById('escBtnBuscar').click();
    }
  });

  document.getElementById('escBtnNuevoEscaneo').addEventListener('click', () => {
    ficha.classList.add('d-none');
    fichaActual = null;
    btnImprimirEtiqueta.disabled = true;
    codigoManual.value = '';
    TI.ui.hideAlert(alertBox);
    ultimoCodigo = '';
    status.textContent = camaraActiva
      ? 'Cámara activa. Apunte al siguiente código.'
      : 'Toque “Activar cámara” o use el lector USB / ingreso manual.';
    window.scrollTo({ top: 0, behavior: 'smooth' });
    if (camaraActiva && motor !== 'none') iniciarDeteccion();
  });

  btnImprimirEtiqueta.addEventListener('click', () => {
    if (!fichaActual) {
      TI.ui.showAlert(alertBox, 'Escanee un equipo antes de imprimir su etiqueta.', 'warning');
      return;
    }
    try {
      TI.labels.print(fichaActual);
    } catch (err) {
      TI.ui.showAlert(alertBox, err.message, 'danger', { timeout: 0 });
    }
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
      prepararLector();
    } catch (err) {
      console.warn(err);
      detenerCamara();
      status.textContent = 'Cámara no disponible en este dispositivo/navegador.';
      TI.ui.showAlert(
        alertBox,
        'No se pudo acceder a la cámara. Use el lector USB o el ingreso manual.',
        'warning'
      );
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
    zxingReader = null;
    zxingCanvas = null;
    motor = 'none';
    viewport.dataset.scanEngine = motor;
    video.srcObject = null;
    video.classList.add('d-none');
    placeholder.classList.remove('d-none');
    btnCamara.innerHTML = '<i class="bi bi-camera-video me-1"></i>Activar cámara';
    status.textContent = 'Toque “Activar cámara” o use el lector USB / ingreso manual.';
  }

  function iniciarDeteccion() {
    detenerDeteccion();
    if (!camaraActiva || motor === 'none') return;
    ultimoCodigo = '';
    viewport.classList.add('scanning');

    if (motor === 'barcode-detector') {
      detectarConBarcodeDetector();
    } else if (motor === 'zxing') {
      detectarConZXing();
    }
  }

  function detectarConBarcodeDetector() {
    if (!detector || !camaraActiva || motor !== 'barcode-detector') return;

    const detectar = async () => {
      if (!detector || !camaraActiva || motor !== 'barcode-detector') return;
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

  function detectarConZXing() {
    if (!soportaZXing || !camaraActiva || motor !== 'zxing') return;

    try {
      const hints = new Map();
      hints.set(window.ZXing.DecodeHintType.POSSIBLE_FORMATS, [
        window.ZXing.BarcodeFormat.CODE_128,
        window.ZXing.BarcodeFormat.CODE_39,
        window.ZXing.BarcodeFormat.EAN_13,
        window.ZXing.BarcodeFormat.QR_CODE,
      ]);
      hints.set(window.ZXing.DecodeHintType.TRY_HARDER, true);

      zxingReader = new window.ZXing.MultiFormatReader();
      zxingReader.setHints(hints);
      zxingCanvas = document.createElement('canvas');
      zxingCanvas.className = 'd-none';
      document.body.appendChild(zxingCanvas);
    } catch (err) {
      console.warn('ZXing no se pudo inicializar:', err);
      motor = 'none';
      viewport.dataset.scanEngine = motor;
      status.textContent =
        'Cámara activa. No se pudo iniciar ZXing; use el lector USB o el ingreso manual.';
      detenerDeteccion();
      return;
    }

    const detectar = () => {
      if (!zxingReader || !camaraActiva || motor !== 'zxing') return;

      try {
        if (video.readyState >= 2 && video.videoWidth && video.videoHeight) {
          const maxWidth = 960;
          const escala = Math.min(1, maxWidth / video.videoWidth);
          zxingCanvas.width = Math.max(1, Math.round(video.videoWidth * escala));
          zxingCanvas.height = Math.max(1, Math.round(video.videoHeight * escala));

          const ctx = zxingCanvas.getContext('2d', { willReadFrequently: true });
          if (!ctx) throw new Error('No se pudo crear el lienzo de decodificación.');
          ctx.drawImage(video, 0, 0, zxingCanvas.width, zxingCanvas.height);

          const luminancia = new window.ZXing.HTMLCanvasElementLuminanceSource(zxingCanvas);
          const bitmap = new window.ZXing.BinaryBitmap(
            new window.ZXing.HybridBinarizer(luminancia)
          );
          const resultado = zxingReader.decodeWithState(bitmap);
          const codigo = TI.utils.normalizeCode(resultado && resultado.getText());
          if (codigo && codigo !== ultimoCodigo) {
            ultimoCodigo = codigo;
            beep();
            vibrar();
            detenerDeteccion();
            buscarEquipo(codigo);
            return;
          }
        }
      } catch (err) {
        // NotFoundException es normal mientras el código no está enfocado.
        const esperadas = [
          window.ZXing.NotFoundException,
          window.ZXing.ChecksumException,
          window.ZXing.FormatException,
        ].filter(Boolean);
        if (!esperadas.some((tipo) => err instanceof tipo)) {
          console.warn('ZXing:', err);
        }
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
    zxingReader = null;
    if (zxingCanvas && zxingCanvas.parentNode) {
      zxingCanvas.parentNode.removeChild(zxingCanvas);
    }
    zxingCanvas = null;
    viewport.classList.remove('scanning');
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
        ? `<dt class="col-5">Responsable</dt><dd class="col-7">${esc(activa.responsableDetalle)}</dd>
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
          <dt class="col-5">Facultad</dt><dd class="col-7">${esc(eq.facultadNombre || 'Sin facultad')}</dd>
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

      const paramsInventario = new URLSearchParams({
        seccion: 'equipos',
        codigo: eq.codigo,
      });
      if (eq.facultadId !== null && eq.facultadId !== undefined && eq.facultadId !== '') {
        paramsInventario.set('facultad', String(eq.facultadId));
      }
      btnVerInventario.href = `panel.html?${paramsInventario.toString()}`;
      const puedeMantener = eq.estado !== 'Dado de baja';
      btnRegistrarMantenimiento.classList.toggle('disabled', !puedeMantener);
      btnRegistrarMantenimiento.setAttribute('aria-disabled', String(!puedeMantener));
      btnRegistrarMantenimiento.href = puedeMantener
        ? `panel.html?seccion=mantenimiento&equipo=${encodeURIComponent(eq.codigo)}`
        : '#';
      const btnReportar = document.getElementById('escBtnReportarFalla');
      if (btnReportar) {
        const puedeReportar = (TI.auth.isSolicitante() || TI.auth.isAdmin()) && puedeMantener;
        btnReportar.classList.toggle('disabled', !puedeReportar);
        btnReportar.href = puedeReportar
          ? `panel.html?seccion=solicitudes&equipo=${encodeURIComponent(eq.codigo)}`
          : '#';
      }

      fichaActual = eq;
      btnImprimirEtiqueta.disabled = false;
      ficha.classList.remove('d-none');
      ficha.scrollIntoView({ behavior: 'smooth', block: 'start' });
      status.textContent = `Equipo ${eq.codigo} encontrado.`;
    } catch (err) {
      ficha.classList.add('d-none');
      fichaActual = null;
      btnImprimirEtiqueta.disabled = true;
      const opciones = err.status === 404 ? { timeout: 0 } : undefined;
      TI.ui.showAlert(alertBox, err.message, 'danger', opciones);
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

  // El panel llama a detener() al salir de la sección para apagar la cámara.
  TI.escaner = { detener: detenerCamara };
})(window);
