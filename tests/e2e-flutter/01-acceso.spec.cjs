const { test, expect } = require('@playwright/test');
const {
  API_ORIGIN,
  CREDENCIALES,
  WEB_ORIGIN,
  abrirApp,
  captura,
  escribir,
  iniciarSesion,
  tokenApi,
} = require('./helpers.cjs');

const MENUS = {
  admin: [
    'Panel',
    'Equipos',
    'Asignaciones',
    'Mantenimiento',
    'Solicitudes',
    'Escáner',
    'Usuarios',
    'Facultades',
    'Mi perfil',
    'Estadísticas',
    'Auditoría',
  ],
  tecnico: [
    'Panel',
    'Equipos',
    'Mantenimiento',
    'Solicitudes',
    'Escáner',
    'Mi perfil',
  ],
  solicitante: [
    'Panel',
    'Equipos',
    'Solicitudes',
    'Escáner',
    'Mis equipos',
    'Mi perfil',
  ],
};

const OCULTOS = {
  admin: ['Mis equipos'],
  tecnico: ['Asignaciones', 'Usuarios', 'Facultades', 'Estadísticas', 'Auditoría', 'Mis equipos'],
  solicitante: ['Asignaciones', 'Mantenimiento', 'Usuarios', 'Facultades', 'Estadísticas', 'Auditoría'],
};

const KPIS = {
  admin: [
    'Equipos en total',
    'Usuarios activos',
    'Asignaciones activas',
    'Intervenciones',
  ],
  tecnico: ['Equipos en total', 'Mis intervenciones', 'Revisiones'],
  solicitante: [
    'Equipos en total',
    'Equipos a mi cargo',
    'Solicitudes pendientes',
    'Solicitudes resueltas',
  ],
};

const KPIS_OCULTOS = {
  admin: ['Equipos a mi cargo'],
  tecnico: ['Usuarios activos', 'Asignaciones activas', 'Equipos a mi cargo'],
  solicitante: ['Usuarios activos', 'Asignaciones activas', 'Mis intervenciones'],
};

async function verificarKpis(page, rol) {
  for (const etiqueta of KPIS[rol]) {
    await expect(
      page.getByText(etiqueta).first(),
      `El rol ${rol} debe ver el KPI ${etiqueta}`,
    ).toBeVisible({ timeout: 15000 });
  }
  for (const etiqueta of KPIS_OCULTOS[rol]) {
    await expect(
      page.getByText(etiqueta),
      `El rol ${rol} no debe ver el KPI ${etiqueta}`,
    ).toHaveCount(0);
  }
}

async function verificarMenu(page, rol) {
  for (const etiqueta of MENUS[rol]) {
    await expect(
      page.getByRole('button', { name: etiqueta, exact: true }).first(),
      `El rol ${rol} debe ver ${etiqueta}`,
    ).toBeVisible({ timeout: 15000 });
  }
  for (const etiqueta of OCULTOS[rol]) {
    await expect(
      page.getByRole('button', { name: etiqueta, exact: true }),
      `El rol ${rol} no debe ver ${etiqueta}`,
    ).toHaveCount(0);
  }
}

test.describe('acceso y navegación por rol', () => {
  test('admin, técnico y solicitante ven solo sus secciones', async ({ browser }) => {
    const adminContext = await browser.newContext({ viewport: { width: 1366, height: 900 } });
    const admin = await adminContext.newPage();
    await iniciarSesion(admin, CREDENCIALES.admin);
    await verificarMenu(admin, 'admin');
    await verificarKpis(admin, 'admin');
    await captura(admin, '01-dashboard-admin');
    await adminContext.close();

    const tecnicoContext = await browser.newContext({ viewport: { width: 1366, height: 900 } });
    const tecnico = await tecnicoContext.newPage();
    await iniciarSesion(tecnico, CREDENCIALES.tecnico);
    await verificarMenu(tecnico, 'tecnico');
    await verificarKpis(tecnico, 'tecnico');
    await captura(tecnico, '01-dashboard-tecnico');
    await tecnicoContext.close();

    const solicitanteContext = await browser.newContext({ viewport: { width: 1366, height: 900 } });
    const solicitante = await solicitanteContext.newPage();
    await iniciarSesion(solicitante, {
      ...CREDENCIALES.solicitante,
      usuario: 'juan.perez@ticontrol.local',
    });
    await verificarMenu(solicitante, 'solicitante');
    await verificarKpis(solicitante, 'solicitante');
    await captura(solicitante, '01-dashboard-solicitante');

    // Guardia de ruta: un solicitante no puede entrar a administración por URL.
    await solicitante.evaluate(() => {
      window.location.hash = '#/panel/usuarios';
    });
    await expect(solicitante).toHaveURL(/#\/panel\/dashboard/, { timeout: 15000 });
    await expect(
      solicitante.getByText('Panel de control', { exact: true }).first(),
    ).toBeVisible();
    await expect(
      solicitante.getByText('Gestión de usuarios', { exact: true }),
    ).toHaveCount(0);

    await solicitante.evaluate(() => {
      window.location.hash = '#/panel/asignaciones';
    });
    await expect(solicitante).toHaveURL(/#\/panel\/dashboard/, { timeout: 15000 });
    await solicitanteContext.close();
  });

  test('credenciales inválidas muestran error y no abren el panel', async ({ page }) => {
    await abrirApp(page);
    await escribir(page, 'Usuario o correo', 'admin');
    await escribir(page, 'Contraseña', 'clave-incorrecta');
    await page.getByRole('button', { name: 'Ingresar', exact: true }).click();
    await expect(
      page.getByText('Usuario o contraseña incorrectos.', { exact: true }),
    ).toBeVisible({ timeout: 15000 });
    await expect(page.getByText('Iniciar sesión', { exact: true }).first()).toBeVisible();
    await expect(page.getByText('Panel de control', { exact: true })).toHaveCount(0);
    await captura(page, '01-login-error');
  });

  test('CORS permite al origen Flutter consumir la API', async ({ request }) => {
    const access = await tokenApi(request, 'admin', 'admin123');
    const preflight = await request.fetch(`${API_ORIGIN}/api/equipos/`, {
      method: 'OPTIONS',
      headers: {
        Origin: WEB_ORIGIN,
        'Access-Control-Request-Method': 'GET',
        'Access-Control-Request-Headers': 'authorization',
      },
    });
    expect(preflight.ok()).toBeTruthy();
    expect(preflight.headers()['access-control-allow-origin']).toBe(WEB_ORIGIN);

    const respuesta = await request.fetch(`${API_ORIGIN}/api/equipos/?pageSize=1`, {
      headers: { Origin: WEB_ORIGIN, Authorization: `Bearer ${access}` },
    });
    expect(respuesta.ok()).toBeTruthy();
    expect(respuesta.headers()['access-control-allow-origin']).toBe(WEB_ORIGIN);
    const datos = await respuesta.json();
    expect(datos.count).toBeGreaterThan(0);
  });
});
