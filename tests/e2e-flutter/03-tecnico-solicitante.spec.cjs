const { test, expect } = require('@playwright/test');
const {
  CREDENCIALES,
  alcanceDialogo,
  captura,
  escribir,
  esperarAviso,
  iniciarSesion,
  irA,
  marcaUnica,
  seleccionar,
} = require('./helpers.cjs');

test('una solicitud creada por el solicitante la atiende el técnico y ambos ven el cambio', async ({ browser }) => {
  const descripcion = `Falla de aceptación ${marcaUnica('SOL')}`;

  const solicitanteContext = await browser.newContext({ viewport: { width: 1366, height: 900 } });
  const solicitante = await solicitanteContext.newPage();
  await iniciarSesion(solicitante, CREDENCIALES.solicitante);
  await irA(solicitante, 'Solicitudes');
  await expect(
    solicitante.getByRole('button', { name: 'Nueva solicitud', exact: true }),
  ).toBeVisible({ timeout: 15000 });

  await solicitante.getByRole('button', { name: 'Nueva solicitud', exact: true }).click();
  await expect(
    solicitante.getByText('Nueva solicitud de soporte', { exact: true }).first(),
  ).toBeVisible();
  const dialogoSolicitud = await alcanceDialogo(solicitante, 'Nueva solicitud de soporte');
  await escribir(solicitante, 'Buscar equipo', 'TI-PC-003', dialogoSolicitud);
  await solicitante.waitForTimeout(1000);
  await solicitante
    .getByRole('button', { name: /TI-PC-003/ })
    .first()
    .click();
  await expect(solicitante.getByText(/TI-PC-003/).first()).toBeVisible();
  await escribir(solicitante, 'Descripción de la falla *', descripcion, dialogoSolicitud);
  await seleccionar(solicitante, /^Prioridad/, 'Alta', dialogoSolicitud);
  await solicitante.getByRole('button', { name: 'Registrar solicitud', exact: true }).click();
  await esperarAviso(solicitante, 'Solicitud registrada correctamente.');

  const tarjetaSolicitud = solicitante
    .getByRole('button', { name: new RegExp(descripcion) })
    .first();
  await expect(tarjetaSolicitud).toBeVisible({ timeout: 15000 });
  await tarjetaSolicitud.click();
  await expect(solicitante.getByText(/^Solicitud #\d+$/).first()).toBeVisible();
  await expect(solicitante.getByText(/Pendiente/).first()).toBeVisible();
  await captura(solicitante, '03-solicitud-pendiente');

  const tecnicoContext = await browser.newContext({ viewport: { width: 1366, height: 900 } });
  const tecnico = await tecnicoContext.newPage();
  await iniciarSesion(tecnico, CREDENCIALES.tecnicoCiencias);
  await irA(tecnico, 'Solicitudes');
  await expect(
    tecnico.getByLabel(/Buscar por equipo/).first(),
  ).toBeVisible({ timeout: 15000 });
  await escribir(tecnico, /Buscar por equipo/, 'TI-PC-003');
  await tecnico.waitForTimeout(1400);
  const tarjetaTecnico = tecnico
    .getByRole('button', { name: new RegExp(descripcion) })
    .first();
  await expect(tarjetaTecnico).toBeVisible({ timeout: 15000 });
  await tarjetaTecnico.click();
  await expect(tecnico.getByText(/^Solicitud #\d+$/).first()).toBeVisible();
  await expect(tecnico.getByText(/Pendiente/).first()).toBeVisible();
  await captura(tecnico, '03-solicitud-bandeja-tecnico');

  await tecnico.getByRole('button', { name: 'Tomar e iniciar solicitud', exact: true }).click();
  await esperarAviso(tecnico, 'Solicitud actualizada correctamente.');
  await expect(tecnico.getByText(/En proceso/).first()).toBeVisible();
  await expect(tecnico.getByText(/Pedro Sánchez/).first()).toBeVisible();
  await captura(tecnico, '03-solicitud-en-proceso');

  // El detalle del solicitante se actualiza solo, sin recargar ni pulsar nada.
  await expect(
    solicitante.getByText(/En proceso/).first(),
  ).toBeVisible({ timeout: 30000 });
  await expect(
    solicitante.getByText(/Pedro Sánchez/).first(),
  ).toBeVisible({ timeout: 30000 });
  await captura(solicitante, '03-solicitante-ve-en-proceso');

  await tecnico
    .getByRole('button', { name: 'Registrar intervención vinculada', exact: true })
    .click();
  await expect(
    tecnico.getByText('Registrar mantenimiento', { exact: true }).first(),
  ).toBeVisible({ timeout: 15000 });
  await expect(
    tecnico.getByText(/Se vinculará a la solicitud #\d+/).first(),
  ).toBeVisible();
  await escribir(tecnico, 'Descripción del trabajo *', `Intervención ${descripcion}`);
  await captura(tecnico, '03-intervencion-formulario');
  await tecnico.getByRole('button', { name: 'Registrar intervención', exact: true }).click();
  await esperarAviso(tecnico, 'Intervención vinculada y solicitud actualizada.');
  await expect(tecnico.getByText(/Resuelta/).first()).toBeVisible();
  await expect(
    tecnico.getByText(/Intervención vinculada/).first(),
  ).toBeVisible();
  await captura(tecnico, '03-solicitud-resuelta');

  await expect(
    solicitante.getByText(/Resuelta/).first(),
  ).toBeVisible({ timeout: 30000 });
  await expect(
    solicitante.getByText(/Intervención vinculada/).first(),
  ).toBeVisible({ timeout: 30000 });
  await captura(solicitante, '03-solicitante-ve-resuelta');

  await solicitanteContext.close();
  await tecnicoContext.close();
});
