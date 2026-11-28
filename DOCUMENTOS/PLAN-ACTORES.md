# Plan de Implementación de Actores y Permisos — Control TI (UNP)

**Actualización:** 28/11/2026

**Estado:** fases funcionales implementadas; falta verificación post-refactor y despliegue.

> **Documentos relacionados:** [`ACTORES-Y-ACTIVIDADES.md`](ACTORES-Y-ACTIVIDADES.md) y [`CONTRATO-API.md`](CONTRATO-API.md).

## 1. Invariantes

1. **Seguridad en el servidor:** permisos y alcance se aplican en DRF; la interfaz solo refleja decisiones del backend.
2. **Sin ampliación de alcance:** un filtro, deep link o identificador manipulado no concede acceso a otra facultad.
3. **Contrato único:** web y Flutter consumen `CONTRATO-API.md`; un cambio incompatible se actualiza en ambos clientes y sus pruebas.
4. **Responsable directo:** una asignación apunta a un `Usuario` `SOLICITANTE`, no a una ficha laboral.
5. **Historial conservado:** una asignación antigua sin cuenta mantiene `responsable=NULL` y `responsable_nombre`.
6. **Migraciones como fuente de verdad:** no se restauran dumps históricos como esquema actual.

## 2. Estado de las fases

| Fase | Estado | Resultado vigente |
|---|---|---|
| A. Huecos de administrador y técnico | Implementada | Mantenimientos propios o registrados por el técnico y baja definitiva reservada al administrador. |
| B. Backend del solicitante | Implementada y refactorizada | Rol, facultad directa, solicitudes, mis equipos y permisos por facultad. |
| C. Web y Flutter | Implementada | Pantalla única de tres roles y cliente Flutter conectado al contrato. |
| D. Auditoría | Implementada como sección admin | No existe un rol `AUDITOR` independiente. |

Los conteos de pruebas de fases anteriores son evidencia histórica. Antes de desplegar se debe ejecutar y registrar la suite actual.

## 3. Fase A — Administrador y técnico

### A.1 Mantenimientos visibles

El técnico consulta intervenciones donde:

```python
Q(tecnico=request.user) | Q(registrado_por=request.user)
```

La regla se aplica en listado, detalle y estadísticas. Un administrador puede registrar para un técnico; un técnico no ve intervenciones ajenas.

### A.2 Baja definitiva

Un técnico no puede confirmar `DADO_DE_BAJA` mediante un mantenimiento. Puede dejar el equipo en reparación y documentar la recomendación; la confirmación corresponde al administrador.

### A.3 Catálogos

El catálogo administrativo vigente es `Facultad`. No se completan endpoints de áreas o empleados porque esos modelos y recursos fueron eliminados.

## 4. Fase B — Solicitante y responsable directo

### B.1 Cuenta de usuario

`Usuario.Rol` contiene `ADMIN`, `TECNICO` y `SOLICITANTE`.

- `SOLICITANTE` exige `facultadId` activa al crearse.
- `TECNICO` exige al menos una facultad en `facultadesIds`.
- `ADMIN` no conserva facultad directa ni coberturas de técnico.
- No existe `Usuario.empleado` ni `empleadoId` en el contrato.
- Una facultad inactiva ya asignada se conserva si no se modifica.
- No se puede desactivar la propia cuenta ni cambiar el propio rol.

### B.2 Asignaciones

- `Asignacion.responsable` es FK directa a `Usuario`, con `PROTECT` y nullable solo para historial.
- Una nueva asignación exige equipo operativo, responsable activo `SOLICITANTE`, misma facultad activa y ausencia de otra asignación activa.
- `responsable_nombre` se copia al crear y permanece como evidencia histórica.
- La migración enlazó la cuenta del empleado cuando existía; en caso contrario conservó solo el nombre.
- La API usa `responsableId`, `responsableNombre`, `responsableUsername` y `responsableDetalle`.

### B.3 Solicitudes

`SolicitudMantenimiento` se crea sobre un equipo de la facultad directa del solicitante:

- El equipo no puede estar `DADO_DE_BAJA`.
- No se exige una asignación activa ni disponibilidad.
- Se fuerza `PENDIENTE`, sin técnico y sin mantenimiento.
- La facultad se revalida en la transacción de creación.
- El técnico ve solicitudes asignadas o pendientes de sus coberturas.
- El administrador asigna solo técnicos que cubren la facultad.

### B.4 Lectura, escáner y estadísticas

- El solicitante lee equipos de su facultad; no ve equipos de otra facultad ni equipos sin clasificar.
- “Mis equipos” filtra por `responsable=request.user`.
- El escáner devuelve `404` fuera del alcance.
- Las estadísticas del solicitante incluyen inventario de su facultad, equipos asignados y solicitudes propias.
- Las estadísticas administrativas exponen `responsables`, no áreas.

## 5. Fase C — Web y Flutter

- La pantalla única muestra secciones según `ADMIN`, `TECNICO` o `SOLICITANTE`.
- El formulario de asignaciones carga `TI.data.listSolicitantes()` y filtra cuentas activas con facultad activa.
- El formulario de solicitudes usa el inventario visible y excluye equipos dados de baja.
- El login no solicita empleado ni envía `empleadoId`.
- Flutter usa JWT y debe interpretar los mismos códigos de rol, campos de responsable y alcance por facultad.
- El router móvil no debe mostrar Asignaciones ni Usuarios a técnicos y solicitantes; el backend sigue siendo la autoridad.

## 6. Fase D — Auditoría

`GET /api/auditoria/` y su sección web son exclusivos del administrador. Un rol auditor independiente queda como posible trabajo futuro y requeriría nuevos permisos y pruebas.

## 7. Verificación actual requerida

Ejecutar en un entorno aislado, sin cargar datos demo en la base real:

```powershell
# Desde ticontrol/
python manage.py makemigrations --check --dry-run
python manage.py test

# Validación del esquema
python manage.py spectacular --file schema.yml --validate

# Desde la raíz del repositorio
npm run test:e2e
```

Comprobar al menos:

- `401` sin credenciales y `403` para escrituras no autorizadas.
- `404` en detalle o escáner fuera del alcance.
- Asignación válida solo con solicitante activo de la misma facultad.
- Nombre histórico conservado y `responsableId: null` en migrados sin cuenta.
- “Mis equipos” limitado a `responsable=request.user`.
- Solicitud de equipos no asignados dentro de la facultad.
- Rechazo de solicitud de otra facultad o equipo dado de baja.
- JWT, paginación y filtros opt-in.
- Ausencia de `/api/areas/` y `/api/empleados/`.

## 8. Contexto histórico — plan anterior

Esta sección es histórica y no contiene trabajo pendiente.

El plan original proponía:

- Completar `GET/PATCH/PUT` para áreas y empleados.
- Vincular `Usuario` con `Empleado` mediante `OneToOneField`.
- Exigir esa ficha para crear solicitudes.
- Filtrar “Mis equipos” por `asignacion.empleado == usuario.empleado`.
- Mostrar un selector opcional de empleado en el formulario de usuarios.

Esas tareas quedaron canceladas por el refactor. La implementación vigente eliminó las fichas laborales y los catálogos, trasladó la facultad a la cuenta del solicitante y apuntó las asignaciones directamente a `Usuario`. Las migraciones de eliminación forman parte del historial del proyecto, pero no debe reintroducirse ninguno de esos campos o endpoints.
