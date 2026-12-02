const fs = require('node:fs');
const path = require('node:path');
const { expect } = require('@playwright/test');

const WEB_ORIGIN = (process.env.E2E_FLUTTER_BASE_URL || 'http://127.0.0.1:8130').replace(/\/$/, '');
const API_ORIGIN = (process.env.E2E_API_BASE_URL || 'http://127.0.0.1:8124').replace(/\/$/, '');
const CAPTURAS = path.resolve(__dirname, '..', '..', 'DOCUMENTOS', 'capturas', 'flutter');

const CREDENCIALES = {
  admin: { usuario: 'admin', clave: 'admin123', nombre: 'Administrador del Sistema' },
  tecnico: { usuario: 'tecnico', clave: 'tec123', nombre: 'Luis García' },
  tecnicoCiencias: { usuario: 'psanchez', clave: 'tec123', nombre: 'Pedro Sánchez' },
  solicitante: { usuario: 'jperez', clave: 'sol123', nombre: 'Juan Pérez' },
};

const CORREOS_WEB = {
  admin: 'admin@ticontrol.local',
  tecnico: 'luis.garcia@ticontrol.local',
  psanchez: 'pedro.sanchez@ticontrol.local',
  jperez: 'juan.perez@ticontrol.local',
};

function marcaUnica(prefijo) {
  return `${prefijo}-${Date.now().toString(36).toUpperCase()}`;
}

function escaparRegex(texto) {
  return texto.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
}

function etiquetaExacta(texto) {
  return new RegExp(`^${escaparRegex(texto)}$`);
}

async function abrirApp(page, ruta = '#/login') {
  await page.goto(`${WEB_ORIGIN}/${ruta}`, {
    waitUntil: 'domcontentloaded',
    timeout: 120000,
  });
  await page.waitForFunction(
    () =>
      Boolean(document.querySelector('flt-semantics-placeholder')) ||
      document.querySelectorAll('flt-semantics').length > 3,
    null,
    { timeout: 60000 },
  );
  await page.evaluate(() => {
    const placeholder = document.querySelector('flt-semantics-placeholder');
    if (placeholder) placeholder.click();
  });
  await page.waitForFunction(
    () => document.querySelectorAll('flt-semantics').length > 3,
    null,
    { timeout: 30000 },
  );
  await page.waitForTimeout(700);
}

async function campo(page, etiqueta, scope = page) {
  if (typeof etiqueta === 'string') {
    const exacto = scope
      .getByLabel(etiqueta, { exact: true })
      .filter({ visible: true });
    if ((await exacto.count()) > 0) return exacto.first();
  }
  return scope.getByLabel(etiqueta, { exact: false }).filter({ visible: true }).first();
}

async function escribir(page, etiqueta, valor, scope = page) {
  const entrada = await campo(page, etiqueta, scope);
  await entrada.click();
  await page.keyboard.press('Control+A');
  await page.keyboard.press('Backspace');
  await page.keyboard.type(String(valor), { delay: 12 });
}

async function iniciarSesion(page, credencial = CREDENCIALES.admin) {
  await abrirApp(page, '#/login');
  await escribir(page, 'Usuario o correo', credencial.usuario);
  await escribir(page, 'Contraseña', credencial.clave);
  await page.getByRole('button', { name: 'Ingresar', exact: true }).click();
  await expect(
    page.getByRole('button', { name: 'Cerrar sesión', exact: true }).first(),
  ).toBeVisible({ timeout: 30000 });
  await page.waitForTimeout(700);
}

async function cerrarSesion(page) {
  await page.getByRole('button', { name: 'Cerrar sesión', exact: true }).first().click();
  await expect(page.getByText('Iniciar sesión', { exact: true }).first()).toBeVisible({
    timeout: 15000,
  });
}

async function irA(page, etiqueta) {
  const objetivo = () =>
    page.getByRole('button', { name: etiquetaExacta(etiqueta) }).first();
  if (!(await objetivo().isVisible().catch(() => false))) {
    await page.getByRole('button', { name: 'Abrir menú', exact: true }).click();
    await page.waitForTimeout(500);
  }
  await expect(objetivo()).toBeVisible({ timeout: 15000 });
  await objetivo().click();
  await page.waitForTimeout(1200);
}

async function seleccionar(page, etiqueta, opcion, scope = page) {
  const boton = scope.getByRole('button', { name: etiqueta }).first();
  await boton.click();
  const item = page
    .getByRole('menuitem', {
      name: opcion,
      ...(typeof opcion === 'string' ? { exact: true } : {}),
    })
    .last();
  await expect(item).toBeVisible({ timeout: 10000 });
  await item.click();
  await page.waitForTimeout(350);
}

async function alcanceDialogo(page, titulo) {
  for (const rol of ['alertdialog', 'dialog']) {
    const dialogos = page.getByRole(rol);
    if ((await dialogos.count()) > 0) return dialogos.last();
  }
  return page.locator('flt-semantics').filter({ hasText: titulo }).last();
}

async function captura(page, nombre) {
  fs.mkdirSync(CAPTURAS, { recursive: true });
  await page.screenshot({
    path: path.join(CAPTURAS, `${nombre}.png`),
    animations: 'disabled',
  });
}

async function tokenApi(request, usuario, clave) {
  const respuesta = await request.post(`${API_ORIGIN}/api/auth/token/`, {
    data: { username: usuario, password: clave },
  });
  expect(
    respuesta.ok(),
    `No se pudo autenticar ${usuario}: ${respuesta.status()} ${await respuesta.text()}`,
  ).toBeTruthy();
  return (await respuesta.json()).access;
}

async function apiFetch(request, metodo, ruta, token, data) {
  const respuesta = await request.fetch(`${API_ORIGIN}${ruta}`, {
    method: metodo,
    headers: {
      Authorization: `Bearer ${token}`,
      ...(data ? { 'Content-Type': 'application/json' } : {}),
    },
    ...(data ? { data } : {}),
  });
  const texto = await respuesta.text();
  if (!respuesta.ok()) {
    throw new Error(`${metodo} ${ruta} → ${respuesta.status()}: ${texto}`);
  }
  return texto ? JSON.parse(texto) : null;
}

async function facultadesApi(request, token) {
  const datos = await apiFetch(request, 'GET', '/api/facultades/', token);
  const lista = Array.isArray(datos) ? datos : datos.results || [];
  return lista;
}

async function crearEquipoApi(request, token, { codigo, facultadId, estado = 'OPERATIVO', modelo }) {
  return apiFetch(request, 'POST', '/api/equipos/', token, {
    codigo,
    tipo: 'LAPTOP',
    marca: 'Lenovo',
    modelo: modelo || 'ThinkPad E2E',
    serie: `SN-${codigo}`,
    fechaAdquisicion: '2024-03-15',
    facultadId,
    estado,
    ubicacion: 'Laboratorio E2E',
    observaciones: 'Equipo temporal de aceptación automatizada.',
  });
}

async function abrirEquipoPorCodigo(page, codigo) {
  const buscador = page.getByLabel(/Buscar equipo/i).first();
  await buscador.click();
  await page.keyboard.press('Control+A');
  await page.keyboard.press('Backspace');
  await page.keyboard.type(codigo, { delay: 15 });
  await page.waitForTimeout(1200);
  await expect(
    page.getByRole('button', { name: new RegExp(escaparRegex(codigo)) }).first(),
  ).toBeVisible({ timeout: 15000 });
}

async function esperarAviso(page, texto, timeout = 20000) {
  await expect(page.getByText(texto, { exact: true }).first()).toBeVisible({ timeout });
}

async function loginWeb(page, usuario, clave, seccion = 'equipos') {
  const correo = usuario.includes('@')
    ? usuario
    : CORREOS_WEB[usuario] || usuario;
  await page.goto(`${API_ORIGIN}/panel.html?seccion=${seccion}`, {
    waitUntil: 'domcontentloaded',
    timeout: 60000,
  });
  await page.waitForURL(/\/\?next=/, { timeout: 30000 });
  await page.fill('#username', correo);
  await page.fill('#password', clave);
  await page.click('#loginBtn');
  await expect
    .poll(() => page.url(), { timeout: 30000 })
    .toContain(`/panel.html?seccion=${seccion}`);
  await expect(page.locator('#eqTabla')).toBeVisible({ timeout: 30000 });
  await page.waitForTimeout(800);
}

async function esperarTexto(page, texto, timeout = 20000) {
  await expect(page.getByText(texto, { exact: false }).first()).toBeVisible({ timeout });
}

module.exports = {
  API_ORIGIN,
  CAPTURAS,
  CREDENCIALES,
  WEB_ORIGIN,
  abrirApp,
  abrirEquipoPorCodigo,
  alcanceDialogo,
  apiFetch,
  campo,
  captura,
  cerrarSesion,
  crearEquipoApi,
  escribir,
  esperarAviso,
  esperarTexto,
  facultadesApi,
  iniciarSesion,
  irA,
  loginWeb,
  marcaUnica,
  seleccionar,
  tokenApi,
};
