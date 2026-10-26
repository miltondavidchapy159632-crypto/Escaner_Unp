const fs = require('fs');
const path = require('path');
const { chromium } = require('@playwright/test');

const baseURL = (process.env.E2E_BASE_URL || 'http://127.0.0.1:8000').replace(/\/$/, '');
const configuredChannel = process.env.E2E_CHANNEL;
const defaultChannel = process.platform === 'win32' ? 'msedge' : '';
const channel = configuredChannel === 'bundled' ? '' : configuredChannel || defaultChannel;
const outputDir = path.resolve(__dirname, '../../DOCUMENTOS/capturas');

async function waitForTable(page, selector) {
  await page.locator(`${selector} tbody tr`).first().waitFor({ state: 'visible' });
  await page.evaluate(() => document.fonts.ready);
  await page.waitForTimeout(250);
}

async function screenshot(page, filename, options = {}) {
  const target = path.join(outputDir, filename);
  await page.screenshot({ path: target, ...options });
  console.log(`Captura: ${path.relative(process.cwd(), target)}`);
}

async function main() {
  fs.mkdirSync(outputDir, { recursive: true });

  const health = await fetch(`${baseURL}/health/`);
  if (!health.ok) {
    throw new Error(`El servidor no responde en ${baseURL}/health/: HTTP ${health.status}`);
  }

  const browser = await chromium.launch({ channel: channel || undefined, headless: true });
  const context = await browser.newContext({
    baseURL,
    viewport: { width: 1440, height: 900 },
    locale: 'es-CO',
    timezoneId: 'America/Bogota',
  });
  const page = await context.newPage();
  const errors = [];
  page.on('pageerror', (error) => errors.push(`pageerror: ${error.message}`));
  page.on('console', (message) => {
    if (message.type() === 'error') errors.push(`console: ${message.text()}`);
  });

  await page.goto('/');
  await page.locator('#loginBtn').waitFor({ state: 'visible' });
  await page.evaluate(() => document.fonts.ready);
  await screenshot(page, '01-login.png', { fullPage: true });

  await page.fill('#username', 'admin');
  await page.fill('#password', 'admin123');
  await page.click('#loginBtn');
  await page.waitForURL('**/equipos.html');
  await waitForTable(page, '#tablaEquipos');
  await screenshot(page, '02-equipos.png', { fullPage: true });

  await page.click('#btnNuevo');
  await page.locator('#modalEquipo').waitFor({ state: 'visible' });
  await page.waitForTimeout(250);
  await screenshot(page, '03-modal-equipo.png');
  await page.click('#modalEquipo .btn-close');
  await page.locator('#modalEquipo').waitFor({ state: 'hidden' });

  await page.click('aside.app-sidebar a[href="asignaciones.html"]');
  await page.waitForURL('**/asignaciones.html');
  await waitForTable(page, '#tablaAsignaciones');
  await screenshot(page, '04-asignaciones.png', { fullPage: true });

  await page.click('aside.app-sidebar a[href="mantenimiento.html"]');
  await page.waitForURL('**/mantenimiento.html');
  await waitForTable(page, '#tablaMantenimientos');
  await screenshot(page, '05-mantenimiento.png', { fullPage: true });

  await page.click('aside.app-sidebar a[href="escaner.html"]');
  await page.waitForURL('**/escaner.html');
  await page.fill('#codigoManual', 'TI-LAP-001');
  await page.press('#codigoManual', 'Enter');
  await page.locator('#fichaEquipo').waitFor({ state: 'visible' });
  await page.evaluate(() => document.fonts.ready);
  // Ventana alta para que el sidebar fijo y la ficha completa entren en una
  // sola captura sin el desplazamiento artificial de fullPage.
  await page.setViewportSize({ width: 1440, height: 1500 });
  await page.waitForTimeout(250);
  await screenshot(page, '06-escaner-ficha.png');

  await page.evaluate(() => {
    window.print = () => {};
  });
  await page.click('#btnImprimirEtiqueta');
  await page.locator('#etiquetaImpresion .asset-label').waitFor({ state: 'attached' });
  await page.emulateMedia({ media: 'print' });
  await page.evaluate(() => {
    const label = document.querySelector('#etiquetaImpresion .asset-label');
    label.style.transform = 'scale(2)';
    label.style.transformOrigin = 'top left';
    label.style.margin = '4mm';
  });
  await page.locator('#etiquetaImpresion .asset-label').screenshot({
    path: path.join(outputDir, '07-etiqueta-code128.png'),
  });
  await page.emulateMedia({ media: 'screen' });
  console.log(`Captura: ${path.relative(process.cwd(), path.join(outputDir, '07-etiqueta-code128.png'))}`);

  if (errors.length) {
    throw new Error(`Errores en el navegador:\n${errors.join('\n')}`);
  }

  await context.close();
  await browser.close();
  console.log(`Capturas actualizadas en ${path.relative(process.cwd(), outputDir)}`);
}

main().catch((error) => {
  console.error(error);
  process.exit(1);
});
