const { test, expect } = require('@playwright/test');
const {
  CREDENCIALES,
  captura,
  escribir,
  iniciarSesion,
  irA,
  marcaUnica,
} = require('./helpers.cjs');

test('el escáner manual respeta el alcance por facultad', async ({ page }) => {
  await iniciarSesion(page, CREDENCIALES.solicitante);
  await irA(page, 'Escáner');
  await expect(page.getByText('Escanear equipo', { exact: true }).first()).toBeVisible();

  await escribir(page, /Código Code128/, 'TI-LAP-001');
  await page.keyboard.press('Enter');
  await expect(
    page.getByRole('button', { name: /TI-LAP-001/ }).first(),
  ).toBeVisible({ timeout: 15000 });
  await expect(page.getByText(/Juan Pérez/).first()).toBeVisible();
  await expect(page.getByText(/Ciencias/).first()).toBeVisible();
  await captura(page, '04-escaner-propio');

  const campoCodigo = page
    .getByRole('textbox', { name: /Código Code128/ })
    .filter({ visible: true })
    .first();
  await campoCodigo.click();
  await page.keyboard.press('Control+A');
  await page.keyboard.press('Backspace');
  await page.keyboard.type('TI-LAP-002', { delay: 20 });
  await page.keyboard.press('Enter');
  await expect(
    page.getByText('El equipo no existe o no está disponible para tu cuenta.', {
      exact: true,
    }).first(),
  ).toBeVisible({ timeout: 15000 });
  await expect(page.getByRole('button', { name: /TI-LAP-001/ })).toHaveCount(0);
  await expect(page.getByText(/Responsable/)).toHaveCount(0);
  await captura(page, '04-escaner-fuera-alcance');
});

test('cada rol actualiza sus datos personales', async ({ browser }) => {
  const casos = [
    { credencial: CREDENCIALES.admin, rol: 'admin', nombre: `Admin ${marcaUnica('E2E')}` },
    { credencial: CREDENCIALES.tecnico, rol: 'tecnico', nombre: `Luis ${marcaUnica('E2E')}` },
    { credencial: CREDENCIALES.solicitante, rol: 'solicitante', nombre: `Juan ${marcaUnica('E2E')}` },
  ];

  for (const caso of casos) {
    const contexto = await browser.newContext({ viewport: { width: 1366, height: 900 } });
    const page = await contexto.newPage();
    await iniciarSesion(page, caso.credencial);
    await irA(page, 'Mi perfil');
    await expect(page.getByText('Editar perfil', { exact: true }).first()).toBeVisible({
      timeout: 15000,
    });
    await page.getByRole('button', { name: 'Editar perfil', exact: true }).first().click();
    await expect(page.getByText('Editar perfil', { exact: true }).first()).toBeVisible();
    await escribir(page, 'Nombres', caso.nombre);
    await escribir(page, 'Apellidos', 'Actualizado E2E');
    await escribir(page, 'Correo', `${caso.rol}.${Date.now()}@ticontrol.local`);
    await page.getByRole('button', { name: 'Guardar cambios', exact: true }).click();
    await expect(
      page.getByText(new RegExp(`${caso.nombre} Actualizado E2E`)).first(),
    ).toBeVisible({ timeout: 20000 });
    await captura(page, `04-perfil-${caso.rol}`);
    await contexto.close();
  }
});

test('el cambio de contraseña revoca la sesión y permite entrar con la nueva', async ({ page }) => {
  const nueva = 'NuevaClaveE2E123';
  await iniciarSesion(page, CREDENCIALES.tecnico);
  await irA(page, 'Mi perfil');
  await page.getByRole('button', { name: 'Cambiar contraseña', exact: true }).first().click();
  await expect(page.getByText('Cambiar contraseña', { exact: true }).first()).toBeVisible();
  await escribir(page, 'Contraseña actual', CREDENCIALES.tecnico.clave);
  await escribir(page, 'Nueva contraseña', nueva);
  await escribir(page, 'Confirmar nueva contraseña', nueva);
  await page.getByRole('button', { name: 'Cambiar contraseña', exact: true }).last().click();
  await expect(
    page.getByText('Contraseña actualizada', { exact: true }).first(),
  ).toBeVisible({ timeout: 20000 });
  await expect(
    page.getByText(/Los tokens anteriores quedaron revocados/).first(),
  ).toBeVisible();
  await captura(page, '04-password-actualizada');
  await page.getByRole('button', { name: 'Entendido', exact: true }).click();
  await expect(page.getByText('Iniciar sesión', { exact: true }).first()).toBeVisible({
    timeout: 20000,
  });

  await iniciarSesion(page, {
    ...CREDENCIALES.tecnico,
    clave: nueva,
  });
  await expect(page.getByText('Panel de control', { exact: true }).first()).toBeVisible();
});
