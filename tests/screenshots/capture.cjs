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

async function irSeccion(page, seccion) {
  await page.click(`aside.app-sidebar a[data-nav-seccion="${seccion}"]`);
  await page.waitForURL(`**/panel.html?seccion=${seccion}`);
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
  // Espera la animación de entrada de la vista antes de capturar.
  await page.waitForTimeout(400);
  await screenshot(page, '01-login.png', { fullPage: true });

  // ----- Sesión del administrador -----
  await page.fill('#username', 'admin@ticontrol.local');
  await page.fill('#password', 'admin123');
  await page.click('#loginBtn');
  await page.waitForURL('**/panel.html');
  await irSeccion(page, 'equipos');
  await waitForTable(page, '#eqTabla');
  await screenshot(page, '02-equipos.png', { fullPage: true });

  await page.click('#eqBtnNuevo');
  await page.locator('#eqModal').waitFor({ state: 'visible' });
  await page.waitForTimeout(250);
  await screenshot(page, '03-modal-equipo.png');
  await page.click('#eqModal .btn-close');
  await page.locator('#eqModal').waitFor({ state: 'hidden' });

  await irSeccion(page, 'asignaciones');
  await waitForTable(page, '#asgTabla');
  await screenshot(page, '04-asignaciones.png', { fullPage: true });

  await irSeccion(page, 'mantenimiento');
  await waitForTable(page, '#manTabla');
  await screenshot(page, '05-mantenimiento.png', { fullPage: true });

  await irSeccion(page, 'escaner');
  await page.fill('#escCodigoManual', 'TI-LAP-001');
  await page.press('#escCodigoManual', 'Enter');
  await page.locator('#escFichaEquipo').waitFor({ state: 'visible' });
  await page.evaluate(() => document.fonts.ready);
  // Ventana alta para que el sidebar fijo y la ficha completa entren en una
  // sola captura sin el desplazamiento artificial de fullPage.
  await page.setViewportSize({ width: 1440, height: 1500 });
  await page.waitForTimeout(250);
  await screenshot(page, '06-escaner-ficha.png');

  await page.evaluate(() => {
    window.print = () => {};
  });
  await page.click('#escBtnEtiqueta');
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

  await page.setViewportSize({ width: 1440, height: 900 });
  await irSeccion(page, 'usuarios');
  await waitForTable(page, '#usrTabla');
  await screenshot(page, '08-usuarios.png', { fullPage: true });

  await context.close();

  // ----- Sesión del técnico: menú reducido y "Mis mantenimientos" -----
  const contextTecnico = await browser.newContext({
    baseURL,
    viewport: { width: 1440, height: 900 },
    locale: 'es-CO',
    timezoneId: 'America/Bogota',
  });
  const pageTecnico = await contextTecnico.newPage();
  pageTecnico.on('pageerror', (error) => errors.push(`pageerror(tecnico): ${error.message}`));
  pageTecnico.on('console', (message) => {
    if (message.type() === 'error') errors.push(`console(tecnico): ${message.text()}`);
  });

  await pageTecnico.goto('/panel.html?seccion=equipos');
  await pageTecnico.locator('#loginBtn').waitFor({ state: 'visible' });
  await pageTecnico.fill('#username', 'luis.garcia@ticontrol.local');
  await pageTecnico.fill('#password', 'tec123');
  await pageTecnico.click('#loginBtn');
  await pageTecnico.waitForURL('**/panel.html?seccion=equipos');
  await waitForTable(pageTecnico, '#eqTabla');
  await screenshot(pageTecnico, '09-panel-tecnico.png', { fullPage: true });

  await irSeccion(pageTecnico, 'mantenimiento');
  await waitForTable(pageTecnico, '#manTabla');
  await screenshot(pageTecnico, '10-mis-mantenimientos.png', { fullPage: true });

  await contextTecnico.close();
  await browser.close();

  if (errors.length) {
    throw new Error(`Errores en el navegador:\n${errors.join('\n')}`);
  }

  console.log(`Capturas actualizadas en ${path.relative(process.cwd(), outputDir)}`);
}

main().catch((error) => {
  console.error(error);
  process.exit(1);
});
