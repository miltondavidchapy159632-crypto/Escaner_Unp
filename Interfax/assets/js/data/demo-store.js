/**
 * Sistema de Control TI — repositorio demo persistente (Fase 0)
 * ----------------------------------------------------------------------------
 * Simula el backend usando localStorage. Aplica las reglas de negocio básicas:
 *  - Código de equipo único.
 *  - Solo equipos operativos y sin asignación activa pueden asignarse.
 *  - Una sola asignación activa por equipo.
 *  - Fechas coherentes.
 *  - Mantenimiento + cambio de estado en una sola operación.
 *  - No se da de baja un equipo con asignación activa.
 *
 * La interfaz es async a propósito: en la Fase 2 se reemplaza por fetch() a
 * Django sin tener que reescribir las pantallas.
 * ----------------------------------------------------------------------------
 */

(function (window) {
  'use strict';

  const TI = window.TI;
  const STORAGE_KEY = 'ticontrol_demo_v1';
  const STORE_VERSION = 1;
  const ESTADOS = ['Operativo', 'En reparación', 'Dado de baja'];
  const TIPOS_MANTENIMIENTO = ['Revisión', 'Reparación', 'Limpieza', 'Actualización', 'Otro'];

  function fail(message) {
    throw new Error(message);
  }

  function seedData() {
    if (!window.TI_MOCK_DATA) {
      fail('No se cargaron los datos de demostración.');
    }
    return TI.utils.clone(window.TI_MOCK_DATA);
  }

  function readStorage() {
    try {
      const raw = window.localStorage.getItem(STORAGE_KEY);
      if (!raw) return null;
      const parsed = JSON.parse(raw);
      if (!parsed || parsed.version !== STORE_VERSION || !parsed.data) return null;
      return parsed.data;
    } catch (err) {
      console.warn('[TI demo] No se pudo leer localStorage; se usará memoria temporal.', err);
      return null;
    }
  }

  function persist(data) {
    try {
      window.localStorage.setItem(STORAGE_KEY, JSON.stringify({ version: STORE_VERSION, data }));
      return true;
    } catch (err) {
      console.warn('[TI demo] No se pudo guardar en localStorage.', err);
      return false;
    }
  }

  let db = readStorage();
  if (!db) {
    db = seedData();
    persist(db);
  }

  function save() {
    persist(db);
  }

  function nextId(collection) {
    return collection.reduce((max, item) => Math.max(max, Number(item.id) || 0), 0) + 1;
  }

  function requireText(value, label) {
    const text = String(value ?? '').trim();
    if (!text) fail(`El campo "${label}" es obligatorio.`);
    return text;
  }

  function requireDate(value, label) {
    const text = String(value ?? '').trim();
    if (!text) fail(`El campo "${label}" es obligatorio.`);
    if (!/^\d{4}-\d{2}-\d{2}$/.test(text)) fail(`La fecha de "${label}" no es válida.`);
    return text;
  }

  function assertNotFuture(value, label) {
    if (value > TI.utils.hoyLocal()) {
      fail(`La fecha de "${label}" no puede ser futura.`);
    }
  }

  function findEquipo(codigo) {
    const code = TI.utils.normalizeCode(codigo);
    const equipo = db.equipos.find((e) => e.codigo === code);
    if (!equipo) fail(`No existe un equipo con el código ${code}.`);
    return equipo;
  }

  function findEmpleado(id) {
    const empleado = db.empleados.find((e) => e.id === Number(id));
    if (!empleado) fail('El responsable seleccionado no existe.');
    if (!empleado.activo) fail('El responsable seleccionado no está activo.');
    return empleado;
  }

  function findUsuario(username) {
    const usuario = db.usuarios.find(
      (u) => u.username.toLowerCase() === String(username ?? '').trim().toLowerCase()
    );
    if (!usuario) fail('El usuario seleccionado no existe.');
    if (!usuario.activo) fail('El usuario seleccionado no está activo.');
    return usuario;
  }

  function areaDe(empleado) {
    if (!empleado) return null;
    return db.areas.find((a) => a.id === empleado.areaId) || null;
  }

  function nombreEmpleado(empleado) {
    return empleado ? `${empleado.nombres} ${empleado.apellidos}` : '—';
  }

  function descripcionEquipo(equipo) {
    if (!equipo) return '—';
    return `${equipo.tipo} ${equipo.marca} ${equipo.modelo}`;
  }

  function asignacionActiva(codigo) {
    const code = TI.utils.normalizeCode(codigo);
    return db.asignaciones.find((a) => a.equipoCodigo === code && !a.fechaDevolucion) || null;
  }

  function enrichAsignacion(asignacion) {
    const empleado = db.empleados.find((e) => e.id === asignacion.empleadoId) || null;
    const area = areaDe(empleado);
    const equipo = db.equipos.find((e) => e.codigo === asignacion.equipoCodigo) || null;
    return Object.assign({}, TI.utils.clone(asignacion), {
      empleado: TI.utils.clone(empleado),
      area: TI.utils.clone(area),
      empleadoNombre: nombreEmpleado(empleado),
      empleadoDetalle: empleado
        ? `${nombreEmpleado(empleado)} · ${empleado.cargo} (${area ? area.nombre : 'Sin área'})`
        : '—',
      areaNombre: area ? area.nombre : '—',
      equipoDescripcion: descripcionEquipo(equipo),
      activa: !asignacion.fechaDevolucion,
    });
  }

  function enrichMantenimiento(mantenimiento) {
    const equipo = db.equipos.find((e) => e.codigo === mantenimiento.equipoCodigo) || null;
    const usuario = db.usuarios.find((u) => u.username === mantenimiento.tecnico) || null;
    return Object.assign({}, TI.utils.clone(mantenimiento), {
      equipoDescripcion: descripcionEquipo(equipo),
      tecnicoNombre: usuario ? usuario.nombre : mantenimiento.tecnico,
    });
  }

  function enrichEmpleado(empleado) {
    const area = areaDe(empleado);
    return Object.assign({}, TI.utils.clone(empleado), {
      nombreCompleto: nombreEmpleado(empleado),
      areaNombre: area ? area.nombre : '—',
    });
  }

  function assertEquipoDisponible(equipo) {
    if (equipo.estado !== 'Operativo') {
      fail(`El equipo ${equipo.codigo} está "${equipo.estado}" y no se puede asignar.`);
    }
    if (asignacionActiva(equipo.codigo)) {
      fail(`El equipo ${equipo.codigo} ya tiene una asignación activa.`);
    }
  }

  function usuarioActual() {
    try {
      return (TI.auth && TI.auth.get() && TI.auth.get().username) || 'demo';
    } catch (_err) {
      return 'demo';
    }
  }

  const data = {
    mode: 'demo',
    storageKey: STORAGE_KEY,

    // ---------- Catálogos ----------
    async listEquipos() {
      return TI.utils.clone(db.equipos).sort((a, b) => a.codigo.localeCompare(b.codigo));
    },

    async getEquipo(codigo) {
      return TI.utils.clone(findEquipo(codigo));
    },

    async listEmpleados() {
      return db.empleados
        .filter((e) => e.activo)
        .map(enrichEmpleado)
        .sort((a, b) => a.nombreCompleto.localeCompare(b.nombreCompleto));
    },

    async listAreas() {
      return TI.utils.clone(db.areas);
    },

    async listTecnicos() {
      return db.usuarios
        .filter((u) => u.rol === 'tecnico' && u.activo)
        .map((u) => ({ username: u.username, nombre: u.nombre, rol: u.rol }))
        .sort((a, b) => a.nombre.localeCompare(b.nombre));
    },

    // ---------- Equipos ----------
    async createEquipo(payload) {
      const codigo = TI.utils.normalizeCode(payload.codigo);
      if (!codigo) fail('El código de identificación es obligatorio.');
      if (db.equipos.some((e) => e.codigo === codigo)) {
        fail(`Ya existe un equipo con el código ${codigo}.`);
      }

      const tipo = requireText(payload.tipo, 'tipo');
      const marca = requireText(payload.marca, 'marca');
      const modelo = requireText(payload.modelo, 'modelo');
      const serie = requireText(payload.serie, 'número de serie');
      const fechaAdquisicion = requireDate(payload.fechaAdquisicion, 'adquisición');
      assertNotFuture(fechaAdquisicion, 'adquisición');
      const estado = requireText(payload.estado, 'estado');
      if (!ESTADOS.includes(estado)) fail('El estado del equipo no es válido.');

      const equipo = {
        codigo,
        tipo,
        marca,
        modelo,
        serie,
        fechaAdquisicion,
        estado,
        ubicacion: String(payload.ubicacion ?? '').trim(),
        observaciones: String(payload.observaciones ?? '').trim(),
        creadoEn: new Date().toISOString(),
        actualizadoEn: new Date().toISOString(),
      };

      db.equipos.push(equipo);
      save();
      return TI.utils.clone(equipo);
    },

    async updateEquipo(codigo, payload) {
      const equipo = findEquipo(codigo);
      const tipo = requireText(payload.tipo, 'tipo');
      const marca = requireText(payload.marca, 'marca');
      const modelo = requireText(payload.modelo, 'modelo');
      const serie = requireText(payload.serie, 'número de serie');
      const fechaAdquisicion = requireDate(payload.fechaAdquisicion, 'adquisición');
      assertNotFuture(fechaAdquisicion, 'adquisición');
      const estado = requireText(payload.estado, 'estado');
      if (!ESTADOS.includes(estado)) fail('El estado del equipo no es válido.');
      if (estado === 'Dado de baja' && asignacionActiva(equipo.codigo)) {
        fail('No se puede dar de baja un equipo con asignación activa. Registre primero la devolución.');
      }

      Object.assign(equipo, {
        tipo,
        marca,
        modelo,
        serie,
        fechaAdquisicion,
        estado,
        ubicacion: String(payload.ubicacion ?? '').trim(),
        observaciones: String(payload.observaciones ?? '').trim(),
        actualizadoEn: new Date().toISOString(),
      });
      save();
      return TI.utils.clone(equipo);
    },

    // ---------- Asignaciones ----------
    async listAsignaciones() {
      return db.asignaciones
        .map(enrichAsignacion)
        .sort((a, b) => b.fechaEntrega.localeCompare(a.fechaEntrega) || b.id - a.id);
    },

    async getAsignacion(id) {
      const asignacion = db.asignaciones.find((a) => a.id === Number(id));
      if (!asignacion) fail('La asignación no existe.');
      return enrichAsignacion(asignacion);
    },

    async equiposDisponibles() {
      return db.equipos
        .filter((e) => e.estado === 'Operativo' && !asignacionActiva(e.codigo))
        .map((e) => Object.assign(TI.utils.clone(e), { descripcion: descripcionEquipo(e) }))
        .sort((a, b) => a.codigo.localeCompare(b.codigo));
    },

    async createAsignacion(payload) {
      const equipo = findEquipo(payload.equipoCodigo);
      assertEquipoDisponible(equipo);
      const empleado = findEmpleado(payload.empleadoId);
      const fechaEntrega = requireDate(payload.fechaEntrega, 'entrega');
      assertNotFuture(fechaEntrega, 'entrega');
      const fechaPrevista = payload.fechaPrevista
        ? requireDate(payload.fechaPrevista, 'devolución prevista')
        : '';
      if (fechaPrevista && fechaPrevista < fechaEntrega) {
        fail('La devolución prevista no puede ser anterior a la fecha de entrega.');
      }

      const asignacion = {
        id: nextId(db.asignaciones),
        equipoCodigo: equipo.codigo,
        empleadoId: empleado.id,
        fechaEntrega,
        fechaPrevista,
        fechaDevolucion: '',
        obsEntrega: String(payload.obsEntrega ?? '').trim(),
        obsDevolucion: '',
        registradoPor: usuarioActual(),
        creadoEn: new Date().toISOString(),
      };

      db.asignaciones.push(asignacion);
      save();
      return enrichAsignacion(asignacion);
    },

    async devolverAsignacion(id, payload) {
      const asignacion = db.asignaciones.find((a) => a.id === Number(id));
      if (!asignacion) fail('La asignación no existe.');
      if (asignacion.fechaDevolucion) fail('Esta asignación ya fue devuelta.');
      const fechaDevolucion = requireDate(payload.fechaDevolucion, 'devolución');
      assertNotFuture(fechaDevolucion, 'devolución');
      if (fechaDevolucion < asignacion.fechaEntrega) {
        fail('La fecha de devolución no puede ser anterior a la fecha de entrega.');
      }

      asignacion.fechaDevolucion = fechaDevolucion;
      asignacion.obsDevolucion = String(payload.obsDevolucion ?? '').trim();
      asignacion.devueltoPor = usuarioActual();
      asignacion.actualizadoEn = new Date().toISOString();
      save();
      return enrichAsignacion(asignacion);
    },

    // ---------- Mantenimientos ----------
    async listMantenimientos() {
      return db.mantenimientos
        .map(enrichMantenimiento)
        .sort((a, b) => b.fecha.localeCompare(a.fecha) || b.id - a.id);
    },

    async getMantenimiento(id) {
      const mantenimiento = db.mantenimientos.find((m) => m.id === Number(id));
      if (!mantenimiento) fail('La intervención no existe.');
      return enrichMantenimiento(mantenimiento);
    },

    async createMantenimiento(payload) {
      const equipo = findEquipo(payload.equipoCodigo);
      if (equipo.estado === 'Dado de baja') {
        fail(`El equipo ${equipo.codigo} está dado de baja; no admite nuevas intervenciones.`);
      }

      const tecnico = findUsuario(payload.tecnico);
      if (tecnico.rol !== 'tecnico') fail('El responsable debe ser un usuario con rol técnico.');
      const fecha = requireDate(payload.fecha, 'mantenimiento');
      assertNotFuture(fecha, 'mantenimiento');
      const tipo = requireText(payload.tipo, 'tipo');
      if (!TIPOS_MANTENIMIENTO.includes(tipo)) fail('El tipo de intervención no es válido.');
      const descripcion = requireText(payload.descripcion, 'descripción');
      const resultado = requireText(payload.resultado, 'resultado');
      if (!ESTADOS.includes(resultado)) fail('El resultado de la intervención no es válido.');
      if (resultado === 'Dado de baja' && asignacionActiva(equipo.codigo)) {
        fail('No se puede dar de baja un equipo con asignación activa. Registre primero la devolución.');
      }

      const estadoAnterior = equipo.estado;
      const mantenimiento = {
        id: nextId(db.mantenimientos),
        equipoCodigo: equipo.codigo,
        tecnico: tecnico.username,
        fecha,
        tipo,
        descripcion,
        observaciones: String(payload.observaciones ?? '').trim(),
        resultado,
        estadoAnterior,
        estadoNuevo: resultado,
        registradoPor: usuarioActual(),
        creadoEn: new Date().toISOString(),
      };

      equipo.estado = resultado;
      equipo.actualizadoEn = new Date().toISOString();
      db.mantenimientos.push(mantenimiento);
      save();
      return enrichMantenimiento(mantenimiento);
    },

    // ---------- Ficha completa ----------
    async getFichaEquipo(codigo) {
      const equipo = findEquipo(codigo);
      const activa = asignacionActiva(equipo.codigo);
      const historial = db.mantenimientos
        .filter((m) => m.equipoCodigo === equipo.codigo)
        .map(enrichMantenimiento)
        .sort((a, b) => b.fecha.localeCompare(a.fecha) || b.id - a.id);
      return {
        equipo: TI.utils.clone(equipo),
        asignacionActiva: activa ? enrichAsignacion(activa) : null,
        historial,
      };
    },

    // ---------- Estadísticas ----------
    async stats() {
      const activas = db.asignaciones.filter((a) => !a.fechaDevolucion);
      const disponibles = db.equipos.filter(
        (e) => e.estado === 'Operativo' && !asignacionActiva(e.codigo)
      );
      return {
        equipos: {
          total: db.equipos.length,
          operativos: db.equipos.filter((e) => e.estado === 'Operativo').length,
          reparacion: db.equipos.filter((e) => e.estado === 'En reparación').length,
          baja: db.equipos.filter((e) => e.estado === 'Dado de baja').length,
        },
        asignaciones: {
          disponibles: disponibles.length,
          asignados: new Set(activas.map((a) => a.equipoCodigo)).size,
          activas: activas.length,
          devueltas: db.asignaciones.length - activas.length,
        },
        mantenimientos: {
          total: db.mantenimientos.length,
          revisiones: db.mantenimientos.filter((m) => m.tipo === 'Revisión').length,
          reparaciones: db.mantenimientos.filter((m) => m.tipo === 'Reparación').length,
          operativos: db.mantenimientos.filter((m) => m.resultado === 'Operativo').length,
        },
      };
    },

    // ---------- Utilidades de presentación ----------
    nombreEmpleado(id) {
      const empleado = db.empleados.find((e) => e.id === Number(id));
      return nombreEmpleado(empleado);
    },

    detalleEmpleado(id) {
      const empleado = db.empleados.find((e) => e.id === Number(id));
      if (!empleado) return '—';
      const area = areaDe(empleado);
      return `${nombreEmpleado(empleado)} · ${empleado.cargo} (${area ? area.nombre : 'Sin área'})`;
    },

    nombreUsuario(username) {
      const usuario = db.usuarios.find((u) => u.username === username);
      return usuario ? usuario.nombre : username || '—';
    },

    descripcionEquipo(codigo) {
      const equipo = db.equipos.find((e) => e.codigo === TI.utils.normalizeCode(codigo));
      return descripcionEquipo(equipo);
    },

    /** Reinicia los datos de demostración (útil antes de una exposición). */
    async reset() {
      db = seedData();
      save();
      return true;
    },
  };

  TI.data = data;
})(window);
