const { test, expect } = require('@playwright/test');

const UNKNOWN = 'NO-EXISTE-E2E';
const TODAY = localDate();
const NEXT_MONTH = addDays(TODAY, 30);

function localDate() {
  const d = new Date();
  const pad = (n) => String(n).padStart(2, '0');
  return `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}`;
}

function addDays(value, days) {
  const d = new Date(`${value}T00:00:00`);
  d.setDate(d.getDate() + days);
  const pad = (n) => String(n).padStart(2, '0');
  return `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}`;
}

function watch(page, label) {
  const pageErrors = [];
  const consoleErrors = [];
  const failedRequests = [];
  const httpErrors = [];

  page.on('pageerror', (err) => pageErrors.push(`${label}: ${err.message}`));
  page.on('console', (msg) => {
    if (msg.type() !== 'error') return;
    const text = msg.text();
    // 400, 403 y 404 son deliberados en este flujo de aceptación.
    if (/status of (400|403|404)/i.test(text)) return;
    consoleErrors.push(`${label}: ${text}`);
  });
  page.on('response', (res) => {
    if (res.status() >= 400) {
      httpErrors.push(
        `${label}: ${res.request().method()} ${new URL(res.url()).pathname} ${res.status()}`
      );
    }
  });
  page.on('requestfailed', (req) => {
    if (!req.url().includes('favicon')) {
      failedRequests.push(
        `${label}: ${req.method()} ${req.url()} (${req.failure()?.errorText || 'sin detalle'})`
      );
    }
  });

  return { pageErrors, consoleErrors, failedRequests, httpErrors };
}

async function login(page, nextPath, username, password) {
  await page.goto(nextPath);
  await expect(page).toHaveURL(/\/\?next=/);
  await page.fill('#username', username);
  await page.fill('#password', password);
  await page.click('#loginBtn');
  await page.waitForURL((url) => url.pathname === nextPath);
}

async function filterTable(page, value) {
  const search = page.locator('input[type="search"]').first();
  await search.fill(value);
}

async function rowByText(page, table, text) {
  const row = page.locator(`${table} tbody tr`, { hasText: text }).first();
  await row.waitFor({ state: 'visible' });
  return row;
}

test('administrador y técnico comparten datos, permisos y flujo operativo', async ({ browser }) => {
  // Código único por intento: un reintento no choca con el equipo ya creado.
  const CODE = `TI-E2E-${Date.now().toString(36).toUpperCase()}-${Math.random()
    .toString(36)
    .slice(2, 5)
    .toUpperCase()}`;
  const SERIAL = `SN-${CODE}`;
  const contextA = await browser.newContext({ viewport: { width: 1366, height: 900 } });
  const pageA = await contextA.newPage();
  const errorsA = watch(pageA, 'admin');

  await login(pageA, '/equipos.html', 'admin', 'admin123');
  await pageA.locator('#tablaEquipos tbody tr').first().waitFor();
  await expect(pageA.locator('#btnNuevo')).toBeEnabled();

  const initialTotal = Number((await pageA.textContent('#statTotal')).trim());
  expect(initialTotal).toBeGreaterThan(0);
  await expect(pageA.locator('#userName')).toHaveText('Administrador TI');
  await expect(pageA.locator('#userRol')).toHaveText('Administrador');

  const storage = await pageA.evaluate(() => ({
    local: { ...localStorage },
    session: { ...sessionStorage },
  }));
  expect(storage.local.ti_user).toBeUndefined();
  expect(storage.local.ticontrol_demo_v1).toBeUndefined();
  expect(storage.session.ti_user).toBeUndefined();

  const contextB = await browser.newContext({ viewport: { width: 1366, height: 900 } });
  const pageB = await contextB.newPage();
  const errorsB = watch(pageB, 'tecnico');

  await login(pageB, '/equipos.html', 'tecnico', 'tec123');
  await expect(pageB.locator('#userRol')).toHaveText('Técnico');
  await expect(pageB.locator('#btnNuevo')).toBeHidden();
  await expect(pageB.locator('#tablaEquipos .btn-editar')).toHaveCount(0);
  await expect(pageB.locator('#statTotal')).toHaveText(String(initialTotal));

  // Alta de equipo y rechazo de código duplicado desde el navegador admin.
  await pageA.click('#btnNuevo');
  await expect(pageA.locator('#modalEquipo')).toBeVisible();
  await pageA.fill('#codigo', CODE.toLowerCase());
  await pageA.selectOption('#tipo', 'Laptop');
  await pageA.fill('#marca', 'Marca E2E');
  await pageA.fill('#modelo', 'Modelo E2E');
  await pageA.fill('#serie', SERIAL);
  await pageA.fill('#fecha', TODAY);
  await pageA.selectOption('#estado', 'Operativo');
  await pageA.fill('#ubicacion', 'Laboratorio E2E');
  await pageA.fill('#observaciones', '<b>XSS</b>');
  await pageA.click('#formEquipo button[type="submit"]');
  await expect(pageA.locator('#modalEquipo')).toBeHidden();
  await expect(pageA.locator('#statTotal')).toHaveText(String(initialTotal + 1));

  await filterTable(pageA, CODE);
  let createdRow = await rowByText(pageA, '#tablaEquipos', CODE);
  await expect(createdRow).toContainText(CODE);
  await expect(createdRow.locator('.btn-etiqueta')).toHaveCount(1);

  await pageA.click('#btnNuevo');
  await expect(pageA.locator('#modalEquipo')).toBeVisible();
  await pageA.fill('#codigo', CODE);
  await pageA.selectOption('#tipo', 'Laptop');
  await pageA.fill('#marca', 'Duplicada');
  await pageA.fill('#modelo', 'Duplicada');
  await pageA.fill('#serie', `${SERIAL}-DUP`);
  await pageA.fill('#fecha', TODAY);
  await pageA.click('#formEquipo button[type="submit"]');
  await expect(pageA.locator('#modalEquipoAlert')).toContainText(/existe/i);
  await expect(pageA.locator('#modalEquipo')).toBeVisible();
  await pageA.click('#modalEquipo .btn-close');
  await expect(pageA.locator('#modalEquipo')).toBeHidden();

  // El segundo navegador ve el equipo creado en PostgreSQL.
  await pageB.reload();
  await pageB.locator('#tablaEquipos tbody tr').first().waitFor();
  await filterTable(pageB, CODE);
  await rowByText(pageB, '#tablaEquipos', CODE);

  // La autorización real se aplica en Django aunque se llame la API directo.
  const deniedStatus = await pageB.evaluate(
    async ({ codigo, fecha }) => {
      try {
        await TI.api.post('/equipos/', {
          codigo,
          tipo: 'Laptop',
          marca: 'Denegada',
          modelo: 'Denegada',
          serie: `${codigo}-SN`,
          fechaAdquisicion: fecha,
          estado: 'Operativo',
        });
        return 200;
      } catch (err) {
        return err.status;
      }
    },
    { codigo: `${CODE}-DENEGADO`, fecha: TODAY }
  );
  expect(deniedStatus).toBe(403);

  // Asignación y devolución.
  await pageA.click('aside.app-sidebar a[href="asignaciones.html"]');
  await pageA.waitForURL('**/asignaciones.html');
  await pageA.locator('#tablaAsignaciones tbody tr').first().waitFor();

  await pageA.click('#btnNueva');
  await expect(pageA.locator('#modalAsignacion')).toBeVisible();
  const activeBefore = Number((await pageA.textContent('#statActivas')).trim());
  await pageA.selectOption('#equipo', CODE);
  await pageA.selectOption('#empleado', { index: 1 });
  await pageA.fill('#fechaEntrega', TODAY);
  await pageA.fill('#fechaPrevista', NEXT_MONTH);
  await pageA.fill('#obsEntrega', 'Prueba E2E');
  await pageA.click('#formAsignacion button[type="submit"]');
  await expect(pageA.locator('#modalAsignacion')).toBeHidden();
  await expect(pageA.locator('#statActivas')).toHaveText(String(activeBefore + 1));

  await filterTable(pageA, CODE);
  const assignedRow = await rowByText(pageA, '#tablaAsignaciones', CODE);
  await expect(assignedRow).toContainText('Activa');
  await assignedRow.locator('.btn-devolver').click();
  await expect(pageA.locator('#modalDevolucion')).toBeVisible();
  await pageA.fill('#fechaDevolucion', TODAY);
  await pageA.fill('#obsDevolucion', 'Devuelto E2E');
  await pageA.click('#formDevolucion button[type="submit"]');
  await expect(pageA.locator('#modalDevolucion')).toBeHidden();
  await expect(pageA.locator('#statActivas')).toHaveText(String(activeBefore));
  const returnedRow = await rowByText(pageA, '#tablaAsignaciones', CODE);
  await expect(returnedRow).toContainText('Devuelta');

  // Mantenimiento y actualización atómica del estado del equipo.
  await pageA.click('aside.app-sidebar a[href="mantenimiento.html"]');
  await pageA.waitForURL('**/mantenimiento.html');
  await pageA.locator('#tablaMantenimientos tbody tr').first().waitFor();

  await pageA.click('#btnNuevo');
  await expect(pageA.locator('#modalMantenimiento')).toBeVisible();
  const maintenanceBefore = Number((await pageA.textContent('#statTotal')).trim());
  await pageA.selectOption('#equipo', CODE);
  await pageA.fill('#fecha', TODAY);
  await pageA.selectOption('#tipo', 'Reparación');
  await pageA.selectOption('#tecnico', 'tecnico');
  await pageA.selectOption('#resultado', 'En reparación');
  await pageA.fill('#descripcion', 'Intervención E2E');
  await pageA.click('#formMantenimiento button[type="submit"]');
  await expect(pageA.locator('#modalMantenimiento')).toBeHidden();
  await expect(pageA.locator('#statTotal')).toHaveText(String(maintenanceBefore + 1));

  await pageA.click('aside.app-sidebar a[href="equipos.html"]');
  await pageA.waitForURL('**/equipos.html');
  await pageA.locator('#tablaEquipos tbody tr').first().waitFor();
  await filterTable(pageA, CODE);
  createdRow = await rowByText(pageA, '#tablaEquipos', CODE);
  await expect(createdRow).toContainText('En reparación');

  // Escáner: ficha existente y 404 controlado.
  await pageA.click('aside.app-sidebar a[href="escaner.html"]');
  await pageA.waitForURL('**/escaner.html');
  await pageA.fill('#codigoManual', 'TI-LAP-001');
  await pageA.press('#codigoManual', 'Enter');
  await expect(pageA.locator('#fichaEquipo')).toBeVisible();
  await expect(pageA.locator('#fichaCodigo')).toHaveText('TI-LAP-001');
  await expect(pageA.locator('#fichaBody')).toContainText('Juan Pérez');

  await pageA.fill('#codigoManual', UNKNOWN);
  await pageA.press('#codigoManual', 'Enter');
  await expect(pageA.locator('#pageAlert')).toContainText(/no existe/i);
  await expect(pageA.locator('#fichaEquipo')).toBeHidden();

  // El técnico puede registrar mantenimiento; el selector se fija a sí mismo.
  await pageB.click('aside.app-sidebar a[href="mantenimiento.html"]');
  await pageB.waitForURL('**/mantenimiento.html');
  await pageB.locator('#tablaMantenimientos tbody tr').first().waitFor();
  await pageB.click('#btnNuevo');
  await expect(pageB.locator('#modalMantenimiento')).toBeVisible();
  await expect(pageB.locator('#tecnico')).toBeDisabled();
  await expect(pageB.locator('#tecnico')).toHaveValue('tecnico');
  await pageB.click('#modalMantenimiento .btn-close');
  await expect(pageB.locator('#modalMantenimiento')).toBeHidden();

  // Logout real y guardia del servidor.
  await pageA.click('aside.app-sidebar a[data-logout]');
  await pageA.waitForURL((url) => url.pathname === '/');
  await pageA.goto('/equipos.html');
  await pageA.waitForURL(/\/\?next=\/equipos\.html$/);

  await pageB.click('aside.app-sidebar a[data-logout]');
  await pageB.waitForURL((url) => url.pathname === '/');

  const all = [errorsA, errorsB];
  expect(all.flatMap((e) => e.pageErrors)).toEqual([]);
  expect(all.flatMap((e) => e.consoleErrors)).toEqual([]);
  expect(all.flatMap((e) => e.failedRequests)).toEqual([]);
  expect(all.flatMap((e) => e.httpErrors).sort()).toEqual(
    [
      'admin: POST /api/equipos/ 400',
      'admin: GET /api/escaner/NO-EXISTE-E2E/ 404',
      'tecnico: POST /api/equipos/ 403',
    ].sort()
  );

  await contextA.close();
  await contextB.close();
});

test('la etiqueta Code128 generada se imprime y se puede decodificar', async ({ browser }) => {
  const context = await browser.newContext({ viewport: { width: 1366, height: 900 } });
  const page = await context.newPage();
  const errors = watch(page, 'etiqueta');

  await login(page, '/escaner.html', 'admin', 'admin123');
  await page.fill('#codigoManual', 'TI-LAP-001');
  await page.press('#codigoManual', 'Enter');
  await expect(page.locator('#fichaEquipo')).toBeVisible();
  await expect(page.locator('#btnImprimirEtiqueta')).toBeEnabled();

  await page.evaluate(() => {
    window.__printCalled = false;
    window.print = () => {
      window.__printCalled = true;
    };
  });
  await page.click('#btnImprimirEtiqueta');

  expect(await page.evaluate(() => window.__printCalled)).toBe(true);
  await expect(page.locator('#etiquetaImpresion .asset-label')).toHaveAttribute(
    'data-codigo',
    'TI-LAP-001'
  );
  await expect(page.locator('#etiquetaImpresion .asset-label-code')).toHaveText('TI-LAP-001');
  expect(await page.locator('#etiquetaImpresion .asset-label-barcode rect').count()).toBeGreaterThan(
    10
  );

  const decoded = await page.evaluate(async () => {
    const svg = document.querySelector('#etiquetaImpresion .asset-label-barcode');
    const clone = svg.cloneNode(true);
    clone.setAttribute('xmlns', 'http://www.w3.org/2000/svg');
    const xml = new XMLSerializer().serializeToString(clone);
    const blob = new Blob([xml], { type: 'image/svg+xml' });
    const url = URL.createObjectURL(blob);
    const image = new Image();
    image.src = url;
    await image.decode();
    try {
      const reader = new ZXing.BrowserMultiFormatReader();
      const result = await reader.decodeFromImageElement(image);
      return result.getText();
    } finally {
      URL.revokeObjectURL(url);
    }
  });

  expect(decoded).toBe('TI-LAP-001');

  await page.emulateMedia({ media: 'print' });
  await expect(page.locator('.app-shell')).toBeHidden();
  await expect(page.locator('#etiquetaImpresion .asset-label')).toBeVisible();
  await page.emulateMedia({ media: 'screen' });

  expect(errors.pageErrors).toEqual([]);
  expect(errors.consoleErrors).toEqual([]);
  expect(errors.failedRequests).toEqual([]);
  expect(errors.httpErrors).toEqual([]);

  await context.close();
});

test('el escáner usa ZXing cuando BarcodeDetector no existe', async ({ browser }) => {
  const context = await browser.newContext({ viewport: { width: 1366, height: 900 } });
  await context.addInitScript(() => {
    Object.defineProperty(window, 'BarcodeDetector', {
      configurable: true,
      value: undefined,
    });
  });
  const page = await context.newPage();
  const errors = watch(page, 'zxing');

  await login(page, '/escaner.html', 'admin', 'admin123');
  expect(await page.locator('#viewport').getAttribute('data-scan-engine')).toBeNull();

  const setup = await page.evaluate(() => {
    const canvas = document.createElement('canvas');
    window.JsBarcode(canvas, 'TI-LAP-001', {
      format: 'CODE128',
      width: 3,
      height: 100,
      margin: 20,
      displayValue: false,
    });
    const stream = canvas.captureStream(10);
    Object.defineProperty(navigator.mediaDevices, 'getUserMedia', {
      configurable: true,
      value: async () => stream,
    });
    return { width: canvas.width, height: canvas.height, hasStream: Boolean(stream) };
  });
  expect(setup.hasStream).toBe(true);
  expect(setup.width).toBeGreaterThan(100);

  await page.click('#btnCamara');
  await expect(page.locator('#viewport')).toHaveAttribute('data-scan-engine', 'zxing');
  await expect(page.locator('#fichaEquipo')).toBeVisible({ timeout: 20000 });
  await expect(page.locator('#fichaCodigo')).toHaveText('TI-LAP-001');

  expect(errors.pageErrors).toEqual([]);
  expect(errors.consoleErrors).toEqual([]);
  expect(errors.failedRequests).toEqual([]);
  expect(errors.httpErrors).toEqual([]);

  await context.close();
});
