# Plan de implementación: facultades y visibilidad de equipos

**Fecha:** 27/11/2026

**Estado:** Propuesto; todavía no implementado.

**Proyecto:** Sistema de Control TI — EScam-UNP.

## 1. Objetivo

Incorporar el concepto de **facultad** para que:

1. Cada equipo pertenezca a una facultad.
2. Un técnico pueda atender una o varias facultades y filtrar su inventario por facultad.
3. El técnico solamente consulte el inventario y el escáner de las facultades que tiene asignadas.
4. El administrador conserve acceso global y consulte un registro por facultad con totales y estados de los equipos.
5. El solicitante consulte en modo lectura todos los equipos de su facultad.
6. El solicitante conserve “Mis equipos” como el subconjunto de equipos actualmente asignados a su persona.

La visibilidad debe aplicarse en el **backend**, no solamente mediante filtros visuales en el navegador.

## 2. Quién añade actualmente a los empleados asociados

Actualmente los empleados asociados los registra un **administrador**:

- En la interfaz web del panel no existe un formulario de alta de empleados.
- Pueden crearse desde el **admin de Django**, en el modelo `Empleado`.
- También existe el endpoint `POST /api/empleados/`, pero está protegido para administradores.
- Un técnico o solicitante no puede crear empleados.

Evidencia actual:

- `ticontrol/apps/api/views.py:275-299`: creación de empleados con permiso `EsAdministrador`.
- `ticontrol/apps/api/views.py:322-338`: edición de empleados con permiso `EsAdministrador`.
- `ticontrol/apps/inventario/admin.py:14-20`: gestión de empleados en el admin de Django.
- `ticontrol/static/js/usuarios.js:42-52`: el panel solamente carga empleados para seleccionarlos; no los crea.

La creación de empleados desde una pantalla web propia queda fuera de este plan.

## 3. Situación actual

- `Area` es la única dimensión organizativa y está relacionada con `Empleado`.
- `Equipo` no tiene área ni facultad.
- La facultad de un equipo asignado no se puede determinar de forma directa: solamente se podría intentar derivar por `Equipo → Asignacion → Empleado → Area`.
- Un equipo sin asignación activa no tendría área derivable.
- El técnico actualmente ve **todos** los equipos en inventario y escáner.
- El técnico no tiene facultades asignadas ni una relación muchos-a-muchos con ellas.
- Las solicitudes pendientes son visibles para todos los técnicos.
- Las estadísticas de inventario del técnico son globales.

Archivos principales afectados:

- `ticontrol/apps/inventario/models.py`
- `ticontrol/apps/usuarios/models.py`
- `ticontrol/apps/api/serializers.py`
- `ticontrol/apps/api/views.py`
- `ticontrol/apps/api/listados.py`
- `ticontrol/apps/api/urls.py`
- `ticontrol/static/js/`
- `ticontrol/templates/panel.html`
- `ticontrol/apps/core/management/commands/seed_demo.py`
- `ticontrol/apps/api/tests.py`
- `tests/e2e/ticontrol.spec.cjs`

## 4. Decisiones de diseño

### 4.1 No se creará un rol llamado “Facultad”

En esta primera versión, la facultad será un **ámbito de acceso**, no un nuevo tipo de usuario.

- El administrador asigna técnicos a facultades.
- Cada técnico ve y filtra el inventario de sus facultades.
- El solicitante ve en modo lectura el inventario completo de su facultad.
- La sección “Mis equipos” sigue mostrando solamente las asignaciones activas del solicitante.
- La facultad del solicitante se obtiene del empleado asociado a su cuenta.

Si en el futuro se necesita una cuenta de “visor de facultad” con permisos distintos a los de un solicitante, deberá diseñarse como un rol adicional. No forma parte de este plan.

### 4.2 La facultad del equipo será directa

Cada equipo tendrá un campo `facultad`. No se inferirá desde el empleado asignado ni desde el texto libre de `ubicacion`.

Razones:

- Los equipos pueden estar sin asignar.
- El empleado responsable puede cambiar sin que cambie la facultad propietaria.
- La ubicación es texto libre y no es confiable para seguridad.
- La facultad debe seguir siendo conocida aunque no exista una asignación activa.

La facultad representará la **facultad propietaria o responsable del equipo**. Una asignación no cambiará automáticamente esa facultad.

### 4.3 Un técnico tendrá una o varias facultades

Se utilizará una relación muchos-a-muchos entre `Usuario` y `Facultad`.

- Un técnico puede cubrir una facultad.
- Un técnico también puede cubrir varias facultades.
- La relación solamente tendrá sentido para usuarios con rol `TECNICO`.
- Al cambiar un usuario a `ADMIN` o `SOLICITANTE`, se eliminarán sus coberturas de técnico.
- El técnico podrá seleccionar una de sus facultades o consultar “Todas las mías” en el filtro de inventario.

### 4.4 El solicitante tendrá una facultad mediante su empleado

Se agregará una facultad al registro `Empleado`.

- La facultad del solicitante será `Usuario.empleado.facultad`.
- El solicitante podrá listar, consultar y escanear equipos de esa facultad en modo lectura.
- No podrá crear, editar, asignar, devolver ni registrar mantenimientos.
- La sección “Mis equipos” continuará limitada a sus asignaciones activas.
- La creación de solicitudes seguirá limitada a los equipos que tenga asignados actualmente.
- Si el empleado no tiene facultad, el solicitante no verá inventario hasta que el administrador complete ese dato.

### 4.5 Registro administrativo por facultad y estado

El administrador tendrá un resumen obligatorio con:

- Total de equipos por facultad.
- Equipos operativos.
- Equipos en reparación, mostrados como **En mantenimiento**.
- Equipos dados de baja.
- Equipos disponibles, si se desea completar el indicador.

Desde cada facultad se podrá abrir el listado de equipos correspondiente y combinar los filtros `facultad` y `estado` para ver cuáles están operativos o en mantenimiento.

### 4.6 Equipos sin facultad

Para no perder datos durante la migración:

- El campo `facultad` se agregará inicialmente como nullable.
- Los equipos existentes sin clasificar quedarán como “Sin facultad”.
- Solamente el administrador podrá ver esos equipos.
- No serán incluidos en el alcance de ningún técnico.
- Los equipos nuevos deberán tener facultad obligatoriamente.
- El administrador deberá clasificar los equipos existentes antes de activar las restricciones.

No se adivinará la facultad a partir de la ubicación, el área o la asignación actual.

## 5. Modelo de datos propuesto

### 5.1 Nuevo modelo `Facultad`

Ubicación sugerida: `ticontrol/apps/inventario/models.py`.

| Campo | Tipo | Regla |
|---|---|---|
| `id` | PK | Automático |
| `nombre` | `CharField` | Obligatorio, único, sin distinguir mayúsculas |
| `activo` | `BooleanField` | Por defecto `True` |
| `creado_en` | DateTime | Heredado de `TimeStampedModel` |
| `actualizado_en` | DateTime | Heredado de `TimeStampedModel` |

Comportamiento:

- No se eliminarán facultades con equipos o historial relacionado.
- Se utilizará `activo=False` para desactivarlas.
- Una facultad inactiva no aparecerá en selectores para nuevas asignaciones.
- Su historial y sus equipos existentes se conservarán.
- Los técnicos que ya la tengan asignada conservarán acceso a esos equipos hasta que el administrador quite la cobertura.

### 5.2 Relación en `Equipo`

Agregar:

- `facultad`: `ForeignKey` a `Facultad`.
- `on_delete=models.PROTECT`.
- `null=True` y `blank=True` durante la transición.
- `related_name="equipos"`.
- Índice de base de datos para consultas por facultad.

Reglas de negocio:

- `POST /api/equipos/` exigirá facultad.
- `PATCH/PUT` no permitirá quitar la facultad de un equipo que ya la tenga.
- Solamente se podrán seleccionar facultades activas al crear o reasignar equipos.
- El serializador expondrá `facultadId` y `facultadNombre`.

### 5.3 Relación en `Usuario`

Agregar:

- `facultades`: `ManyToManyField` a `Facultad`.
- `blank=True` para permitir la transición de usuarios existentes.
- `related_name="tecnicos"`.

Validaciones:

- Un técnico nuevo debe tener al menos una facultad activa.
- Un técnico existente sin cobertura verá un inventario vacío hasta que el administrador le asigne facultades.
- Solamente usuarios `TECNICO` pueden tener coberturas.
- No se aceptarán facultades inexistentes o inactivas en una nueva asignación de cobertura.
- Un usuario inactivo no tendrá acceso, aunque conserve coberturas.

La restricción de rol se validará en serializer, admin y pruebas. La relación muchos-a-muchos por sí sola no garantiza en SQL que el usuario sea técnico.

### 5.4 Facultad del empleado

Agregar a `Empleado`:

- `facultad`: `ForeignKey` a `Facultad`.
- `on_delete=models.PROTECT`.
- `null=True` y `blank=True` durante la transición.
- `related_name="empleados"`.

Reglas:

- Los empleados nuevos deberán tener facultad.
- El serializador de empleado expondrá `facultadId` y `facultadNombre`.
- Un solicitante solamente podrá asociarse a un empleado que tenga facultad.
- Al asignar un equipo se validará que la facultad del equipo coincida con la facultad del empleado.
- La facultad del empleado se conserva aunque cambie su área.

La clasificación de empleados existentes se realizará desde el admin de Django o mediante la API administrativa, porque el panel todavía no tiene un CRUD web de empleados.

### 5.5 Relaciones que no se modificarán en esta primera versión

- `Empleado.area` se conserva.
- `Asignacion.equipo → Empleado` se conserva.
- No se agregará `Area.facultad` en esta primera etapa.
- No se agregará una relación múltiple entre equipos y facultades.

Si posteriormente existen equipos compartidos entre varias facultades, se deberá evaluar convertir `Equipo.facultad` en una relación muchos-a-muchos.

## 6. Matriz de acceso propuesta

| Recurso o acción | Administrador | Técnico | Solicitante |
|---|---|---|---|
| Crear, editar o desactivar facultades | Sí | No | No |
| Ver catálogo de facultades | Todas | Solo las propias | Su facultad |
| Ver inventario general | Todas las facultades | Solo sus facultades | Solo su facultad, en modo lectura |
| Crear o editar equipos | Sí | No | No |
| Consultar ficha de equipo | Sí | Solo sus facultades | Solo su facultad, en modo lectura |
| Escanear equipo | Cualquier equipo | Solo sus facultades | Solo su facultad, en modo lectura |
| Ver “Mis equipos” | No aplica | No aplica | Solo asignaciones activas propias |
| Crear solicitud de soporte | Sí | No | Solo sobre equipos propios asignados |
| Registrar mantenimiento | Cualquier equipo | Solo equipos de sus facultades y registrándose a sí mismo | No |
| Ver mantenimientos | Todos | Los suyos o registrados por él | No |
| Ver solicitudes | Todas | Las asignadas a él o pendientes de sus facultades | Las propias |
| Asignar técnico a solicitud | Sí, si cubre la facultad | Puede tomar una solicitud pendiente de sus facultades | No |
| Ver estadísticas | Globales y resumen por facultad | Inventario de sus facultades y actividad propia | Datos de su facultad y actividad propia |
| Gestionar usuarios | Sí | No | No |
| Ver auditoría | Sí | No | No |

### Excepción para trabajo ya asignado

Para no dejar trabajo abandonado si se retira una cobertura:

- Un técnico podrá seguir consultando una solicitud que ya le fue asignada.
- Podrá seguir consultando sus mantenimientos o los que registró.
- No podrá escanear el equipo, tomar nuevas solicitudes ni registrar nuevos mantenimientos de una facultad que ya no cubre.

El administrador deberá reasignar las solicitudes abiertas antes de retirar una cobertura cuando corresponda.

## 7. Trabajo de backend

### 7.1 Migraciones

Orden sugerido:

1. Crear `Facultad` en `inventario`.
2. Agregar `Equipo.facultad` como nullable.
3. Agregar `Empleado.facultad` como nullable.
4. Crear la relación muchos-a-muchos `Usuario.facultades` en `usuarios`, dependiendo de la migración de `Facultad`.
5. Verificar `makemigrations --check`.
6. Aplicar las migraciones en un entorno de prueba con una copia de la base real.

No se eliminarán campos ni se cambiarán datos existentes en la primera migración.

### 7.2 Nuevo endpoint de facultades

Rutas sugeridas:

- `GET /api/facultades/`
- `POST /api/facultades/`
- `GET /api/facultades/<id>/`
- `PATCH /api/facultades/<id>/`
- `PUT /api/facultades/<id>/`

Permisos:

- Administrador para listado, alta y edición.
- El administrador debe poder listar facultades activas e inactivas para gestionarlas.
- No se implementará `DELETE`; se usará desactivación.

Filtros:

- `search` por nombre.
- `activo=true/false`.

### 7.3 Serializadores

#### `FacultadSerializer`

Campos:

- `id`
- `nombre`
- `activo`

Validar nombre obligatorio y duplicado sin distinguir mayúsculas.

#### `EquipoSerializer`

Agregar:

- `facultadId`
- `facultadNombre`

Validar que la facultad exista y esté activa al crear o reasignar.

#### `EmpleadoSerializer`

Agregar:

- `facultadId`
- `facultadNombre`

Validar que la facultad exista y esté activa al crear o editar empleados.

#### `UsuarioAdminSerializer`

Agregar:

- `facultadesIds`: lista de IDs para escritura.
- `facultades`: lista de objetos o nombres para lectura.

Validar:

- Si el rol es `TECNICO`, debe indicar al menos una facultad al crear o editar.
- Si el rol es `SOLICITANTE`, el empleado asociado debe tener facultad.
- Si el rol no es `TECNICO`, la lista de coberturas debe quedar vacía.
- Las facultades deben existir y estar activas.

#### `UsuarioResumenSerializer` y `UsuarioResponseSerializer`

Incluir las facultades del técnico para que la interfaz pueda mostrarlas. La sesión del navegador no será la fuente de autorización.

### 7.4 Consultas con alcance por facultad

Crear una política central de consultas, por ejemplo `equipos_visibles_para(usuario)`, para evitar repetir reglas distintas en cada endpoint.

Reglas:

- Administrador: `Equipo.objects.all()`.
- Técnico: equipos cuya `facultad_id` pertenezca a `Usuario.facultades`.
- Solicitante: equipos cuya `facultad_id` sea la de `request.user.empleado.facultad`.
- Si el solicitante no tiene empleado o el empleado no tiene facultad, el inventario estará vacío.

Esta política debe usarse en:

- Listado de equipos, incluyendo acceso de solo lectura para solicitantes.
- Detalle de equipo.
- Escáner.
- Validación de equipos al registrar mantenimiento.
- Selección de equipos en formularios técnicos.
- Estadísticas de inventario.
- Actividad reciente que incluya equipos.

La sección “Mis equipos” mantendrá una consulta independiente por asignación activa. La creación de solicitudes también seguirá comprobando que el equipo esté asignado al solicitante; ver el inventario de su facultad no ampliará sus permisos para reportar cualquier equipo.

El permiso de lectura de `equipos_api` y `equipo_detalle_api` deberá ampliarse para incluir solicitantes, mientras que `POST`, `PATCH` y `PUT` continuarán reservados al administrador. El queryset aplicado será el que determine la facultad visible.

Para un equipo fuera de alcance, el endpoint de detalle o escáner debe responder `404`, evitando revelar su existencia. Las acciones de escritura no autorizadas responderán `403` o `400`, según corresponda.

### 7.5 Filtros de API

Agregar `facultad=<id>` a:

- `/api/equipos/`
- `/api/mantenimientos/`
- `/api/solicitudes/`
- `/api/asignaciones/` para el administrador.
- `/api/estadisticas/` si se usa filtrado por facultad.

El filtro siempre se combinará con el alcance del usuario. Nunca podrá ampliar lo que el backend ya autorizó.

Para `/api/tecnicos/`, agregar opcionalmente `facultad=<id>` para que el administrador encuentre técnicos disponibles para una facultad.

### 7.6 Solicitudes y mantenimiento

Validaciones necesarias:

- Una asignación solamente podrá realizarse si el equipo y el empleado pertenecen a la misma facultad.
- Un técnico solamente podrá registrar mantenimiento sobre equipos de sus facultades.
- El técnico seguirá obligado a registrarse a sí mismo.
- Un administrador no podrá asignar una solicitud a un técnico que no cubra la facultad del equipo.
- Un administrador no podrá registrar un mantenimiento para un técnico que no cubra la facultad del equipo, salvo que se defina una excepción administrativa.
- Un técnico solamente verá solicitudes pendientes de equipos de sus facultades.
- Un técnico no podrá tomar una solicitud pendiente de una facultad que no cubre.
- Las solicitudes ya asignadas a él seguirán siendo consultables.
- El mantenimiento vinculado a una solicitud deberá pertenecer al mismo equipo y respetar el alcance.

### 7.7 Registro y estadísticas por facultad

Implementar un endpoint administrativo, por ejemplo `GET /api/estadisticas/facultades/`, que devuelva por cada facultad:

- `facultadId`
- `facultadNombre`
- `total`
- `operativos`
- `enMantenimiento` para el estado interno `EN_REPARACION`
- `dadosDeBaja`
- `disponibles` o sin asignar, según los indicadores que se decidan conservar

El administrador tendrá una tabla o tarjetas con esos totales. Cada facultad enlazará al listado de equipos con `facultad=<id>`; el listado permitirá añadir `estado=OPERATIVO` o `estado=EN_REPARACION` para identificar cuáles están operativos o en mantenimiento.

Alcance de las demás estadísticas:

- Técnico: contar solamente equipos de sus facultades.
- Administrador: mantener totales globales y el resumen por facultad.
- Solicitante: mostrar cifras de su facultad y su actividad personal.

### 7.8 Perfil y auditoría

- Perfil del técnico: mostrar las facultades que atiende.
- Perfil del solicitante: mostrar la facultad obtenida de su empleado.
- Ficha y escáner: mostrar `facultadNombre`.
- Auditoría: exclusivamente administrador; agregar facultad a la información exportada cuando corresponda.

### 7.9 Optimización

- `select_related("facultad")` en equipos, asignaciones, solicitudes y mantenimientos.
- `prefetch_related("facultades")` al serializar técnicos.
- Índice en `Equipo.facultad`.
- Revisar que los filtros no generen consultas N+1.

## 8. Trabajo de interfaz

### 8.1 Nueva sección “Facultades” para administrador

Agregar en `panel.html` y `panel.js`:

- Sección `facultades`.
- Acceso solamente para administrador.
- Tabla con nombre, estado y acciones.
- Modal para crear y editar.
- Acción para desactivar en lugar de eliminar.
- Buscador por nombre.
- Habilitar la sección “Equipos” para solicitantes en modo lectura, con el inventario limitado a su facultad.

Archivo JavaScript sugerido: `ticontrol/static/js/facultades.js`.

### 8.2 Formulario de equipos

Agregar:

- Selector `eqFacultad`.
- Obligatorio para equipos nuevos.
- Cargado desde `/api/facultades/`.
- Solamente facultades activas.
- En edición, mostrar la facultad actual.

La tabla de equipos debe incluir una columna **Facultad**.

### 8.3 Filtro de equipos

Agregar un selector `eqFiltroFacultad`:

- Administrador: todas las facultades activas y opción “Todas”.
- Técnico: solamente sus facultades y opción “Todas las mías”.
- Solicitante: su facultad; no verá equipos de otras facultades.
- Debe enviar el filtro a la API o combinarse con datos ya acotados por el backend.
- No debe mostrar equipos que el backend no autorizó.
- Para solicitantes, las acciones de alta, edición, asignación e impresión de etiquetas quedarán ocultas o deshabilitadas.

### 8.4 Formulario de usuarios

Cuando el rol sea `Técnico`, mostrar un selector múltiple:

- “Facultades que atiende”.
- Mínimo una facultad.
- Cargado desde `/api/facultades/`.
- Solamente facultades activas.
- Debe conservar las selecciones al editar.

Cuando el rol sea `Solicitante`, conservar el selector de empleado asociado y mostrar su facultad en solo lectura. Si el empleado no tiene facultad, el formulario debe indicar que el administrador primero debe completarla en el registro del empleado.

Cuando el rol sea `Administrador`, no mostrar coberturas de técnico.

### 8.5 Mantenimiento, solicitudes y escáner

- Mostrar la facultad en las tablas y fichas.
- Técnico: cargar solamente equipos autorizados por la API.
- Administrador: filtrar técnicos según la facultad del equipo.
- Escáner: mostrar la facultad del equipo.
- Solicitudes: mostrar la facultad para facilitar la asignación.

### 8.6 Dashboard, registro por facultad y perfil

- Dashboard del técnico: métricas y filtro por sus facultades.
- Dashboard del administrador: panorama global y tabla obligatoria “Equipos por facultad” con total, operativos, en mantenimiento y dados de baja.
- Cada fila de facultad permitirá abrir su inventario y filtrar por estado para identificar los equipos.
- Dashboard del solicitante: cifras de su facultad y actividad personal.
- Perfil del técnico: listado de facultades asignadas.
- Perfil del solicitante: facultad obtenida de su empleado.
- La sesión podrá guardar las facultades para presentación, pero cada petición seguirá validándose en el backend.

### 8.7 Capa de datos JavaScript

Actualizar `ticontrol/static/js/data/api-store.js` con:

- `listFacultades`.
- `createFacultad`.
- `updateFacultad`.
- Parámetros de facultad en listados.
- Envío de `facultadesIds` al crear o editar usuarios.

## 9. Datos existentes y datos de demostración

### 9.1 Datos reales

Antes de activar restricciones:

1. Respaldar la base de datos.
2. Crear el catálogo real de facultades.
3. Exportar el inventario actual.
4. Asignar manualmente la facultad de cada equipo.
5. Asignar la facultad de cada empleado, especialmente los vinculados a solicitantes.
6. Revisar el listado de equipos “Sin facultad” y empleados “Sin facultad”.
7. Asignar al menos una facultad a cada técnico activo.
8. Revisar solicitudes pendientes y reasignarlas si es necesario.
9. Confirmar que ningún técnico activo quedó sin cobertura y ningún solicitante quedó sin facultad.

### 9.2 `seed_demo`

Actualizar `ticontrol/apps/core/management/commands/seed_demo.py` para:

- Crear al menos dos facultades de demostración.
- Asignar una facultad a cada equipo.
- Asignar una facultad a cada empleado.
- Asignar coberturas a los técnicos.
- Incluir al menos un técnico con varias facultades.
- Mantener el comando idempotente.
- Actualizar `--reset` para limpiar también las nuevas relaciones.

Las pruebas que hoy esperan que el técnico vea el inventario completo deberán ajustarse al nuevo alcance.

## 10. Plan por fases

### Fase 0 — Preparación y respaldo

- [ ] Confirmar la lista de facultades reales.
- [ ] Respaldar la base actual.
- [ ] Exportar equipos, técnicos y solicitudes abiertas.
- [ ] Definir qué equipos están sin clasificar.
- [ ] Confirmar que cada equipo tendrá una sola facultad propietaria.

**Salida:** Inventario y coberturas listos para cargar.

### Fase 1 — Modelo y catálogo base

- [ ] Crear `Facultad`.
- [ ] Agregar `Equipo.facultad`.
- [ ] Agregar `Empleado.facultad`.
- [ ] Agregar `Usuario.facultades`.
- [ ] Crear y revisar migraciones.
- [ ] Registrar `Facultad` en Django admin.
- [ ] Actualizar filtros y campos de facultad en `EquipoAdmin`, `EmpleadoAdmin` y `UsuarioAdmin`.
- [ ] Implementar `FacultadSerializer`, `EmpleadoSerializer` y endpoints.
- [ ] Actualizar el seed de demostración.

En esta fase todavía no se restringe el inventario del técnico.

**Salida:** La base soporta facultades y coberturas sin perder información.

### Fase 2 — Carga y clasificación

- [ ] Crear facultades desde el admin o la nueva sección.
- [ ] Clasificar todos los equipos.
- [ ] Clasificar todos los empleados, especialmente los asociados a solicitantes.
- [ ] Asignar facultades a todos los técnicos activos.
- [ ] Revisar solicitudes pendientes.
- [ ] Verificar que no existan equipos “Sin facultad” que deban ser visibles para técnicos.
- [ ] Verificar que ningún solicitante activo tenga empleado sin facultad.

**Salida:** Datos completos antes de aplicar seguridad.

### Fase 3 — Restricciones de backend

- [ ] Implementar la consulta central de equipos visibles.
- [ ] Aplicar alcance por facultad a listado, detalle y escáner para técnicos y solicitantes.
- [ ] Validar facultad al crear y editar equipos y empleados.
- [ ] Validar coberturas al crear y editar técnicos.
- [ ] Exigir facultad en el empleado asociado a un solicitante.
- [ ] Impedir asignaciones entre equipo y empleado de facultades distintas.
- [ ] Acotar solicitudes pendientes por facultad.
- [ ] Impedir mantenimientos y autoasignaciones fuera de cobertura.
- [ ] Validar técnico asignado contra la facultad del equipo.
- [ ] Implementar el registro administrativo de equipos por facultad y estado.
- [ ] Acotar estadísticas y actividad reciente.
- [ ] Exponer facultades en perfil y respuestas de usuario.

**Salida:** La API es segura incluso si se manipulan filtros o URLs del navegador.

### Fase 4 — Interfaz

- [ ] Agregar sección y CRUD de facultades.
- [ ] Agregar selector de facultad al equipo.
- [ ] Agregar columna y filtro de facultad al inventario.
- [ ] Habilitar inventario de solo lectura para solicitantes dentro de su facultad.
- [ ] Agregar selección múltiple de facultades al usuario técnico.
- [ ] Mostrar la facultad del empleado seleccionado en el formulario de solicitante.
- [ ] Mostrar facultad en mantenimiento, solicitudes, escáner y perfil.
- [ ] Agregar al dashboard administrativo la tabla de equipos por facultad y estado.
- [ ] Enlazar cada facultad con su listado filtrable de equipos operativos y en mantenimiento.
- [ ] Actualizar `TI.data` y `TI.auth` para presentación.

**Salida:** El administrador puede configurar facultades y el técnico ve solamente su ámbito.

### Fase 5 — Pruebas, documentación y despliegue

- [ ] Ejecutar pruebas de modelos y API.
- [ ] Ejecutar pruebas E2E.
- [ ] Validar OpenAPI.
- [ ] Actualizar documentación del contrato API y manual.
- [ ] Actualizar capturas si se utilizan en el informe.
- [ ] Aplicar migraciones y probar en un entorno de staging.
- [ ] Verificar permisos con dos facultades y un técnico con cobertura múltiple.
- [ ] Desplegar y monitorear errores 403/404.

**Salida:** Funcionalidad verificada y documentada.

## 11. Pruebas mínimas

### 11.1 Modelos

- No se permiten nombres de facultad duplicados sin distinguir mayúsculas.
- Una facultad con equipos no se puede eliminar.
- Un equipo conserva su facultad al asignarse o devolverse.
- Una relación técnico-facultad no se duplica.

### 11.2 API

- Administrador crea y edita facultades.
- Técnico y solicitante no administran facultades.
- Administrador crea equipo con facultad.
- No se puede crear un equipo nuevo sin facultad.
- Técnico de la Facultad A no ve equipos de la Facultad B.
- Técnico de dos facultades ve la unión de ambos inventarios.
- El parámetro `facultad` no permite ampliar el alcance.
- El detalle y escáner de un equipo ajeno devuelven 404 para el técnico.
- Técnico sin cobertura recibe inventario vacío.
- Solicitante ve todos los equipos de su facultad en modo lectura.
- Solicitante no ve equipos de otra facultad.
- “Mis equipos” del solicitante contiene solamente sus asignaciones activas.
- Solicitante no puede crear o editar equipos ni solicitar soporte de un equipo no asignado.
- Técnico no registra mantenimiento fuera de sus facultades.
- Técnico no toma solicitudes pendientes de otra facultad.
- Administrador no asigna una solicitud a un técnico sin cobertura.
- No se puede asignar un equipo a un empleado de otra facultad.
- Estadísticas del técnico corresponden a sus facultades.
- El resumen administrativo coincide con los totales reales por facultad y estado.
- Equipo sin facultad es visible solamente para administrador.

### 11.3 E2E

- Administrador crea una facultad.
- Administrador asigna facultad a un equipo.
- Administrador asigna dos facultades a un técnico.
- El técnico ve solamente equipos de esas facultades.
- El filtro por facultad funciona sin ampliar el alcance.
- El administrador visualiza totales por facultad y abre el listado de equipos operativos o en mantenimiento.
- El solicitante visualiza el inventario de su facultad sin acciones de escritura.
- El escáner bloquea un equipo de otra facultad.
- El formulario de técnico exige al menos una facultad.
- Las coberturas se conservan al editar el usuario.
- Las pruebas existentes que esperan inventario global para técnico se actualizan.

## 12. Criterios de aceptación

1. Cada equipo nuevo tiene una facultad.
2. El administrador ve todas las facultades y todos los equipos.
3. Un técnico solamente ve y escanea equipos de sus facultades.
4. Un técnico puede tener varias facultades.
5. Un técnico no puede ampliar su alcance cambiando parámetros de la API.
6. Las solicitudes pendientes se limitan a las facultades del técnico.
7. No se puede asignar trabajo a un técnico que no cubre la facultad.
8. El administrador puede consultar cuántos equipos tiene cada facultad y cuáles están operativos o en mantenimiento.
9. El solicitante ve todos los equipos de su facultad en modo lectura; “Mis equipos” muestra solamente sus asignaciones activas.
10. Los equipos sin clasificar no son visibles para técnicos ni solicitantes.
11. Las migraciones conservan los datos existentes.
12. Las pruebas de backend y E2E pasan.
13. La documentación refleja el nuevo contrato.

## 13. Riesgos y mitigaciones

| Riesgo | Mitigación |
|---|---|
| Filtrar solamente en JavaScript y exponer datos por API | Aplicar alcance en querysets y validaciones del backend |
| Técnicos bloqueados por falta de cobertura | Cargar coberturas antes de activar restricciones |
| Equipos existentes sin facultad | Clasificación previa y listado “Sin facultad” solo para administrador |
| Facultad incorrecta al crear un equipo | Selector obligatorio y validación en serializer |
| Técnico asignado a solicitud de otra facultad | Validación cruzada equipo-facultad-cobertura |
| Sesión desactualizada tras cambiar coberturas | Revalidar siempre en backend y refrescar sesión al iniciar |
| Desactivar una facultad con trabajo abierto | Revisar y reasignar antes de desactivar |
| Consultas lentas | Índices, `select_related` y `prefetch_related` |

## 14. Fuera del alcance de esta primera versión

- Crear un rol de usuario “Facultad”.
- Permitir que el solicitante solicite soporte por cualquier equipo de su facultad; seguirá limitado a los equipos que tenga asignados.
- Agregar una pantalla web de alta de empleados.
- Relacionar automáticamente `Area` con `Facultad`.
- Soportar equipos compartidos entre varias facultades.
- Integrar el prototipo Flutter con la API.
- Migrar datos inferidos desde ubicaciones o asignaciones.

El prototipo Flutter podrá actualizarse después de estabilizar la implementación web.
