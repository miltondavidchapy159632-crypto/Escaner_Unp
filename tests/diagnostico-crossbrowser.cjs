// Diagnóstico cross-browser: mide desbordes horizontales y estilos clave
// en Chromium, Firefox y WebKit sobre el login y el panel.
const { chromium, firefox, webkit } = require('@playwright/test');

const BASE = 'http://127.0.0.1:8000';

async function medir(nombre, browserType) {
  const browser = await browserType.launch({ headless: true });
  const context = await browser.newContext({ viewport: { width: 1366, height: 768 } });
  const page = await context.newPage();
  const errores = [];
  page.on('console', (m) => {
    if (m.type() === 'error') errores.push(`console: ${m.text()}`);
  });
  page.on('pageerror', (e) => errores.push(`pageerror: ${e.message}`));

  // Login
  await page.goto(`${BASE}/`);
  await page.waitForSelector('#loginBtn');
  const login = await page.evaluate(() => {
    const doc = document.documentElement;
    const fuera = [];
    document.querySelectorAll('body *').forEach((el) => {
      const r = el.getBoundingClientRect();
      if (r.width > 0 && (r.right > window.innerWidth + 2 || r.left < -2)) {
        if (fuera.length < 10) {
          fuera.push(`${el.tagName}.${String(el.className).slice(0, 44)} right=${Math.round(r.right)}`);
        }
      }
    });
    return {
      overflowX: doc.scrollWidth - doc.clientWidth,
      fuera,
      altoPagina: doc.scrollHeight,
      altoVentana: window.innerHeight,
    };
  });

  // Login → panel
  await page.fill('#username', 'admin@ticontrol.local');
  await page.fill('#password', 'admin123');
  await page.click('#loginBtn');
  await page.waitForURL('**/panel.html');
  await page.waitForSelector('[data-seccion="dashboard"]');

  const panel = await page.evaluate(() => {
    const doc = document.documentElement;
    const fuera = [];
    document.querySelectorAll('body *').forEach((el) => {
      const r = el.getBoundingClientRect();
      if (r.width > 0 && (r.right > window.innerWidth + 2 || r.left < -2)) {
        if (fuera.length < 14) {
          fuera.push(`${el.tagName}.${String(el.className).slice(0, 48)} right=${Math.round(r.right)}`);
        }
      }
    });
    const sidebar = document.querySelector('.app-sidebar');
    const topbar = document.querySelector('.app-topbar');
    const tarjeta = document.querySelector('.kpi-card, .content-card');
    return {
      overflowX: doc.scrollWidth - doc.clientWidth,
      fuera,
      sidebar: sidebar
        ? {
            width: Math.round(sidebar.getBoundingClientRect().width),
            visible: getComputedStyle(sidebar).display !== 'none',
          }
        : null,
      topbar: topbar ? Math.round(topbar.getBoundingClientRect().height) : null,
      tarjeta: tarjeta ? getComputedStyle(tarjeta).borderRadius : null,
      fuente: getComputedStyle(document.body).fontFamily.slice(0, 60),
      backdropSoportado: CSS.supports('backdrop-filter', 'blur(10px)'),
    };
  });

  console.log(`\n===== ${nombre} =====`);
  console.log('LOGIN:', JSON.stringify(login));
  console.log('PANEL:', JSON.stringify(panel));
  console.log('ERRORES:', errores.length ? errores : 'ninguno');
  await browser.close();
}

(async () => {
  await medir('Chromium', chromium);
  await medir('Firefox', firefox);
  await medir('WebKit', webkit);
})();
