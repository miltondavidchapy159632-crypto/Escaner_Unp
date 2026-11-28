# Documentación de Actores y Actividades — Control TI (UNP)

**Actualización:** 28/11/2026
**Estado:** describe el diseño vigente de tres roles autenticados.

> **Fuentes verificadas:** `ticontrol/apps/usuarios/models.py`, `ticontrol/apps/api/permissions.py`, `ticontrol/apps/api/views.py`, `ticontrol/apps/api/serializers.py`, `ticontrol/apps/inventario/models.py`, `ticontrol/apps/asignaciones/models.py`, `ticontrol/apps/mantenimiento/models.py` y `DOCUMENTOS/CONTRATO-API.md`.

## 1. Actores vigentes

El sistema autentica tres actores mediante `Usuario`. No existe un actor pasivo `Empleado`: la custodia de un equipo se registra directamente sobre una cuenta `SOLICITANTE`.

| Actor | Rol | Propósito principal |
|---|---|---|
| **Administrador** | `ADMIN` o superusuario | Gobierno del inventario, facultades, cuentas, asignaciones, solicitudes, mantenimientos y auditoría. |
| **Técnico** | `TECNICO` | Consulta y soporte de equipos dentro de sus facultades, solicitudes y mantenimientos propios o registrados por él. |
| **Solicitante** | `SOLICITANTE` | Consulta de inventario de su facultad, equipos bajo su responsabilidad y reporte/seguimiento de solicitudes. |

Las credenciales demo incluyen un administrador, técnicos y solicitantes. El rol se devuelve como código (`ADMIN`, `TECNICO`, `SOLICITANTE`) y como etiqueta visible.

## 2. Administrador

### Autenticación y perfil

- Inicia y cierra sesión web con cookie y CSRF.
- Consulta su perfil y cambia su contraseña.
- Puede usar los endpoints JWT desde clientes que no mantienen sesión web.

### Catálogos, equipos y usuarios

- Administra facultades con `GET/POST /api/facultades/` y `GET/PATCH/PUT /api/facultades/<id>/`.
- Consulta técnicos activos con `GET /api/tecnicos/`.
- Lista, crea y edita equipos; la facultad es obligatoria para nuevas altas.
- Consulta equipos disponibles y registra bajas, respetando las asignaciones activas.
- Gestiona cuentas con `GET/POST /api/usuarios/` y `GET/PATCH /api/usuarios/<username>/`.
- Asigna facultad directa a solicitantes y coberturas a técnicos.
- No puede desactivarse ni cambiar su propio rol, modificar usernames ni dejar el sistema sin administradores activos.

### Asignaciones y devoluciones

- Consulta el historial completo de asignaciones.
- Crea asignaciones con `responsableId`: el responsable debe ser un usuario activo `SOLICITANTE` de la misma facultad activa que el equipo.
- Consulta el detalle y registra devoluciones.
- Conserva la trazabilidad del nombre histórico aunque una cuenta cambie su nombre o sea desactivada.

### Mantenimiento, solicitudes y supervisión

- Consulta todos los mantenimientos y puede registrar una intervención para un técnico que cubra la facultad del equipo.
- Solo el administrador puede confirmar un resultado `DADO_DE_BAJA`.
- Ve todas las solicitudes y asigna técnicos con cobertura de la facultad.
- Consulta estadísticas globales, el registro por facultad y el módulo de auditoría.
- Puede escanear cualquier código y consultar su ficha e historial.

## 3. Técnico

- Inicia sesión, consulta su perfil y cierra sesión.
- Ve y escanea únicamente equipos de las facultades que cubre.
- No crea ni edita equipos ni administra facultades, asignaciones, usuarios o auditoría.
- Registra mantenimientos para sí mismo en equipos de sus facultades.
- Consulta mantenimientos donde `tecnico == request.user` o `registrado_por == request.user`.
- Ve solicitudes pendientes de sus facultades y solicitudes que ya le fueron asignadas.
- Puede tomar una solicitud pendiente de una facultad que cubre.
- Consulta estadísticas de inventario y actividad dentro de su alcance.

Si se retira una cobertura, el técnico conserva la consulta del trabajo que ya tenía asignado, pero no obtiene acceso a nuevos equipos o solicitudes de esa facultad.

## 4. Solicitante

- Inicia sesión, consulta su perfil y cierra sesión.
- Ve en modo lectura el inventario y la ficha de equipos de su facultad directa.
- Puede escanear equipos dentro de esa facultad.
- Consulta “Mis equipos”: asignaciones activas con `responsable=request.user`.
- Crea solicitudes sobre equipos `OPERATIVO` o `EN_REPARACION` de su facultad, aunque no estén asignados a él.
- No puede reportar equipos dados de baja ni de otra facultad.
- Consulta el estado de sus solicitudes y puede cancelar las que siguen pendientes.
- No crea asignaciones, mantenimientos, equipos, facultades ni usuarios.

Las asignaciones históricas sin cuenta vinculada pueden mostrar un nombre histórico y “Sin cuenta”, pero no aparecen en “Mis equipos” de ningún solicitante porque no existe un responsable que coincida con la sesión.

## 5. Matriz de permisos

| Actividad o recurso | Administrador | Técnico | Solicitante |
|---|---|---|---|
| Autenticación y perfil | Sí | Sí | Sí |
| Gestión de facultades | Sí | No | No |
| Consulta de facultades | Todas | Sus coberturas | Su facultad |
| Gestión de equipos | Sí | No | No |
| Consulta de equipos | Todos | Sus facultades | Su facultad |
| Escáner | Todos | Sus facultades | Su facultad |
| Asignaciones y devoluciones | Sí | No | No |
| Mis equipos | Asignaciones activas propias | Asignaciones activas propias | Asignaciones activas propias |
| Crear solicitud | Sí | No | Equipos de su facultad |
| Ver solicitudes | Todas | Asignadas o pendientes de sus facultades | Propias |
| Ver mantenimientos | Todos | Propios o registrados por él | No |
| Registrar mantenimiento | Para técnico que cubre la facultad | Para sí mismo | No |
| Usuarios y auditoría | Sí | No | No |

No existen endpoints `/api/areas/` ni `/api/empleados/`.

## 6. Flujo vigente

```mermaid
flowchart LR
    ADM["Administrador"] -->|"Registra facultad y equipo"| INV["Inventario"]
    ADM -->|"Asigna a solicitante activo de la misma facultad"| ASG["Asignación activa"]
    ASG -->|"responsable=request.user"| MIS["Mis equipos"]
    SOL["Solicitante"] -->|"Reporta equipo de su facultad"| REQ["Solicitud pendiente"]
    REQ -->|"Asigna o toma"| TEC["Técnico de la facultad"]
    TEC -->|"Registra mantenimiento"| EST["Estado del equipo"]
    ADM -->|"Registra devolución"| ASG
```

La custodia y el soporte son actividades relacionadas pero independientes: tener un equipo en “Mis equipos” no es requisito para solicitar soporte, y crear una solicitud no modifica la asignación ni el estado del equipo.

## 7. Huecos resueltos y límites actuales

- La visibilidad de mantenimientos propios/asignados usa `Q(tecnico=request.user) | Q(registrado_por=request.user)`.
- La baja definitiva desde mantenimiento está reservada al administrador.
- El solicitante ya puede reportar fallas sin depender de canales externos.
- La auditoría está implementada como sección administrativa, no como un cuarto rol.
- No hay notificaciones automáticas, gestión de devoluciones anticipadas por el solicitante ni rol auditor independiente.

Un futuro rol de solo lectura para control patrimonial requerirá una decisión y un contrato nuevos; no forma parte del diseño vigente.

## 8. Contexto histórico — actores y modelos anteriores

Esta sección es histórica.

La primera versión autenticaba administrador y técnico, y representaba al receptor físico como una entidad pasiva `Empleado`. Las áreas y empleados se administraban como catálogos. Una asignación apuntaba al empleado y la propuesta del actor solicitante contemplaba un vínculo opcional `Usuario.empleado`.

La implementación posterior añadió `SOLICITANTE`, solicitudes y visibilidad por facultad. El refactor final eliminó `Area`, `Empleado` y `Usuario.empleado`, y sustituyó `Asignacion.empleado` por `Asignacion.responsable`. Por ello, las descripciones antiguas de un “Solicitante / Empleado”, selectores de empleados o métricas por área no deben interpretarse como funcionalidad vigente.
