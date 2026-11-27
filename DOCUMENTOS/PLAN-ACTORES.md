# Plan de Implementación de Actores y Permisos — Control TI (UNP)

> **Propósito:** Definir el plan técnico por fases para corregir los huecos detectados entre los actores actuales (`ADMIN` y `TECNICO`), incorporar el nuevo actor **`Solicitante / Empleado` (`SOLICITANTE`)** definido en [`ACTORES-Y-ACTIVIDADES.md`](ACTORES-Y-ACTIVIDADES.md) y dejar prevista la extensión opcional para un rol **`Auditor`**.
>
> **Documento base:** [`ACTORES-Y-ACTIVIDADES.md`](ACTORES-Y-ACTIVIDADES.md)
>
> **Contrato de API relacionado:** [`CONTRATO-API.md`](CONTRATO-API.md)

---

## 1. Invariantes del Plan

1. **Seguridad en el servidor:** Toda restricción por actor debe aplicarse en DRF (`permissions.py`, `views.py` y `serializers.py`) devolviendo `401` sin sesión y `403` (o `404` en recursos ajenos) cuando el rol no está autorizado. El frontend solo refleja permisos en la UI.
2. **Sin regresiones:** La suite de pruebas de Django (`ticontrol/apps/api/tests.py`), la validación de esquema OpenAPI (`drf-spectacular`) y las pruebas E2E de Playwright (`tests/e2e/ticontrol.spec.cjs`) deben seguir pasando al finalizar cada fase.
3. **Contrato único Web + Flutter:** Cualquier cambio en endpoints o campos del usuario/rol debe reflejarse en [`CONTRATO-API.md`](CONTRATO-API.md), en `ticontrol/static/` y en `flutter_prototipo/`.
4. **Migraciones limpias y reversibles:** Los cambios en `Usuario` y nuevos modelos deben incluir migraciones Django y datos de prueba idempotentes en `seed_demo`.

---

## 2. Resumen de Fases

| Fase | Objetivo | Impacto principal | Prioridad |
|---|---|---|---|
| **Fase A** | Cerrar huecos en los actores actuales (`ADMIN` y `TECNICO`) | Backend (`views.py`, `serializers.py`, `urls.py`) + Tests | Alta (inmediata) |
| **Fase B** | Implementar el nuevo actor `Solicitante / Empleado` en el Backend | Modelos (`Usuario`, `SolicitudMantenimiento`), API, Permisos, Tests | Alta |
| **Fase C** | Adaptar la Web (`panel.html`) y Flutter al esquema multi-rol | `panel.html`, JS (`session.js`, `usuarios.js`, `solicitudes.js`), Flutter, E2E | Media |
| **Fase D** | *(Opcional)* Incorporar rol `Auditor / Control Patrimonial` | Permisos de solo lectura global (`SAFE_METHODS`) | Baja (según requerimiento institucional) |

---

## 3. Fase A — Cierre de huecos en actores actuales (`ADMIN` y `TECNICO`)

### A.1 Visibilidad de mantenimientos asignados al Técnico
- **Problema actual:** En `ticontrol/apps/api/views.py` (`mantenimientos_api`, `mantenimiento_detalle_api` y `estadisticas_api`), el filtro para `request.user.es_tecnico` usa únicamente `registrado_por=request.user`. Si un Administrador registra una intervención asignada a un técnico, este no la ve.
- **Cambio:**
  - Filtrar con `Q(tecnico=request.user) | Q(registrado_por=request.user)` en los tres endpoints.
  - Actualizar la nota de decisión pendiente en [`CONTRATO-API.md`](CONTRATO-API.md) y [`PLAN-ARQUITECTURA-WEB-FLUTTER.md`](PLAN-ARQUITECTURA-WEB-FLUTTER.md).

### A.2 Control de baja definitiva desde Mantenimiento
- **Problema actual:** Un `TECNICO` tiene bloqueado editar equipos en `PATCH /api/equipos/<codigo>/` (`403`), pero puede enviar `resultado="DADO_DE_BAJA"` en `POST /api/mantenimientos/` y dar de baja el equipo de forma directa.
- **Cambio (elegir regla según política TI):**
  - *Opción recomendada:* En `MantenimientoSerializer.validate()` (con contexto `request`), si `request.user.es_tecnico` y `resultado == Equipo.Estado.DADO_DE_BAJA`, rechazar con error de validación (`400` o `403`) indicando que solo un Administrador puede confirmar la baja definitiva (el técnico deja el equipo `EN_REPARACION` y registra la recomendación en `observaciones`).

### A.3 Completar gestión de catálogos (`Áreas` y `Empleados`) en la API
- **Problema actual:** `areas_api` y `empleados_api` solo permiten `GET` y `POST`. No es posible editar o desactivar un área o empleado desde la API.
- **Cambio:**
  - Agregar `area_detalle_api` (`/api/areas/<int:pk>/`) y `empleado_detalle_api` (`/api/empleados/<int:pk>/`) con métodos `GET`, `PATCH`, `PUT` protegidos con `EsAdministrador`.

### A.4 Entregables y verificación de Fase A
- [x] Filtro `Q(tecnico=...) | Q(registrado_por=...)` aplicado y cubierto por tests.
- [x] Regla de baja definitiva validada en `MantenimientoSerializer` y cubierta por tests.
- [x] Endpoints de detalle para áreas y empleados implementados y cubiertos por tests.
- [x] Ejecución exitosa de `python manage.py test` y validación OpenAPI.

---

## 4. Fase B — Backend del nuevo actor `Solicitante / Empleado` (`SOLICITANTE`)

### B.1 Modelo de Usuario y vínculo con Empleado
- **Archivo:** `ticontrol/apps/usuarios/models.py`
- **Cambios:**
  1. Ampliar `Usuario.Rol`:
     ```python
     class Rol(models.TextChoices):
         ADMIN = "ADMIN", "Administrador"
         TECNICO = "TECNICO", "Técnico"
         SOLICITANTE = "SOLICITANTE", "Solicitante"
     ```
  2. Aumentar `max_length` de `rol` si es necesario (actualmente `max_length=10`; `"SOLICITANTE"` tiene 11 caracteres → ampliar a `max_length=15` o `20`).
  3. Añadir propiedad `es_solicitante` en `Usuario`.
  4. Añadir relación opcional `empleado = models.OneToOneField("inventario.Empleado", null=True, blank=True, on_delete=models.SET_NULL, related_name="usuario")` y validar que todo usuario con `rol == SOLICITANTE` tenga un `empleado` asociado.

### B.2 Nuevo modelo `SolicitudMantenimiento`
- **Archivo:** `ticontrol/apps/mantenimiento/models.py`
- **Campos propuestos:**
  - `equipo`: `ForeignKey(Equipo, on_delete=models.PROTECT, related_name="solicitudes")`
  - `solicitante`: `ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.PROTECT, related_name="solicitudes_creadas")`
  - `descripcion`: `TextField("descripción de la falla")`
  - `prioridad`: `TextChoices` (`BAJA`, `MEDIA`, `ALTA`)
  - `estado`: `TextChoices` (`PENDIENTE`, `EN_PROCESO`, `RESUELTA`, `CANCELADA`)
  - `tecnico_asignado`: `ForeignKey(settings.AUTH_USER_MODEL, null=True, blank=True, limit_choices_to={"rol": Usuario.Rol.TECNICO})`
  - `mantenimiento`: `OneToOneField(Mantenimiento, null=True, blank=True, on_delete=models.SET_NULL, related_name="solicitud_origen")`
  - `creado_en` / `actualizado_en` heredados de `TimeStampedModel`.
- **Regla de negocio clave:** Un `SOLICITANTE` solo puede crear solicitudes sobre un equipo que tenga una `Asignacion` activa a su `empleado` (y que no esté `DADO_DE_BAJA`).

### B.3 Permisos y protección de endpoints existentes
- **Archivo:** `ticontrol/apps/api/permissions.py` y `ticontrol/apps/api/views.py`
- **Ajustes obligatorios (principio de mínimo privilegio):**
  - `equipos_api` y `equipo_detalle_api`: restringir lectura del inventario global a `ADMIN` y `TECNICO` (devolver `403` a `SOLICITANTE`).
  - `mantenimientos_api` y `mantenimiento_detalle_api`: restringir a `ADMIN` y `TECNICO` (`403` para `SOLICITANTE`, quien consulta el estado desde `/api/solicitudes/`).
  - `escaner_api`: si el usuario es `SOLICITANTE`, permitir la consulta **solo** si el equipo tiene asignación activa con `empleado == request.user.empleado`; de lo contrario devolver `403`.
  - `estadisticas_api`: añadir rama `alcance: "solicitante"` devolviendo únicamente el conteo de sus equipos asignados y el resumen de sus solicitudes (`pendientes`, `enProceso`, `resueltas`).

### B.4 Nuevos endpoints para el flujo de Solicitudes y Mis Equipos
- **Archivos:** `ticontrol/apps/api/urls.py`, `views.py`, `serializers.py`
- **Endpoints:**
  - `GET /api/mis-equipos/`: lista las asignaciones activas (`fecha_devolucion__isnull=True`) del empleado vinculado al usuario autenticado.
  - `GET/POST /api/solicitudes/`:
    - `GET`: `ADMIN` ve todas; `TECNICO` ve las asignadas a él o pendientes de atención; `SOLICITANTE` solo ve las propias.
    - `POST`: `SOLICITANTE` (y `ADMIN`) crea una solicitud validando asignación activa.
  - `GET/PATCH /api/solicitudes/<int:pk>/`:
    - `ADMIN`: puede asignar `tecnico_asignado`, cambiar estado o cancelar.
    - `TECNICO`: puede tomar una solicitud (`EN_PROCESO`) y cerrarla (`RESUELTA`) vinculando el `Mantenimiento` registrado.
    - `SOLICITANTE`: puede cancelar su solicitud mientras siga `PENDIENTE`.

### B.5 Datos de prueba y verificación de Fase B
- [x] Actualizar `ticontrol/apps/core/management/commands/seed_demo.py` para incluir al menos 1 usuario `SOLICITANTE` vinculado a un `Empleado` con equipo asignado y 1 solicitud de ejemplo.
- [x] Actualizar `UsuarioAdminSerializer` para permitir crear/editar usuarios `SOLICITANTE` y asociar `empleadoId`.
- [x] Escribir pruebas de autorización (`401`/`403`), creación de solicitud, atención por técnico y aislamiento de datos.

---

## 5. Fase C — Adaptación de Frontend Web y App Flutter

### C.1 Interfaz Web (`ticontrol/templates/panel.html` y `ticontrol/static/js/`)
- [x] Control de visibilidad multi-rol (`data-roles` en `session.js` y `panel.html`, matriz `ROLES_POR_SECCION` en `panel.js`).
- [x] Vistas para `SOLICITANTE`: `dashboard.js` (`renderSolicitante`), sección `mis-equipos` y sección `solicitudes` (`solicitudes.js`), escáner con botón "Reportar falla".
- [x] Gestión de Usuarios (`usuarios.js` + `panel.html`): rol `Solicitante` y selector condicional de `Empleado`.

### C.2 App Flutter (`flutter_prototipo/lib/`)
- [x] `RolUsuario.solicitante`, `SolicitudMantenimiento` en `models.dart`, `SolicitudesScreen` y `home_shell.dart` multi-rol.
- [x] Actualizar `CONTRATO-API.md` con la matriz de 3 roles y nuevos endpoints.

### C.3 Pruebas E2E (`tests/e2e/ticontrol.spec.cjs`)
- Añadir un escenario completo con 3 actores:
  1. `SOLICITANTE` inicia sesión, consulta su equipo asignado y crea una solicitud de falla.
  2. `ADMIN` asigna la solicitud a un `TECNICO` (o el `TECNICO` la toma).
  3. `TECNICO` registra el mantenimiento y la solicitud pasa a `RESUELTA`.

---

## 6. Fase D — Módulo de Auditoría para Administrador *(Implementado en lugar de rol separado)*

Se implementó el módulo de **Auditoría y trazabilidad** directamente dentro del rol `Administrador` (dejando abierta la posibilidad de extraer un rol `AUDITOR` independiente en el futuro si se requiere acceso externo):

- [x] Endpoint `GET /api/auditoria/` protegido con `EsAdministrador` (filtros `tipo`, `desde`, `hasta`, KPIs de control y bitácora consolidada).
- [x] Sección `Auditoría` en `panel.html` + `auditoria.js` con filtros, KPIs y exportación CSV.
- [x] Pruebas de permisos (`403` para técnico y solicitante, `200` y filtros para admin) en `AuditoriaApiTests`.

---

## 7. Checklist de Verificación Final

Antes de dar por cerrada cada fase, ejecutar en `ticontrol/`:

```powershell
# 1. Migraciones y pruebas de backend
python manage.py makemigrations --check --dry-run
python manage.py test

# 2. Validación del esquema OpenAPI
python manage.py spectacular --validate --file schema.yaml

# 3. Pruebas E2E (desde la raíz del repositorio)
npx playwright test
```
