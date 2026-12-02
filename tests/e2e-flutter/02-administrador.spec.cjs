const { test, expect } = require('@playwright/test');
const {
  CREDENCIALES,
  abrirEquipoPorCodigo,
  captura,
  escribir,
  esperarAviso,
  iniciarSesion,
  irA,
  marcaUnica,
  seleccionar,
} = require('./helpers.cjs');

test('el administrador crea un equipo, lo asigna, lo devuelve y lo audita', async ({ page }) => {
  const codigo = marcaUnica('TI-E2E');
  const modelo = `ThinkPad ${codigo}`;

  await iniciarSesion(page, CREDENCIALES.admin);
  await irA(page, 'Equipos');
  await page.getByRole('button', { name: 'Nuevo equipo', exact: true }).click();
  await expect(page.getByText('Nuevo equipo', { exact: true }).first()).toBeVisible();

  await escribir(page, 'Código de identificación *', codigo);
  await seleccionar(page, /^Tipo \*/, 'Laptop');
  await escribir(page, 'Marca *', 'Lenovo');
  await escribir(page, 'Modelo *', modelo);
  await escribir(page, 'Número de serie', `SN-${codigo}`);
  await seleccionar(page, /^Facultad \*/, 'Ciencias');
  await escribir(page, 'Ubicación', 'Laboratorio de aceptación');
  await escribir(page, 'Observaciones', 'Alta realizada por la suite Flutter Web.');
  await captura(page, '02-equipo-formulario');

  await page.getByRole('button', { name: 'Guardar equipo', exact: true }).click();
  await esperarAviso(page, 'Equipo guardado correctamente.');
  await expect(page.getByText('Inventario de equipos', { exact: true }).first()).toBeVisible();

  await abrirEquipoPorCodigo(page, codigo);
  await expect(page.getByText(modelo, { exact: false }).first()).toBeVisible();
  await expect(page.getByText('Ciencias', { exact: false }).first()).toBeVisible();
  await captura(page, '02-equipo-creado');

  await page
    .getByRole('button', { name: new RegExp(codigo) })
    .first()
    .click();
  await page.getByRole('button', { name: 'Editar equipo', exact: true }).click();
  await expect(page.getByText('Editar equipo', { exact: true }).first()).toBeVisible();
  await escribir(page, 'Ubicación', 'Laboratorio de aceptación actualizado');
  await page.getByRole('button', { name: 'Guardar equipo', exact: true }).click();
  await expect(
    page.getByText('Laboratorio de aceptación actualizado', { exact: false }).first(),
  ).toBeVisible({ timeout: 20000 });
  await captura(page, '02-equipo-editado');
  await page.goBack();
  await expect(page.getByText('Inventario de equipos', { exact: true }).first()).toBeVisible({
    timeout: 15000,
  });

  await irA(page, 'Asignaciones');
  await page.getByRole('button', { name: 'Nueva asignación', exact: true }).click();
  await expect(page.getByText('Nueva asignación', { exact: true }).first()).toBeVisible();

  await escribir(page, 'Buscar equipo disponible', codigo);
  await page.waitForTimeout(1200);
  await seleccionar(page, /^Equipo disponible/, new RegExp(`^${codigo} ·`));
  await seleccionar(page, /^Solicitante responsable/, 'Juan Pérez (@jperez)');
  await escribir(page, 'Observaciones de entrega (opcional)', 'Entrega de aceptación E2E.');
  await page.getByRole('button', { name: 'Guardar asignación', exact: true }).click();
  await esperarAviso(page, 'Asignación registrada correctamente.');

  const tarjetaAsignacion = page
    .getByRole('button', { name: new RegExp(codigo) })
    .first();
  await expect(tarjetaAsignacion).toBeVisible({ timeout: 20000 });
  await tarjetaAsignacion.click();
  await expect(page.getByText(/^Asignación #\d+$/).first()).toBeVisible();
  await expect(page.getByText(/Juan Pérez/).first()).toBeVisible();
  await expect(page.getByText(/Activa/).first()).toBeVisible();
  await captura(page, '02-asignacion-activa');

  await page.getByRole('button', { name: 'Registrar devolución', exact: true }).click();
  await expect(page.getByText('Registrar devolución', { exact: true }).first()).toBeVisible();
  await escribir(page, 'Observaciones de devolución', 'Devuelto en aceptación E2E.');
  await page.getByRole('button', { name: 'Confirmar devolución', exact: true }).click();
  await esperarAviso(page, 'Devolución registrada correctamente.');
  await expect(page.getByText(/Devuelta/).first()).toBeVisible();
  await expect(page.getByText(/Devuelto por/).first()).toBeVisible();
  await captura(page, '02-asignacion-devuelta');

  await page.goBack();
  await expect(
    page.getByRole('button', { name: 'Nueva asignación', exact: true }).first(),
  ).toBeVisible({ timeout: 15000 });
  await irA(page, 'Auditoría');
  await escribir(page, 'Usuario o responsable', codigo);
  await page.waitForTimeout(1600);
  await expect(page.getByText(codigo, { exact: false }).first()).toBeVisible({
    timeout: 15000,
  });
  await expect(page.getByText(/Acción: asignar/).first()).toBeVisible();
  await expect(page.getByText(/Acción: devolver/).first()).toBeVisible();
  await expect(page.getByText(/Acción: actualizar/).first()).toBeVisible();
  await expect(page.getByText(/Devolución/).first()).toBeVisible();
  await captura(page, '02-auditoria-equipo');
});
