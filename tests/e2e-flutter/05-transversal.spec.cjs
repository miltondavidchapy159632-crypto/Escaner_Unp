const { test, expect } = require('@playwright/test');
const {
  CREDENCIALES,
  abrirEquipoPorCodigo,
  apiFetch,
  captura,
  crearEquipoApi,
  facultadesApi,
  iniciarSesion,
  irA,
  loginWeb,
  marcaUnica,
  tokenApi,
} = require('./helpers.cjs');

async function sinDesbordamientoHorizontal(page) {
  const medidas = await page.evaluate(() => ({
    viewport: window.innerWidth,
    pagina: document.documentElement.scrollWidth,
  }));
  expect(medidas.pagina, `Desbordamiento: ${JSON.stringify(medidas)}`).toBeLessThanOrEqual(
    medidas.viewport,
  );
}

test('un cambio hecho en el cliente web se refleja en Flutter sin recargar', async ({
  browser,
  request,
}) => {
  const token = await tokenApi(request, 'admin', 'admin123');
  const perfilAdmin = await apiFetch(request, 'GET', '/api/auth/me/', token);
  const facultades = await facultadesApi(request, token);
  const ciencias = facultades.find((facultad) => facultad.nombre === 'Ciencias');
  expect(ciencias, 'Debe existir la facultad Ciencias').toBeTruthy();
  const codigo = marcaUnica('TI-SYNC');
  const modeloInicial = 'Modelo inicial sincronización';
  await crearEquipoApi(request, token, {
    codigo,
    facultadId: ciencias.id,
    modelo: modeloInicial,
  });

  const flutterContext = await browser.newContext({ viewport: { width: 1366, height: 900 } });
  const flutter = await flutterContext.newPage();
  await iniciarSesion(flutter, CREDENCIALES.admin);
  await irA(flutter, 'Equipos');
  await abrirEquipoPorCodigo(flutter, codigo);
  await expect(flutter.getByText(modeloInicial, { exact: false }).first()).toBeVisible({
    timeout: 15000,
  });

  const webContext = await browser.newContext({ viewport: { width: 1366, height: 900 } });
  const web = await webContext.newPage();
  await loginWeb(
    web,
    perfilAdmin.user?.email || 'admin@ticontrol.local',
    'admin123',
    'equipos',
  );
  await web.fill('#eqBuscar', codigo);
  const fila = web.locator('#eqTabla tbody tr', { hasText: codigo }).first();
  await expect(fila).toBeVisible({ timeout: 15000 });
  await fila.locator('.btn-editar').click();
  await expect(web.locator('#eqModal')).toBeVisible();
  const modeloWeb = `Modelo actualizado ${codigo}`;
  await web.fill('#eqModelo', modeloWeb);
  await web.click('#eqForm button[type="submit"]');
  await expect(web.locator('#eqModal')).toBeHidden({ timeout: 20000 });

  await expect(flutter.getByText(modeloWeb, { exact: false }).first()).toBeVisible({
    timeout: 30000,
  });
  await expect(flutter.getByText(/^Actualizado \d{2}:\d{2}$/).first()).toBeVisible({
    timeout: 15000,
  });
  await captura(flutter, '05-sincronizacion-web-flutter');

  await webContext.close();
  await flutterContext.close();
});

test('la interfaz responde en móvil, tableta y escritorio sin desbordarse', async ({
  browser,
}) => {
  const movilContext = await browser.newContext({ viewport: { width: 390, height: 844 } });
  const movil = await movilContext.newPage();
  await iniciarSesion(movil, CREDENCIALES.admin);
  await sinDesbordamientoHorizontal(movil);
  await expect(movil.getByRole('button', { name: 'Abrir menú', exact: true })).toBeVisible();
  await movil.getByRole('button', { name: 'Abrir menú', exact: true }).click();
  await expect(movil.getByRole('button', { name: 'Equipos', exact: true }).first()).toBeVisible();
  await captura(movil, '05-movil-menu');
  await movil.getByRole('button', { name: 'Equipos', exact: true }).first().click();
  await expect(movil.getByText('Inventario de equipos', { exact: true }).first()).toBeVisible();
  await expect(movil.getByText(/TI-DEMO-01-01/).first()).toBeVisible({ timeout: 15000 });
  await sinDesbordamientoHorizontal(movil);
  await captura(movil, '05-movil-equipos');
  await movilContext.close();

  const tabletaContext = await browser.newContext({ viewport: { width: 834, height: 1112 } });
  const tableta = await tabletaContext.newPage();
  await iniciarSesion(tableta, CREDENCIALES.admin);
  await sinDesbordamientoHorizontal(tableta);
  await captura(tableta, '05-tableta-dashboard');
  await tableta.getByRole('button', { name: 'Abrir menú', exact: true }).click();
  await tableta.getByRole('button', { name: 'Equipos', exact: true }).first().click();
  await expect(tableta.getByText('Inventario de equipos', { exact: true }).first()).toBeVisible();
  await sinDesbordamientoHorizontal(tableta);
  await captura(tableta, '05-tableta-equipos');
  await tabletaContext.close();

  const escritorioContext = await browser.newContext({ viewport: { width: 1366, height: 900 } });
  const escritorio = await escritorioContext.newPage();
  await iniciarSesion(escritorio, CREDENCIALES.admin);
  await irA(escritorio, 'Equipos');
  await sinDesbordamientoHorizontal(escritorio);
  await captura(escritorio, '05-escritorio-equipos');
  await escritorioContext.close();
});

test('la vista conserva los datos ante fallos de red y se recupera', async ({ page }) => {
  await iniciarSesion(page, CREDENCIALES.admin);
  await irA(page, 'Equipos');
  await abrirEquipoPorCodigo(page, 'TI-LAP-001');
  const ficha = () => page.getByRole('button', { name: /TI-LAP-001/ }).first();
  await expect(ficha()).toBeVisible();

  await page.route('**/api/equipos/**', (route) => route.abort());
  await expect(page.getByText('Error al actualizar', { exact: true }).first()).toBeVisible({
    timeout: 20000,
  });
  await expect(ficha()).toBeVisible();
  await captura(page, '05-error-red-con-datos');

  await page.unroute('**/api/equipos/**');
  await expect(page.getByText(/^Actualizado \d{2}:\d{2}$/).first()).toBeVisible({
    timeout: 25000,
  });
  await expect(ficha()).toBeVisible();

  // Conexión lenta: la pantalla debe seguir siendo usable y terminar cargando.
  await page.route('**/api/equipos/**', async (route) => {
    await new Promise((resolve) => setTimeout(resolve, 1800));
    await route.continue();
  });
  await irA(page, 'Panel');
  await irA(page, 'Equipos');
  await expect(page.getByText('Inventario de equipos', { exact: true }).first()).toBeVisible();
  await expect(page.getByText(/TI-DEMO-01-01/).first()).toBeVisible({ timeout: 20000 });
  await page.unroute('**/api/equipos/**');
  await captura(page, '05-conexion-lenta');
});
