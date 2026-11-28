# Plan de implementación: facultades y visibilidad de equipos

**Fecha:** 27/11/2026

**Actualización:** 28/11/2026

**Estado:** diseño vigente implementado; pendientes la clasificación de datos reales, la verificación post-refactor y el despliegue.

## 1. Objetivo y estado vigente

La facultad es un ámbito de acceso y clasificación, no un rol adicional. El diseño vigente establece:

1. Cada equipo nuevo tiene una `Facultad` directa. La ubicación física permanece en `Equipo.ubicacion`.
2. Un técnico cubre una o varias facultades mediante `Usuario.facultades`.
3. Un solicitante tiene una facultad directa en `Usuario.facultad` y lee el inventario de ese ámbito.
4. El administrador conserva acceso global y consulta totales por facultad y estado.
5. Una asignación nueva vincula el equipo con `Asignacion.responsable`, una FK directa a un `Usuario` activo con rol `SOLICITANTE`.
6. Equipo y responsable deben pertenecer a la misma facultad activa; el equipo debe estar operativo y sin otra asignación activa.
7. “Mis equipos” devuelve las asignaciones activas donde `responsable == request.user`.
8. Las solicitudes de soporte se crean sobre equipos operativos o en reparación de la facultad del solicitante, sin exigir asignación personal.

La autorización por facultad se aplica en el backend. Los filtros de la interfaz nunca amplían el queryset autorizado.

## 2. Modelo de datos vigente

| Modelo | Campos y relaciones relevantes | Regla |
|---|---|---|
| `Facultad` | `nombre`, `codigo`, `activo` | Código automático, único y estable; no se elimina, se desactiva. |
| `Equipo` | `facultad`, `ubicacion`, `estado` | Facultad obligatoria para nuevas altas; los heredados sin clasificar solo los ve el administrador. |
| `Usuario` | `facultad`, `facultades`, `rol`, `is_active` | `facultad` para `SOLICITANTE`; `facultades` para `TECNICO`; administrador sin coberturas. |
| `Asignacion` | `equipo`, `responsable`, `responsable_nombre` | Una FK nullable a `Usuario`; el nombre histórico se conserva. |
| `SolicitudMantenimiento` | `equipo`, `solicitante`, `tecnico_asignado`, `mantenimiento` | Se crea por facultad y queda pendiente sin técnico ni mantenimiento. |

No existen `Area`, `Empleado`, `Usuario.empleado` ni `Asignacion.empleado`.

### 2.1 Responsable y nombre histórico

- `responsable` usa `on_delete=models.PROTECT`, `null=True` y `blank=True`.
- `responsable_nombre` guarda el nombre completo al crear la asignación y no se actualiza al cambiar la cuenta.
- Las nuevas asignaciones exigen `responsableId`; no se acepta un responsable nulo.
- La migración de datos enlazó `empleado.usuario` cuando existía. Si no existía, dejó `responsable=NULL` y conservó el nombre en `responsable_nombre`.
- La API expone `responsableId`, `responsableNombre`, `responsableUsername` y `responsableDetalle`. El último campo es una cadena y puede indicar “Sin cuenta”.
- Una restricción única parcial impide más de una asignación activa por equipo.

### 2.2 Facultades inactivas y registros heredados

- Una facultad inactiva no se ofrece para nuevas altas, coberturas ni asignaciones.
- Una facultad inactiva ya guardada se conserva al editar otros datos y sigue siendo visible en el historial.
- Los equipos heredados sin facultad permanecen visibles solo para el administrador hasta su clasificación.
- No se infiere facultad desde `ubicacion`, áreas antiguas ni asignaciones históricas.

## 3. Matriz de acceso vigente

| Recurso o acción | Administrador | Técnico | Solicitante |
|---|---|---|---|
| Facultades | Alta, edición y desactivación | Solo lectura de sus coberturas | Solo lectura de su facultad |
| Inventario | Todos los equipos | Solo sus facultades | Solo su facultad, en lectura |
| Equipos disponibles | Sí | No | No |
| Escáner | Cualquier equipo dentro del sistema | Solo sus facultades | Solo su facultad |
| Asignaciones y devoluciones | Sí | No | No |
| Mis equipos | Asignaciones activas propias | Asignaciones activas propias | Asignaciones activas propias |
| Solicitudes | Todas | Asignadas o pendientes de sus facultades | Propias |
| Crear solicitud | Sí, dentro de su alcance | No | Equipos no dados de baja de su facultad |
| Mantenimientos | Todos | Propios o registrados por él | No |
| Registrar mantenimiento | Para técnico que cubre la facultad | Para sí mismo en equipos de sus facultades | No |
| Estadísticas | Globales y resumen por facultad | Inventario y actividad de sus facultades | Inventario de su facultad y actividad propia |
| Usuarios y auditoría | Sí | No | No |

Un técnico puede seguir consultando una solicitud que ya le fue asignada o sus mantenimientos aunque pierda la cobertura. No puede por ello escanear nuevos equipos, tomar nuevas solicitudes ni registrar mantenimientos de una facultad que ya no cubre.

## 4. API y filtros vigentes

- `GET /api/facultades/`: alcance por rol; filtros `search` por nombre y `activo`.
- `GET /api/tecnicos/`: solo administrador; filtros `search` y `facultad` por cobertura.
- `GET /api/equipos/`: filtros `search`, `estado`, `tipo` y `facultad`.
- `GET /api/asignaciones/`: solo administrador; filtros `search`, `estado` y `facultad`.
- `GET /api/mis-equipos/`: filtro `responsable=request.user` y `search`.
- `GET /api/solicitudes/`: filtros `search`, `estado`, `prioridad`, `tecnico` y `facultad`.
- `GET /api/usuarios/?rol=SOLICITANTE`: fuente del selector de responsables; la interfaz excluye cuentas inactivas, sin facultad o con facultad inactiva.
- No existen `/api/areas/` ni `/api/empleados/`.
- El login acepta usuario o correo y no incluye `empleadoId`.

El detalle o escáner de un recurso fuera del alcance devuelve `404`. Las escrituras no autorizadas devuelven `403` y las validaciones de negocio, `400`; una colisión de asignación activa puede devolver `409`.

## 5. Migraciones y evolución

Secuencia aplicable al esquema actual:

1. `inventario.0002_facultad_empleado_facultad_equipo_facultad`: migración histórica que introdujo facultades en el diseño anterior.
2. `inventario.0003_facultad_codigo`: código automático de facultad.
3. `usuarios.0004_usuario_facultades` y `usuarios.0005_usuario_facultad`: coberturas y facultad directa.
4. `asignaciones.0003_remove_asignacion_empleado_asignacion_responsable_and_more`: responsable directo e histórico.
5. `usuarios.0006_remove_usuario_empleado`: eliminación del vínculo laboral.
6. `inventario.0004_remove_empleado_area_remove_empleado_facultad_and_more`: eliminación de `Empleado` y `Area`.

Las migraciones son la fuente de verdad del esquema. Los archivos `ticontrol/database/schema.sql` y `seed.sql` comprometidos son dumps históricos anteriores al refactor y no deben restaurarse ni usarse como esquema actual. Su regeneración queda pendiente hasta disponer de PostgreSQL aislado.

## 6. Trabajo pendiente

- [ ] Respaldar y clasificar la base real; el diagnóstico histórico del 27/11/2026 encontró 31 equipos y 5 empleados sin facultad, por lo que requiere revisión con el esquema actual.
- [ ] Crear las facultades reales y asignar coberturas a los técnicos.
- [ ] Revisar cuentas `SOLICITANTE` activas y su facultad directa.
- [ ] Revisar asignaciones migradas con `responsable=NULL` y conservar su nombre histórico.
- [ ] Regenerar `schema.sql` y `seed.sql` desde un PostgreSQL aislado.
- [ ] Ejecutar y registrar la suite Django, OpenAPI y E2E post-refactor; no reutilizar totales históricos.
- [ ] Aplicar migraciones en staging, regenerar capturas y desplegar.

No se debe ejecutar `seed_demo --reset` sobre la base real.

## 7. Criterios de aceptación vigentes

1. Todo equipo nuevo tiene facultad activa.
2. Técnico y solicitante no amplían su alcance mediante filtros o URLs.
3. Un técnico puede cubrir varias facultades.
4. Toda asignación nueva tiene un solicitante activo de la misma facultad activa que el equipo.
5. Una asignación histórica sin cuenta conserva `responsable=NULL` y `responsable_nombre`.
6. “Mis equipos” contiene únicamente asignaciones activas propias.
7. Un solicitante puede reportar equipos de su facultad sin tenerlos asignados.
8. No se permite reportar equipos dados de baja ni de otra facultad.
9. El trabajo se asigna solo a técnicos que cubren la facultad, salvo la consulta del trabajo ya asignado.
10. La documentación y los artefactos SQL no presentan áreas o empleados como diseño vigente.

## 8. Contexto histórico — diseño anterior

Esta sección es histórica y no describe requisitos pendientes.

La implementación inicial de facultades convivió con `Area` y `Empleado`. En ese diseño, `Empleado.facultad` clasificaba al receptor, `Usuario.empleado` era un vínculo opcional y `Asignacion.empleado` apuntaba a la ficha laboral. La facultad del equipo era directa, pero una asignación validaba la facultad del empleado. El solicitante podía crear una cuenta sin empleado, pero “Mis equipos” y las primeras solicitudes dependían de esa relación.

El refactor posterior eliminó ambos modelos y el vínculo laboral. La facultad del solicitante pasó a vivir exclusivamente en su cuenta y la custodia pasó a apuntar directamente a `Usuario`. Las migraciones conservaron los nombres históricos cuando no fue posible enlazar una cuenta. Por ello, las referencias a áreas, empleados o `empleadoId` que aparezcan en este plan deben interpretarse únicamente como evolución, nunca como diseño actual.

Fuera del alcance continúan: un rol “Facultad”, equipos compartidos entre varias facultades, inferencia de facultades desde ubicaciones y notificaciones automáticas.
