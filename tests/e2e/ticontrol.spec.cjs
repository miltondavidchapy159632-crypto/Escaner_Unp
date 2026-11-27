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

const CORREOS_DEMO = {
  admin: 'admin@ticontrol.local',
  tecnico: 'luis.garcia@ticontrol.local',
  psanchez: 'pedro.sanchez@ticontrol.local',
  rdiaz: 'rosa.diaz@ticontrol.local',
  jperez: 'juan.perez@ticontrol.local',
};

async function login(page, seccion, username, password) {
  const nextPath = `/panel.html?seccion=${seccion}`;
  await page.goto(nextPath);
  await expect(page).toHaveURL(/\/\?next=/);
  await page.fill('#username', CORREOS_DEMO[username] || username);
  await page.fill('#password', password);
  await page.click('#loginBtn');
  await page.waitForURL(`**/panel.html?seccion=${seccion}`);
}

async function irSeccion(page, seccion) {
  await page.click(`aside.app-sidebar a[data-nav-seccion="${seccion}"]`);
  await page.waitForURL(`**/panel.html?seccion=${seccion}`);
}

async function filterTable(page, table, value) {
  // El inventario usa su propio campo de búsqueda (#eqBuscar). El resto de
  // tablas emplean el buscador de DataTables, identificado por aria-controls.
  if (table === '#eqTabla') {
    await page.locator('#eqBuscar').fill(value);
    return;
  }
  const id = String(table).replace('#', '');
  const search = page.locator(`input[type="search"][aria-controls="${id}"]`).first();
  await search.fill(value);
}

async function rowByText(page, table, text) {
  const row = page.locator(`${table} tbody tr`, { hasText: text }).first();
  await row.waitFor({ state: 'visible' });
  return row;
}

test('dashboard e inventario mantienen jerarquía, filtros y lectura móvil', async ({ browser }) => {
  const context = await browser.newContext({ viewport: { width: 1366, height: 900 } });
  const page = await context.newPage();
  const errors = watch(page, 'rediseño');

  await login(page, 'dashboard', 'admin', 'admin123');
  await expect(page.locator('#dashboardCards .dash-focus')).toBeVisible();
  await expect(page.locator('#dashboardCards .kpi-card')).toHaveCount(4);
  await expect(page.locator('#dashboardCards .summary-hero')).toHaveCount(0);
  await page.click('#dashboardCards [data-ir-seccion]');
  await page.waitForURL('**/panel.html?seccion=asignaciones');

  await irSeccion(page, 'equipos');
  await page.locator('#eqTabla tbody tr').first().waitFor();
  await page.selectOption('#eqFiltroEstado', 'En reparación');
  await expect(page.locator('#eqTabla tbody tr').first()).toContainText('En reparación');
  await page.fill('#eqBuscar', 'NO-EXISTE-REDESIGN');
  await expect(page.locator('#eqEmptyState')).toBeVisible();
  await expect(page.locator('#eqEmptyTitulo')).toHaveText('Ningún equipo coincide con los filtros');
  await page.click('#eqEmptyLimpiar');
  await expect(page.locator('#eqBuscar')).toHaveValue('');
  await expect(page.locator('#eqFiltroEstado')).toHaveValue('');
  await expect(page.locator('#eqTabla tbody tr').first()).toBeVisible();

  const mobileContext = await browser.newContext({ viewport: { width: 390, height: 844 } });
  const mobile = await mobileContext.newPage();
  const mobileErrors = watch(mobile, 'rediseño móvil');
  await login(mobile, 'equipos', 'admin', 'admin123');
  await mobile.locator('#eqTabla tbody tr').first().waitFor();
  await expect(mobile.locator('#eqTabla thead th:visible')).toHaveCount(3);
  await expect(mobile.locator('#eqTabla tbody tr').first().locator('.table-actions .btn')).toHaveCount(3);
  const widths = await mobile.evaluate(() => ({
    viewport: window.innerWidth,
    page: document.documentElement.scrollWidth,
  }));
  expect(widths.page).toBeLessThanOrEqual(widths.viewport);

  expect(errors.pageErrors).toEqual([]);
  expect(errors.consoleErrors).toEqual([]);
  expect(mobileErrors.pageErrors).toEqual([]);
  expect(mobileErrors.consoleErrors).toEqual([]);
  await mobileContext.close();
  await context.close();
});

test('una pantalla única con accesos según el rol: administrador y técnico', async ({ browser }) => {
  // Código único por intento: un reintento no choca con el equipo ya creado.
  const CODE = `TI-E2E-${Date.now().toString(36).toUpperCase()}-${Math.random()
    .toString(36)
    .slice(2, 5)
    .toUpperCase()}`;
  const SERIAL = `SN-${CODE}`;
  const contextA = await browser.newContext({ viewport: { width: 1366, height: 900 } });
  const pageA = await contextA.newPage();
  const errorsA = watch(pageA, 'admin');

  await login(pageA, 'equipos', 'admin', 'admin123');
  await pageA.locator('#eqTabla tbody tr').first().waitFor();
  await expect(pageA.locator('#eqBtnNuevo')).toBeEnabled();
  await expect(pageA.locator('#eqBtnNuevo')).toBeVisible();

  const initialTotal = Number((await pageA.textContent('#eqStatsTotal')).trim());
  expect(initialTotal).toBeGreaterThan(0);
  const nombreAdmin = (await pageA.locator('#userName').textContent()).trim();
  expect(nombreAdmin).not.toBe('');
  await expect(pageA.locator('#userRol')).toHaveText('Administrador');

  // Menú de usuario: datos completos, Mi perfil, cierre con Escape/clic fuera
  // y salida desde el propio menú (el sidebar ya no duplica el logout).
  const userMenu = pageA.locator('#userMenuPanel');
  await expect(userMenu).toBeHidden();
  await expect(pageA.locator('aside.app-sidebar [data-logout]')).toHaveCount(0);
  await pageA.click('#userMenuBtn');
  await expect(userMenu).toBeVisible();
  await expect(userMenu.locator('[data-user-name]')).toHaveText(nombreAdmin);
  await expect(userMenu.locator('[data-user-email]')).toHaveText('admin@ticontrol.local');
  await expect(userMenu.locator('[data-user-role]')).toHaveText('Administrador');
  await expect(userMenu.locator('a[data-nav-seccion="perfil"]')).toBeVisible();
  await expect(userMenu.locator('[data-logout]')).toBeVisible();
  await pageA.keyboard.press('Escape');
  await expect(userMenu).toBeHidden();
  await pageA.click('#userMenuBtn');
  await pageA.click('#tituloSeccion');
  await expect(userMenu).toBeHidden();

  // "Mi perfil" es una sección personal, no un modal: identidad, resumen,
  // actividad administrativa y cambio de contraseña.
  await pageA.click('#userMenuBtn');
  await pageA.click('#userMenuPanel a[data-nav-seccion="perfil"]');
  await pageA.waitForURL('**/panel.html?seccion=perfil');
  await expect(pageA.locator('[data-seccion="perfil"]')).toBeVisible();
  await expect(pageA.locator('#perfilNombre')).toHaveText(nombreAdmin);
  await expect(pageA.locator('#perfilEmail')).toHaveText('admin@ticontrol.local');
  await expect(pageA.locator('#perfilTarjetas .perfil-stat')).toHaveCount(3);
  await expect(pageA.locator('#perfilBloques')).toContainText('Actividad administrativa');
  await pageA.click('#perfilBtnPassword');
  await expect(pageA.locator('#perfilPasswordModal')).toBeVisible();
  await pageA.click('#perfilPasswordModal [data-bs-dismiss="modal"]');
  await expect(pageA.locator('#perfilPasswordModal')).toBeHidden();

  await irSeccion(pageA, 'equipos');
  await pageA.locator('#eqTabla tbody tr').first().waitFor();

  // El admin ve todas las secciones del menú.
  for (const seccion of ['dashboard', 'equipos', 'asignaciones', 'mantenimiento', 'escaner', 'usuarios']) {
    await expect(pageA.locator(`aside.app-sidebar a[data-nav-seccion="${seccion}"]`)).toBeVisible();
  }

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

  await login(pageB, 'equipos', 'tecnico', 'tec123');
  await expect(pageB.locator('#userRol')).toHaveText('Técnico');
  await expect(pageB.locator('#eqBtnNuevo')).toBeHidden();
  await pageB.locator('#eqTabla tbody tr').first().waitFor();
  await expect(pageB.locator('#eqTabla .btn-editar')).toHaveCount(0);
  await expect(pageB.locator('#eqStatsTotal')).toHaveText(String(initialTotal));

  // El técnico NO ve Asignaciones ni Usuarios en el menú.
  await expect(pageB.locator('aside.app-sidebar a[data-nav-seccion="asignaciones"]')).toBeHidden();
  await expect(pageB.locator('aside.app-sidebar a[data-nav-seccion="usuarios"]')).toBeHidden();

  // Ni forzando la URL: cae en el panel general.
  await pageB.goto('/panel.html?seccion=asignaciones');
  await expect(pageB.locator('[data-seccion="asignaciones"]')).toBeHidden();
  await expect(pageB.locator('[data-seccion="dashboard"]')).toBeVisible();
  await pageB.goto('/panel.html?seccion=equipos');
  await pageB.locator('#eqTabla tbody tr').first().waitFor();

  // Alta de equipo y rechazo de código duplicado desde el navegador admin.
  await pageA.click('#eqBtnNuevo');
  await expect(pageA.locator('#eqModal')).toBeVisible();
  await pageA.fill('#eqCodigo', CODE.toLowerCase());
  await pageA.selectOption('#eqTipo', 'Laptop');
  await pageA.fill('#eqMarca', 'Marca E2E');
  await pageA.fill('#eqModelo', 'Modelo E2E');
  await pageA.fill('#eqSerie', SERIAL);
  await pageA.fill('#eqFecha', TODAY);
  await pageA.selectOption('#eqEstado', 'Operativo');
  await pageA.fill('#eqUbicacion', 'Laboratorio E2E');
  await pageA.fill('#eqObservaciones', '<b>XSS</b>');
  await pageA.click('#eqForm button[type="submit"]');
  await expect(pageA.locator('#eqModal')).toBeHidden();
  await expect(pageA.locator('#eqStatsTotal')).toHaveText(String(initialTotal + 1));

  await filterTable(pageA, '#eqTabla', CODE);
  let createdRow = await rowByText(pageA, '#eqTabla', CODE);
  await expect(createdRow).toContainText(CODE);
  await expect(createdRow.locator('.btn-etiqueta')).toHaveCount(1);

  await pageA.click('#eqBtnNuevo');
  await expect(pageA.locator('#eqModal')).toBeVisible();
  await pageA.fill('#eqCodigo', CODE);
  await pageA.selectOption('#eqTipo', 'Laptop');
  await pageA.fill('#eqMarca', 'Duplicada');
  await pageA.fill('#eqModelo', 'Duplicada');
  await pageA.fill('#eqSerie', `${SERIAL}-DUP`);
  await pageA.fill('#eqFecha', TODAY);
  await pageA.click('#eqForm button[type="submit"]');
  await expect(pageA.locator('#eqModalAlert')).toContainText(/existe/i);
  await expect(pageA.locator('#eqModal')).toBeVisible();
  await pageA.click('#eqModal .btn-close');
  await expect(pageA.locator('#eqModal')).toBeHidden();

  // El segundo navegador ve el equipo creado en PostgreSQL.
  await pageB.reload();
  await pageB.locator('#eqTabla tbody tr').first().waitFor();
  await filterTable(pageB, '#eqTabla', CODE);
  await rowByText(pageB, '#eqTabla', CODE);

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

  // Asignación y devolución (sección solo admin).
  await irSeccion(pageA, 'asignaciones');
  await pageA.locator('#asgTabla tbody tr').first().waitFor();

  await pageA.click('#asgBtnNueva');
  await expect(pageA.locator('#asgModal')).toBeVisible();
  const activeBefore = Number((await pageA.textContent('#asgStatsActivas')).trim());
  await pageA.selectOption('#asgEquipo', CODE);
  await pageA.selectOption('#asgEmpleado', { index: 1 });
  await pageA.fill('#asgFechaEntrega', TODAY);
  await pageA.fill('#asgFechaPrevista', NEXT_MONTH);
  await pageA.fill('#asgObsEntrega', 'Prueba E2E');
  await pageA.click('#asgForm button[type="submit"]');
  await expect(pageA.locator('#asgModal')).toBeHidden();
  await expect(pageA.locator('#asgStatsActivas')).toHaveText(String(activeBefore + 1));

  await filterTable(pageA, '#asgTabla', CODE);
  const assignedRow = await rowByText(pageA, '#asgTabla', CODE);
  await expect(assignedRow).toContainText('Activa');
  await assignedRow.locator('.btn-devolver').click();
  await expect(pageA.locator('#asgModalDevolucion')).toBeVisible();
  await pageA.fill('#asgFechaDevolucion', TODAY);
  await pageA.fill('#asgObsDevolucion', 'Devuelto E2E');
  await pageA.click('#asgFormDevolucion button[type="submit"]');
  await expect(pageA.locator('#asgModalDevolucion')).toBeHidden();
  await expect(pageA.locator('#asgStatsActivas')).toHaveText(String(activeBefore));
  const returnedRow = await rowByText(pageA, '#asgTabla', CODE);
  await expect(returnedRow).toContainText('Devuelta');

  // Mantenimiento y actualización atómica del estado del equipo.
  await irSeccion(pageA, 'mantenimiento');
  await pageA.locator('#manTabla tbody tr').first().waitFor();

  await pageA.click('#manBtnNuevo');
  await expect(pageA.locator('#manModal')).toBeVisible();
  const maintenanceBefore = Number((await pageA.textContent('#manStatsTotal')).trim());
  await pageA.selectOption('#manEquipo', CODE);
  await pageA.fill('#manFecha', TODAY);
  await pageA.selectOption('#manTipo', 'Reparación');
  await pageA.selectOption('#manTecnico', 'tecnico');
  await pageA.selectOption('#manResultado', 'En reparación');
  await pageA.fill('#manDescripcion', 'Intervención E2E');
  await pageA.click('#manForm button[type="submit"]');
  await expect(pageA.locator('#manModal')).toBeHidden();
  await expect(pageA.locator('#manStatsTotal')).toHaveText(String(maintenanceBefore + 1));

  await irSeccion(pageA, 'equipos');
  await pageA.locator('#eqTabla tbody tr').first().waitFor();
  await filterTable(pageA, '#eqTabla', CODE);
  createdRow = await rowByText(pageA, '#eqTabla', CODE);
  await expect(createdRow).toContainText('En reparación');

  // Escáner: ficha existente y 404 controlado.
  await irSeccion(pageA, 'escaner');
  await pageA.fill('#escCodigoManual', 'TI-LAP-001');
  await pageA.press('#escCodigoManual', 'Enter');
  await expect(pageA.locator('#escFichaEquipo')).toBeVisible();
  await expect(pageA.locator('#escFichaCodigo')).toHaveText('TI-LAP-001');
  await expect(pageA.locator('#escFichaBody')).toContainText('Juan Pérez');

  await pageA.fill('#escCodigoManual', UNKNOWN);
  await pageA.press('#escCodigoManual', 'Enter');
  await expect(pageA.locator('#escAlert')).toContainText(/no existe/i);
  await expect(pageA.locator('#escFichaEquipo')).toBeHidden();

  // Gestión de usuarios (sección solo admin): alta, edición y desactivación.
  await irSeccion(pageA, 'usuarios');
  await pageA.locator('#usrTabla tbody tr').first().waitFor();
  const usuarioNuevo = `e2e${Date.now().toString(36).slice(-6)}`;

  await pageA.click('#usrBtnNuevo');
  await expect(pageA.locator('#usrModal')).toBeVisible();
  await pageA.fill('#usrUsername', usuarioNuevo);
  await pageA.fill('#usrPassword', 'clave123');
  await pageA.selectOption('#usrRol', 'Tecnico');
  await pageA.fill('#usrNombre', 'Técnico');
  await pageA.fill('#usrApellidos', 'E2E');
  await pageA.fill('#usrEmail', `${usuarioNuevo}@ticontrol.local`);
  await pageA.click('#usrForm button[type="submit"]');
  await expect(pageA.locator('#usrModal')).toBeHidden();
  await filterTable(pageA, '#usrTabla', usuarioNuevo);
  const usuarioRow = await rowByText(pageA, '#usrTabla', usuarioNuevo);
  await expect(usuarioRow).toContainText('Técnico');

  await usuarioRow.locator('.btn-editar').click();
  await expect(pageA.locator('#usrModal')).toBeVisible();
  await expect(pageA.locator('#usrUsername')).toBeDisabled();
  await pageA.selectOption('#usrRol', 'Administrador');
  await pageA.click('#usrForm button[type="submit"]');
  await expect(pageA.locator('#usrModal')).toBeHidden();
  await filterTable(pageA, '#usrTabla', usuarioNuevo);
  const usuarioRow2 = await rowByText(pageA, '#usrTabla', usuarioNuevo);
  await expect(usuarioRow2).toContainText('Administrador');

  await usuarioRow2.locator('.btn-editar').click();
  await expect(pageA.locator('#usrModal')).toBeVisible();
  await pageA.uncheck('#usrActivo');
  await pageA.click('#usrForm button[type="submit"]');
  await expect(pageA.locator('#usrModal')).toBeHidden();
  await filterTable(pageA, '#usrTabla', usuarioNuevo);
  await expect(await rowByText(pageA, '#usrTabla', usuarioNuevo)).toContainText('Inactiva');

  // El técnico registra mantenimiento; el selector se fija a sí mismo.
  await irSeccion(pageB, 'mantenimiento');
  await pageB.locator('#manTabla tbody tr').first().waitFor();
  await expect(pageB.locator('#manTitulo')).toHaveText('Mis mantenimientos');
  await pageB.click('#manBtnNuevo');
  await expect(pageB.locator('#manModal')).toBeVisible();
  await expect(pageB.locator('#manTecnico')).toBeDisabled();
  await expect(pageB.locator('#manTecnico')).toHaveValue('tecnico');
  await pageB.click('#manModal .btn-close');
  await expect(pageB.locator('#manModal')).toBeHidden();

  // El técnico solo ve sus propias intervenciones en la tabla.
  const tecnicosVisibles = await pageB.$$eval('#manTabla tbody tr', (rows) =>
    rows.map((row) => row.textContent || '')
  );
  expect(tecnicosVisibles.length).toBeGreaterThan(0);
  for (const fila of tecnicosVisibles) {
    expect(fila).not.toContain('Pedro Sánchez');
  }

  // Logout real desde el menú de usuario y guardia del servidor.
  await pageA.click('#userMenuBtn');
  await pageA.click('#userMenuPanel [data-logout]');
  await pageA.waitForURL((url) => url.pathname === '/');
  await pageA.goto('/panel.html');
  await pageA.waitForURL(/\/\?next=\/panel\.html$/);

  await pageB.click('#userMenuBtn');
  await pageB.click('#userMenuPanel [data-logout]');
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

test('Mi perfil es individual por usuario y permite autoeditar datos', async ({ browser }) => {
  const contextos = [];
  const paginas = [];
  const errores = [];

  async function editarPerfil(page, nombres, apellidos, email) {
    await page.click('#perfilBtnEditar');
    await expect(page.locator('#perfilEditarModal')).toBeVisible();
    await expect(page.locator('#perfilEditarUsername')).toHaveAttribute('readonly', '');
    await page.fill('#perfilEditarNombres', nombres);
    await page.fill('#perfilEditarApellidos', apellidos);
    await page.fill('#perfilEditarEmail', email);
    await page.click('#perfilEditarForm button[type="submit"]');
    await expect(page.locator('#perfilEditarModal')).toBeHidden();
  }

  try {
    const perfiles = [
      ['admin', 'admin123', null, 'Actividad administrativa'],
      ['tecnico', 'tec123', 'Luis García', 'Solicitudes asignadas'],
      ['jperez', 'sol123', 'Juan Pérez', 'Mis solicitudes'],
    ];

    for (const [username, password, nombre, bloque] of perfiles) {
      const context = await browser.newContext({ viewport: { width: 1366, height: 900 } });
      const page = await context.newPage();
      contextos.push(context);
      paginas.push(page);
      errores.push(watch(page, `perfil-${username}`));
      await login(page, 'perfil', username, password);
      await expect(page.locator('#perfilContenido')).toBeVisible();
      if (nombre) {
        await expect(page.locator('#perfilNombre')).toHaveText(nombre);
      } else {
        await expect(page.locator('#perfilNombre')).toContainText(/\S+/);
      }
      await expect(page.locator('#perfilBloques')).toContainText(bloque);
    }

    await expect(paginas[0].locator('#perfilTarjetas .perfil-stat')).toHaveCount(3);
    await expect(paginas[1].locator('#perfilTarjetas .perfil-stat')).toHaveCount(4);
    await expect(paginas[2].locator('#perfilTarjetas .perfil-stat')).toHaveCount(4);
    await expect(paginas[2].locator('#perfilBloques')).toContainText('TI-LAP-001');
    await expect(paginas[2].locator('#perfilBloques')).not.toContainText('TI-PRO-006');

    const solicitante = paginas[2];
    await editarPerfil(
      solicitante,
      'Juan Alberto',
      'Pérez Soto',
      'juan.alberto@ticontrol.local'
    );

    try {
      await expect(solicitante.locator('#perfilNombre')).toHaveText('Juan Alberto Pérez Soto');
      await expect(solicitante.locator('#perfilEmail')).toHaveText('juan.alberto@ticontrol.local');
      await expect(solicitante.locator('#userName')).toHaveText('Juan Alberto Pérez Soto');
      await expect(solicitante.locator('#perfilAlert')).toContainText('actualizaron');

      await solicitante.reload();
      await expect(solicitante.locator('#perfilContenido')).toBeVisible();
      await expect(solicitante.locator('#perfilNombre')).toHaveText('Juan Alberto Pérez Soto');
      await expect(solicitante.locator('#userName')).toHaveText('Juan Alberto Pérez Soto');
    } finally {
      await editarPerfil(
        solicitante,
        'Juan',
        'Pérez',
        'juan.perez@ticontrol.local'
      );
    }

    await expect(solicitante.locator('#perfilNombre')).toHaveText('Juan Pérez');
    expect(errores.flatMap((e) => e.pageErrors)).toEqual([]);
    expect(errores.flatMap((e) => e.consoleErrors)).toEqual([]);
    expect(errores.flatMap((e) => e.failedRequests)).toEqual([]);
    expect(errores.flatMap((e) => e.httpErrors)).toEqual([]);
  } finally {
    await Promise.all(contextos.map((context) => context.close()));
  }
});

test('la etiqueta Code128 generada se imprime y se puede decodificar', async ({ browser }) => {
  const context = await browser.newContext({ viewport: { width: 1366, height: 900 } });
  const page = await context.newPage();
  const errors = watch(page, 'etiqueta');

  await login(page, 'escaner', 'admin', 'admin123');
  await page.fill('#escCodigoManual', 'TI-LAP-001');
  await page.press('#escCodigoManual', 'Enter');
  await expect(page.locator('#escFichaEquipo')).toBeVisible();
  await expect(page.locator('#escBtnEtiqueta')).toBeEnabled();

  await page.evaluate(() => {
    window.__printCalled = false;
    window.print = () => {
      window.__printCalled = true;
    };
  });
  await page.click('#escBtnEtiqueta');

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

  await login(page, 'escaner', 'admin', 'admin123');
  expect(await page.locator('#escViewport').getAttribute('data-scan-engine')).toBeNull();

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

  await page.click('#escBtnCamara');
  await expect(page.locator('#escViewport')).toHaveAttribute('data-scan-engine', 'zxing');
  await expect(page.locator('#escFichaEquipo')).toBeVisible({ timeout: 20000 });
  await expect(page.locator('#escFichaCodigo')).toHaveText('TI-LAP-001');

  expect(errors.pageErrors).toEqual([]);
  expect(errors.consoleErrors).toEqual([]);
  expect(errors.failedRequests).toEqual([]);
  expect(errors.httpErrors).toEqual([]);

  await context.close();
});

test('el inicio de sesión acepta el correo institucional', async ({ browser }) => {
  const context = await browser.newContext({ viewport: { width: 1366, height: 900 } });
  const page = await context.newPage();
  const errors = watch(page, 'login-correo');

  await page.goto('/?next=/panel.html?seccion=perfil');
  await expect(page.locator('label[for="username"]')).toHaveText('Correo electrónico');
  await expect(page.locator('#usernameHelp')).toContainText('correo registrado');
  await page.fill('#username', 'LUIS.GARCIA@TICONTROL.LOCAL');
  await page.fill('#password', 'tec123');
  await page.click('#loginBtn');

  await page.waitForURL('**/panel.html?seccion=perfil');
  await expect(page.locator('#userName')).toHaveText('Luis García');
  await expect(page.locator('#userRol')).toHaveText('Técnico');

  expect(errors.pageErrors).toEqual([]);
  expect(errors.consoleErrors).toEqual([]);
  expect(errors.failedRequests).toEqual([]);
  expect(errors.httpErrors).toEqual([]);

  await context.close();
});

test('el administrador inicia sesión con su correo registrado', async ({ browser }) => {
  const context = await browser.newContext({ viewport: { width: 1366, height: 900 } });
  const page = await context.newPage();
  const errors = watch(page, 'login-admin-correo');

  await page.goto('/?next=/panel.html?seccion=perfil');
  await page.fill('#username', 'ADMIN@TICONTROL.LOCAL');
  await page.fill('#password', 'admin123');
  await page.click('#loginBtn');

  await page.waitForURL('**/panel.html?seccion=perfil');
  await expect(page.locator('#userName')).toContainText(/\S+/);
  await expect(page.locator('#userRol')).toHaveText('Administrador');
  await expect(page.locator('[data-user-email]')).toHaveText('admin@ticontrol.local');

  expect(errors.pageErrors).toEqual([]);
  expect(errors.consoleErrors).toEqual([]);
  expect(errors.failedRequests).toEqual([]);
  expect(errors.httpErrors).toEqual([]);

  await context.close();
});

test('el perfil recordado conserva el correo registrado', async ({ browser }) => {
  const context = await browser.newContext({ viewport: { width: 1366, height: 900 } });
  const page = await context.newPage();
  const errors = watch(page, 'login-perfil-correo');

  await page.goto('/');
  await page.check('#remember');
  await page.fill('#username', 'admin@ticontrol.local');
  await page.fill('#password', 'admin123');
  await page.click('#loginBtn');
  await page.waitForURL('**/panel.html');

  await page.click('#userMenuBtn');
  await page.click('#userMenuPanel [data-logout]');
  await page.waitForURL((url) => url.pathname === '/');

  await expect(page.locator('#quickLoginView')).toBeVisible();
  await expect(page.locator('#quickMeta')).toContainText('admin@ticontrol.local');
  await expect(page.locator('#loginFormView')).toBeHidden();

  expect(errors.pageErrors).toEqual([]);
  expect(errors.consoleErrors).toEqual([]);
  expect(errors.failedRequests).toEqual([]);
  expect(errors.httpErrors).toEqual([]);

  await context.close();
});
