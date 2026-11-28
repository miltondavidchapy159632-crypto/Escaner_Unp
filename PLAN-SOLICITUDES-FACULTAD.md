# Plan: solicitudes de soporte por facultad

**Fecha:** 28/11/2026

**Estado:** implementado; verificación post-refactor pendiente

**Objetivo:** permitir que un `SOLICITANTE` reporte fallas de equipos de su facultad sin requerir una asignación personal y hacer que la solicitud sea visible para los técnicos que cubren esa facultad.

## 1. Situación de partida y evolución

La primera implementación de solicitudes comprobaba una asignación activa vinculada al empleado del solicitante. Ese prerequisito se eliminó antes del refactor de responsables.

El diseño vigente no contiene `Empleado` ni `Usuario.empleado`:

- `Usuario.facultad` define la facultad directa del solicitante.
- `Asignacion.responsable` apunta directamente a `Usuario`.
- “Mis equipos” filtra por `responsable=request.user`.
- El inventario visible del solicitante se limita a su facultad mediante la política central de consultas.
- Los técnicos ven solicitudes pendientes de las facultades que cubren y las solicitudes que ya les fueron asignadas.

El refactor de responsables no cambió la regla de creación por facultad: una solicitud no depende de que el equipo esté asignado al solicitante.

## 2. Regla vigente para crear solicitudes

Un solicitante puede crear una solicitud cuando:

1. Su cuenta activa tiene `facultadId`.
2. El equipo pertenece a esa misma facultad.
3. El equipo no está `DADO_DE_BAJA`.

La solicitud se crea con:

- El usuario autenticado como `solicitante`.
- Estado `PENDIENTE`.
- Sin técnico asignado.
- Sin mantenimiento vinculado.

Los equipos `OPERATIVO` y `EN_REPARACION` pueden reportarse. No se exige que estén disponibles ni que tengan una asignación activa al solicitante.

## 3. Visibilidad y atención

- El solicitante consulta y cancela sus propias solicitudes pendientes.
- Un técnico que cubre la facultad del equipo ve la solicitud pendiente y puede tomarla.
- Un técnico que no cubre esa facultad no puede verla ni gestionarla, salvo que la solicitud ya le hubiera sido asignada.
- El administrador ve todas las solicitudes y solo asigna técnicos que cubren la facultad del equipo.
- El técnico ve las solicitudes asignadas y las pendientes de sus facultades; una solicitud ya asignada permanece visible aunque se retire su cobertura.

## 4. Implementación de referencia

La validación se realiza en `SolicitudMantenimientoSerializer` y se repite dentro de la transacción de creación después de bloquear el equipo:

1. `EquipoCodigoField` limita la selección a `equipos_visibles(user)`.
2. Se exige facultad directa en la cuenta del solicitante.
3. Se compara `equipo.facultad_id` con `user.facultad_id`.
4. Se rechaza un equipo `DADO_DE_BAJA`.
5. Se fuerzan `PENDIENTE`, técnico nulo y mantenimiento nulo para solicitudes nuevas del solicitante.
6. Se conserva el enrutamiento por facultad para técnicos.

En la web, el selector de solicitudes usa el inventario visible en lugar de “Mis equipos” y excluye equipos dados de baja. El acceso directo *Reportar falla* desde “Mis equipos” sigue disponible para equipos asignados, pero no es un requisito para crear la solicitud.

## 5. Casos de aceptación

| Caso | Resultado esperado |
|---|---|
| Solicitante activo con facultad reporta un equipo de su facultad | `201` |
| Equipo de la facultad sin asignación personal | `201` |
| Equipo de otra facultad | `400` y no se crea registro |
| Equipo dado de baja | `400` y no se crea registro |
| Solicitante sin facultad directa | `400` con mensaje de facultad requerida |
| El cliente envía técnico o mantenimiento al crear como solicitante | Se ignoran; queda pendiente y sin técnico |
| Técnico de la facultad | Ve la solicitud pendiente y puede tomarla |
| Técnico de otra facultad | No la ve ni la gestiona |
| Administrador asigna técnico de la facultad | `200` |
| Administrador intenta asignar técnico de otra facultad | `400` |
| Solicitante sin asignaciones como responsable | “Mis equipos” vacío, pero puede crear solicitudes |

## 6. Verificación pendiente

Antes de desplegar se deben ejecutar con datos aislados y registrar los resultados actuales:

- Suite Django y validación OpenAPI.
- Flujo E2E con administrador, técnico y solicitante.
- Casos de facultad propia, facultad ajena, equipo en reparación y equipo dado de baja.
- Comprobación de que “Mis equipos” no se convierte en el inventario completo de la facultad.

No se deben reutilizar como prueba los totales de 154 pruebas Django y 10 E2E registrados por la fase anterior: son históricos y no verifican el refactor de responsables. No se usa ni modifica la base real para estas comprobaciones.

## 7. Límites de la fase

- No se cambia el login ni se introduce `empleadoId`.
- No se crean facultades ni se infieren afiliaciones institucionales.
- No se envían correos, notificaciones push ni alertas en tiempo real.
- No se asigna técnico automáticamente.
- Crear una solicitud no cambia el estado del equipo; eso corresponde al mantenimiento.
- No se requieren cambios de modelo o migraciones para la regla de solicitudes por facultad.

## 8. Contexto histórico

El plan original proponía conservar `Empleado` como ficha opcional y usar esa relación para “Mis equipos”. También describía al solicitante “sin empleado” como un caso especial. Ambas formulaciones quedaron superadas: hoy el solicitante es una cuenta con facultad directa y el responsable de una asignación es esa misma cuenta. Las asignaciones migradas sin usuario conservan únicamente su nombre histórico para consulta.
