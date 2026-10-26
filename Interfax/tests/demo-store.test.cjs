/**
 * Pruebas del repositorio demo (sin dependencias externas).
 * Ejecutar desde la raíz del proyecto:
 *   node Interfax/tests/demo-store.test.cjs
 */

const fs = require('fs');
const path = require('path');
const vm = require('vm');
const assert = require('assert');

const jsBase = path.join(__dirname, '..', 'assets', 'js');
const storage = new Map();

global.window = global;
global.localStorage = {
  getItem: (key) => (storage.has(key) ? storage.get(key) : null),
  setItem: (key, value) => storage.set(key, String(value)),
  removeItem: (key) => storage.delete(key),
};
global.sessionStorage = {
  getItem: () => null,
  setItem: () => {},
  removeItem: () => {},
};

for (const file of ['core/utils.js', 'data/mock-data.js', 'data/demo-store.js']) {
  vm.runInThisContext(fs.readFileSync(path.join(jsBase, file), 'utf8'), { filename: file });
}

function fechaRelativa(dias) {
  const base = new Date(`${TI.utils.hoyLocal()}T00:00:00`);
  base.setDate(base.getDate() + dias);
  const pad = (n) => String(n).padStart(2, '0');
  return `${base.getFullYear()}-${pad(base.getMonth() + 1)}-${pad(base.getDate())}`;
}

(async () => {
  // Catálogo inicial
  assert.strictEqual((await TI.data.listEquipos()).length, 8, '8 equipos iniciales');
  assert.strictEqual((await TI.data.equiposDisponibles()).length, 2, '2 equipos disponibles');
  assert.strictEqual((await TI.data.listTecnicos()).length, 3, '3 técnicos activos');

  // Asignación correcta
  const asignacion = await TI.data.createAsignacion({
    equipoCodigo: 'TI-PC-003',
    empleadoId: 1,
    fechaEntrega: fechaRelativa(-30),
    fechaPrevista: fechaRelativa(60),
    obsEntrega: 'Prueba',
  });
  assert.strictEqual(asignacion.equipoCodigo, 'TI-PC-003');
  assert.strictEqual(asignacion.fechaPrevista, fechaRelativa(60));
  assert.strictEqual((await TI.data.equiposDisponibles()).length, 1, 'queda 1 disponible');

  // Doble asignación
  await assert.rejects(
    () =>
      TI.data.createAsignacion({
        equipoCodigo: 'TI-PC-003',
        empleadoId: 2,
        fechaEntrega: fechaRelativa(-10),
      }),
    /asignación activa/,
    'doble asignación bloqueada'
  );

  // Fecha prevista anterior a la entrega
  await assert.rejects(
    () =>
      TI.data.createAsignacion({
        equipoCodigo: 'TI-MON-004',
        empleadoId: 2,
        fechaEntrega: fechaRelativa(-10),
        fechaPrevista: fechaRelativa(-20),
      }),
    /anterior a la fecha de entrega/,
    'fecha prevista inválida'
  );

  // Equipo no operativo
  await assert.rejects(
    () =>
      TI.data.createAsignacion({
        equipoCodigo: 'TI-LAP-002',
        empleadoId: 2,
        fechaEntrega: fechaRelativa(-10),
      }),
    /En reparación/,
    'equipo en reparación no asignable'
  );

  // Mantenimiento que actualiza el estado
  const mantenimiento = await TI.data.createMantenimiento({
    equipoCodigo: 'TI-PC-003',
    fecha: fechaRelativa(-5),
    tecnico: 'tecnico',
    tipo: 'Reparación',
    descripcion: 'Prueba de mantenimiento',
    observaciones: '',
    resultado: 'En reparación',
  });
  assert.strictEqual(mantenimiento.estadoNuevo, 'En reparación');
  assert.strictEqual(
    (await TI.data.getEquipo('TI-PC-003')).estado,
    'En reparación',
    'estado actualizado por mantenimiento'
  );

  // Baja con asignación activa
  await assert.rejects(
    () =>
      TI.data.createMantenimiento({
        equipoCodigo: 'TI-LAP-001',
        fecha: fechaRelativa(-5),
        tecnico: 'tecnico',
        tipo: 'Reparación',
        descripcion: 'Baja con asignación',
        resultado: 'Dado de baja',
      }),
    /asignación activa/,
    'baja con asignación bloqueada'
  );

  // Devolución y doble devolución
  const devuelta = await TI.data.devolverAsignacion(1, {
    fechaDevolucion: fechaRelativa(-2),
    obsDevolucion: 'Devuelto en buen estado',
  });
  assert.strictEqual(devuelta.activa, false);
  assert.strictEqual(devuelta.obsDevolucion, 'Devuelto en buen estado');
  await assert.rejects(
    () => TI.data.devolverAsignacion(1, { fechaDevolucion: fechaRelativa(-1) }),
    /ya fue devuelta/,
    'doble devolución bloqueada'
  );

  // Ficha completa
  const ficha = await TI.data.getFichaEquipo('TI-PC-003');
  assert.strictEqual(ficha.equipo.codigo, 'TI-PC-003');
  assert.ok(ficha.historial.length >= 1, 'historial incluido en la ficha');

  // Código duplicado
  await assert.rejects(
    () =>
      TI.data.createEquipo({
        codigo: 'TI-LAP-001',
        tipo: 'Laptop',
        marca: 'X',
        modelo: 'Y',
        serie: 'Z',
        fechaAdquisicion: fechaRelativa(-100),
        estado: 'Operativo',
      }),
    /Ya existe/,
    'código duplicado bloqueado'
  );

  // Utilidades
  assert.strictEqual(
    TI.utils.escapeHtml('<img src=x onerror=alert(1)>'),
    '&lt;img src=x onerror=alert(1)&gt;'
  );
  assert.strictEqual(TI.utils.formatDate('2026-10-26'), '26/10/2026');
  assert.strictEqual(TI.utils.hoyLocal().length, 10);

  // Reset de la demo
  await TI.data.reset();
  assert.strictEqual((await TI.data.listEquipos()).length, 8, 'reset restaura equipos');
  assert.strictEqual((await TI.data.equiposDisponibles()).length, 2, 'reset restaura disponibles');

  console.log('OK: pruebas del repositorio demo');
})().catch((err) => {
  console.error(err);
  process.exit(1);
});
