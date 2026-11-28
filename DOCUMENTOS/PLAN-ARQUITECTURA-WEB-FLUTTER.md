# Plan de Arquitectura e Implementación: Web + App Flutter (Control TI — UNP)

**Actualización:** 28/11/2026

**Estado:** backend y cliente Flutter conectados al contrato v2.0; verificación post-refactor y despliegue pendientes.

> **Propósito:** describir la arquitectura vigente, las invariantes del contrato y la verificación necesaria para los clientes web y Flutter.

## 1. Estado actual del repositorio

| Componente | Ubicación | Estado |
|---|---|---|
| Backend y API | `ticontrol/` | Django 5.2, DRF 3.18, PostgreSQL 16, OpenAPI, Gunicorn y WhiteNoise. |
| Web | `ticontrol/templates/` y `ticontrol/static/` | Pantalla única con sesión, CSRF, tres roles y alcance por facultad. |
| Cliente Flutter | `flutter_prototipo/lib/` | Repositorios API, JWT, almacenamiento seguro, router y pantallas para administrador, técnico y solicitante. |
| Datos de prueba Flutter | `flutter_prototipo/lib/shared/data/mock_data.dart` | Conservado para pruebas y demos; no es la fuente de producción. |
| Despliegue | `render.yaml`, `ticontrol/compose.yaml` | Render para demo y Docker Compose local. |
| Pruebas | `ticontrol/apps/api/tests.py`, `tests/e2e/`, `flutter_prototipo/test/` | Los conteos publicados anteriormente son históricos; se debe registrar una ejecución actual. |

El contrato vigente está en [`CONTRATO-API.md`](CONTRATO-API.md). No existen `Area`, `Empleado`, `Usuario.empleado`, `/api/areas/` ni `/api/empleados/`. Las asignaciones usan `responsableId` y los usuarios no incluyen `empleadoId`.

## 2. Arquitectura

Se mantiene un monolito modular Django como fuente de verdad, consumido por dos clientes:

```text
Web: panel.html + JavaScript + DataTables
  Auth: cookie de sesión + CSRF

Flutter: Android / Windows / Web
  Auth: JWT Bearer + refresh seguro
                         |
                         v
        Django 5.2 + DRF + PostgreSQL 16
        permisos, alcance, serializers y reglas
```

La web no se reemplaza por Flutter Web. HTML/CSS sigue siendo preferible para tablas densas, impresión Code128 y funcionamiento sin CDN. Flutter aporta movilidad, escaneo en dispositivos compatibles y una interfaz táctil para técnicos.

## 3. Invariantes del contrato

1. **Sesión web intacta:** `SessionAuthentication401`, cookie `HttpOnly` y CSRF siguen siendo obligatorios para la web.
2. **JWT seguro:** access de 20 minutos, refresh de 7 días, rotación y blacklist. Las contraseñas y tokens no se guardan en `SharedPreferences`.
3. **Autorización en servidor:** el router y los menús solo reflejan permisos; el backend devuelve `401`, `403` o `404` según corresponda.
4. **Tres roles:** `ADMIN`, `TECNICO` y `SOLICITANTE`; el código de rol es el valor canónico.
5. **Facultad como alcance:** técnico por coberturas, solicitante por facultad directa y administrador global.
6. **Responsable directo:** una asignación nueva exige un solicitante activo de la misma facultad activa que el equipo.
7. **Historial:** una asignación migrada sin cuenta conserva `responsableId: null` y `responsableNombre`.
8. **Mis equipos:** siempre filtra por `responsable=request.user`.
9. **Solicitudes por facultad:** no dependen de una asignación personal y rechazan equipos dados de baja o de otra facultad.
10. **Mantenimientos del técnico:** ve intervenciones propias o registradas por él.
11. **Contrato único:** un cambio incompatible exige actualizar web, Flutter, OpenAPI y pruebas en el mismo cambio.
12. **Sin regresiones:** ejecutar toda la suite actual; no convertir conteos antiguos en invariante.

## 4. Autenticación y cliente de red

### Web

- `GET /api/auth/csrf/`.
- `POST /api/auth/login/` con usuario o correo y `remember` opcional.
- `GET /api/auth/me/` y `POST /api/auth/logout/`.
- No existe selección de empleado ni campo `empleadoId`.

### Flutter

- `POST /api/auth/token/`.
- `POST /api/auth/token/refresh/` con rotación.
- `POST /api/auth/token/blacklist/` al cerrar sesión.
- `Authorization: Bearer <access>` para el resto de endpoints.
- Interceptor con refresh single-flight y reintento de la petición original.
- Un `401` definitivo limpia tokens y vuelve al login.

El cambio de contraseña invalida los tokens emitidos anteriormente. El endpoint de tokens comparte el bloqueo persistente por cuenta/IP con el login web.

## 5. Modelos y campos que Flutter debe respetar

- `Usuario.rol`: `ADMIN`, `TECNICO` o `SOLICITANTE`.
- `Usuario.facultadId`: facultad directa del solicitante.
- `Usuario.facultades`: coberturas del técnico.
- `Equipo.facultadId` y `Equipo.ubicacion`: clasificación y ubicación física son campos distintos.
- `Asignacion.responsableId`: ID de usuario; puede ser `null` únicamente en historial migrado.
- `Asignacion.responsableNombre`: nombre histórico conservado.
- `Asignacion.responsableUsername`: usuario actual o `null` si no hay cuenta.
- `Asignacion.responsableDetalle`: cadena de presentación, no objeto.
- `Estadisticas.alcance`: `administrador`, `tecnico` o `solicitante`; los modelos toleran campos ausentes.
- Las estadísticas administrativas usan `responsables`; no existe una colección `areas`.

## 6. Organización del cliente Flutter

```text
flutter_prototipo/lib/
├── main.dart
├── core/
│   ├── config/env.dart
│   ├── network/api_client.dart
│   ├── network/auth_interceptor.dart
│   ├── network/token_refresher.dart
│   ├── router/app_router.dart
│   ├── storage/token_storage.dart
│   ├── providers.dart
│   └── theme/theme.dart
├── features/
│   ├── auth/
│   ├── dashboard/
│   ├── equipos/
│   ├── asignaciones/
│   ├── mantenimiento/
│   ├── solicitudes/
│   ├── usuarios/
│   ├── escaner/
│   └── shell/
├── shared/models/models.dart
├── shared/widgets/widgets.dart
└── shared/data/mock_data.dart
```

Dependencias vigentes declaradas en `pubspec.yaml`: `dio`, `flutter_riverpod`, `flutter_secure_storage`, `go_router`, `material_ui` y `mobile_scanner`.

## 7. Roles y navegación

- **Administrador:** panel, equipos, asignaciones, mantenimiento, solicitudes, facultades/usuarios según la interfaz disponible, escáner y auditoría.
- **Técnico:** panel, equipos de sus facultades, mantenimiento, solicitudes y escáner. No ve secciones administrativas.
- **Solicitante:** panel, inventario de su facultad, Mis equipos, solicitudes y escáner. No ve mantenimientos ni administración.

El selector de responsables usa `/api/usuarios/?rol=SOLICITANTE` y la regla del servidor vuelve a validar rol activo, estado y facultad. Una comprobación en el cliente no sustituye esa validación.

## 8. Escáner por plataforma

| Plataforma | Método |
|---|---|
| Android | `mobile_scanner` con Code128 y permisos de cámara. |
| Windows | Lector USB como teclado o ingreso manual; `mobile_scanner` no soporta cámara nativa. |
| Web/Chrome | Cámara opcional sujeta a HTTPS/localhost y permisos. |
| iOS | Futuro; requiere macOS/Xcode y no se genera desde Windows. |

La ficha se consulta en `GET /api/escaner/<codigo>/`. Un equipo fuera del alcance devuelve `404`.

## 9. Paginación, filtros y errores

- Sin `page` ni `pageSize`, los listados conservan un array.
- Con cualquiera de esos parámetros devuelven `{count, next, previous, results}`.
- Tamaño por defecto 20 y máximo 100.
- Flutter debe usar paginación en listados grandes.
- Los filtros enumerados inválidos devuelven `400`; una página fuera de rango, `404`.
- Los parámetros disponibles están documentados por endpoint en el contrato y OpenAPI.

## 10. Verificación requerida

Desde `ticontrol/`, en un entorno aislado:

```powershell
python manage.py makemigrations --check --dry-run
python manage.py test
python manage.py spectacular --file schema.yml --validate
```

Desde la raíz:

```powershell
npm run test:e2e
cd flutter_prototipo
flutter pub get
flutter analyze
flutter test
flutter build web --release
```

Casos mínimos de paridad:

- Login web y JWT con usuario o correo.
- Rol y facultades correctos en perfil y navegación.
- Asignación con responsable de la misma facultad y rechazo de combinaciones inválidas.
- Visualización de una asignación histórica sin cuenta.
- “Mis equipos” limitado al responsable autenticado.
- Solicitud de un equipo no asignado dentro de la facultad.
- Mantenimiento propio o asignado visible para el técnico.
- Escáner dentro y fuera del alcance.
- Paginación y errores `400/401/403/404/409`.

## 11. Historial de fases

- **Fase 0:** plataformas, escáner, offline y bundle ID `pe.edu.unp.ticontrol`.
- **Fase 1:** JWT, autenticación dual, paginación/filtros y mantenimientos propios o registrados por el técnico (`tecnico` o `registrado_por`).
- **Fase 2:** repositorios Flutter, router por rol, almacenamiento seguro y conexión API.
- **Refactor v2.0:** facultades, tres roles, solicitudes, responsables directos y eliminación de fichas laborales.

Las verificaciones de 26/11/2026 (114 pruebas Django, 8 E2E y 3 Flutter), de 27/11/2026 (127 Django y 8/9 E2E en ese momento) y de 28/11/2026 (154 Django y 10 E2E antes del refactor de responsables) son registros históricos. No acreditan el estado actual.

## 12. Pendientes de despliegue

- Definir URL HTTPS y variables de entorno de Flutter.
- Confirmar CORS si Flutter Web usa un origen distinto.
- Programar `flushexpiredtokens` para limpiar tokens JWT.
- Preparar firma y distribución Android/Windows.
- Ejecutar prueba de paridad web ↔ app sobre datos aislados.
- Verificar backups y restaurar en una base temporal con las tablas actuales.
- No ejecutar `seed_demo` en producción.
