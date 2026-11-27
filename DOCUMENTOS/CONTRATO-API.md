# Contrato de API — Control TI (v0)

**Estado:** Fase 0 · 24/11/2026

**Fuente de verdad:** `ticontrol/apps/api/urls.py`, `serializers.py` y `views.py`

**Clientes:** web (`panel.html`, sesión + CSRF) y app Flutter (JWT con `Authorization: Bearer`)

> Este documento congela el contrato que ambos clientes deben respetar. Los cambios incompatibles requieren actualizar la web, Flutter y las pruebas en el mismo cambio. La Fase 1 agregará JWT, paginación opt-in y filtros sin romper el contrato actual.

---

## 1. Convenciones

- Base URL: `/api/`.
- Formato: JSON UTF-8.
- Nombres de campos: `camelCase` (`equipoCodigo`, `fechaAdquisicion`).
- Fechas: `YYYY-MM-DD`; fechas/hora: ISO 8601 con zona horaria.
- Autenticación web: cookie de sesión `HttpOnly` + cabecera `X-CSRFToken`.
- Autenticación Flutter: `Authorization: Bearer <access>`.
- Errores: DRF devuelve `{"detail": "..."}` o errores por campo `{"campo": ["..."]}`.
- Códigos esperados: `200`, `201`, `204`, `400`, `401`, `403`, `404`, `409`.

### 1.1 Matriz de roles

| Recurso | Administrador | Técnico | Solicitante |
|---|---|---|---|
| `/auth/*` | Sí | Sí | Sí |
| `/perfil/` | Sí (propio) | Sí (propio) | Sí (propio) |
| `/areas/`, `/empleados/`, `/tecnicos/` | Sí | `403` | `403` |
| `/equipos/` GET | Sí | Sí | `403` |
| `/equipos/` POST/PATCH/PUT | Sí | `403` | `403` |
| `/equipos/disponibles/` | Sí | `403` | `403` |
| `/escaner/<codigo>/` | Sí | Sí | Solo equipos asignados (`403` ajenos) |
| `/asignaciones/` | Sí | `403` | `403` |
| `/mis-equipos/` | Sí (si vinculado) | Sí (si vinculado) | Sí (asignaciones activas propias) |
| `/solicitudes/` GET/POST/PATCH | Todas | Pendientes y asignadas | Propias (crea y cancela pendientes) |
| `/mantenimientos/` GET | Todos | Solo propios/asignados | `403` |
| `/mantenimientos/` POST | Para cualquier técnico | Solo para sí mismo (sin baja directa) | `403` |
| `/mantenimientos/<id>/` GET | Sí | Solo propios/asignados (`404` para ajenos) | `403` |
| `/estadisticas/` | Resumen completo | Resumen reducido | Alcance `solicitante` |
| `/auditoria/` | Bitácora consolidada y filtros | `403` | `403` |
| `/usuarios/` | Sí | `403` | `403` |

> **Nota implementada:** “propios/asignados” se implementa en el backend como `tecnico == usuario` **o** `registrado_por == usuario`. Además, solo el administrador puede confirmar el resultado `Dado de baja` desde `/api/mantenimientos/`.

---

## 2. Autenticación

### 2.1 Web (actual)

| Método | Ruta | Cuerpo | Respuesta |
|---|---|---|---|
| `GET` | `/api/auth/csrf/` | — | `200 {"detail": "Cookie CSRF establecida."}` + cookie |
| `POST` | `/api/auth/login/` | `{username, password, remember}` | `200 {"user": {...}}` + sesión |
| `GET` | `/api/auth/me/` | — | `200 {"user": {...}}` |
| `POST` | `/api/auth/logout/` | — | `204` |
| `POST` | `/api/auth/password/` | `{passwordActual, passwordNueva, passwordConfirmacion}` | `200 {"detail": "Contraseña actualizada correctamente."}` |

El login web exige el token CSRF. `remember=true` extiende la sesión 30 días.

### 2.2 JWT para Flutter (implementado)

| Método | Ruta | Cuerpo | Respuesta |
|---|---|---|---|
| `POST` | `/api/auth/token/` | `{username, password}` (acepta usuario o correo) | `200 {access, refresh}` |
| `POST` | `/api/auth/token/refresh/` | `{refresh}` | `200 {access, refresh}` |
| `POST` | `/api/auth/token/blacklist/` | `{refresh}` | `200 {}` |
| `GET` | `/api/auth/me/` | — | `200 {"user": {...}}` con cookie o `Bearer` |

Reglas implementadas:
- `access` dura 20 minutos; `refresh`, 7 días.
- Los refresh rotan en cada uso y el anterior queda en la lista negra. El
  logout de Flutter debe llamar a `blacklist/` y luego borrar los tokens locales.
- `/auth/token/` comparte con el login web el bloqueo persistente por cuenta e
  IP y agrega throttling de 10 peticiones por minuto.
- Un cambio de contraseña invalida los access y refresh tokens emitidos antes.
- El cliente debe hacer un solo refresh concurrente y reintentar las peticiones
  en cola.
- Nunca guardar tokens en `SharedPreferences`; usar `flutter_secure_storage`.
- Los endpoints de token no usan CSRF ni sesión; la web sigue usando cookie y
  CSRF como antes.

### 2.3 Usuario

```json
{
  "id": 1,
  "username": "admin",
  "nombre": "Administrador TI",
  "rol": "Administrador",
  "rolLabel": "Administrador",
  "email": "admin@ticontrol.local"
}
```

### 2.4 Mi perfil

- `GET /api/perfil/` devuelve exclusivamente los datos del usuario autenticado;
  cualquier parámetro para consultar otra cuenta se ignora. Incluye identidad,
  ficha laboral si está vinculada, métricas y actividad según el rol, además de
  equipos y solicitudes propias cuando corresponden.
- `PATCH /api/perfil/` permite cambiar solo `first_name`, `last_name` y `email`.
  Rechaza `username`, `rol`, estado, permisos y vínculo laboral con `400`.
- El cambio de contraseña usa los validadores de Django, exige la contraseña
  actual y mantiene activa la sesión desde la que se realiza el cambio.

---

## 3. Catálogos (solo administrador)

| Método | Ruta | Respuesta |
|---|---|---|
| `GET/POST` | `/api/areas/` | `[{id, nombre, activo}]` |
| `GET/POST` | `/api/empleados/` | `[{id, nombres, apellidos, documento, cargo, areaId, areaNombre, email, activo, nombreCompleto}]` |
| `GET` | `/api/tecnicos/` | `[{id, username, nombre, rol, rolLabel, email}]` |

---

## 4. Equipos

### 4.1 Objeto Equipo

```json
{
  "codigo": "TI-LAP-001",
  "tipo": "Laptop",
  "tipoCodigo": "LAPTOP",
  "marca": "Lenovo",
  "modelo": "ThinkPad T14",
  "serie": "SN-001",
  "fechaAdquisicion": "2026-01-15",
  "estado": "Operativo",
  "estadoCodigo": "OPERATIVO",
  "ubicacion": "Laboratorio 1",
  "observaciones": "",
  "disponible": true,
  "asignacionActiva": false,
  "descripcion": "Laptop Lenovo ThinkPad T14",
  "creadoEn": "2026-01-15T10:00:00-05:00",
  "actualizadoEn": "2026-01-15T10:00:00-05:00"
}
```

### 4.2 Endpoints

| Método | Ruta | Notas |
|---|---|---|
| `GET` | `/api/equipos/` | Array completo; admite paginación y filtros opt-in (`search`, `estado`, `tipo`). |
| `POST` | `/api/equipos/` | Solo admin. `409` si código/serie duplicados. |
| `GET` | `/api/equipos/<codigo>/` | Cualquier autenticado. Código en mayúsculas. |
| `PATCH/PUT` | `/api/equipos/<codigo>/` | Solo admin. |
| `GET` | `/api/equipos/disponibles/` | Solo admin. Operativos sin asignación activa. |

### 4.3 Escáner

`GET /api/escaner/<codigo>/` devuelve la ficha completa:

```json
{
  "equipo": { "...": "objeto Equipo" },
  "asignacionActiva": { "...": "objeto Asignación o null" },
  "historial": [{ "...": "objeto Mantenimiento" }]
}
```

`404` si el código no existe. No devuelve datos de equipos dados de baja de forma especial; el cliente debe revisar `estado`.

---

## 5. Asignaciones (solo administrador)

### 5.1 Objeto Asignación

```json
{
  "id": 10,
  "equipoCodigo": "TI-LAP-001",
  "empleadoId": 3,
  "fechaEntrega": "2026-02-01",
  "fechaPrevista": "2026-03-01",
  "fechaDevolucion": null,
  "obsEntrega": "",
  "obsDevolucion": "",
  "registradoPor": "admin",
  "registradoPorNombre": "Administrador TI",
  "devueltoPor": null,
  "devueltoPorNombre": null,
  "empleadoNombre": "Ana Pérez",
  "empleadoDetalle": { "...": "datos del empleado" },
  "areaNombre": "Sistemas",
  "equipoDescripcion": "Laptop Lenovo ThinkPad T14",
  "activa": true,
  "creadoEn": "2026-02-01T09:00:00-05:00",
  "actualizadoEn": "2026-02-01T09:00:00-05:00"
}
```

| Método | Ruta | Notas |
|---|---|---|
| `GET` | `/api/asignaciones/` | Historial completo. |
| `POST` | `/api/asignaciones/` | `409` si el equipo ya tiene asignación activa. |
| `GET` | `/api/asignaciones/<id>/` | Detalle. |
| `POST` | `/api/asignaciones/<id>/devolver/` | Cuerpo `{fechaDevolucion, obsDevolucion}`. |

---

## 6. Mantenimientos

### 6.1 Objeto Mantenimiento

```json
{
  "id": 20,
  "equipoCodigo": "TI-LAP-001",
  "tecnico": "tecnico",
  "tecnicoNombre": "Luis García",
  "fecha": "2026-03-10",
  "tipo": "Reparación",
  "tipoCodigo": "REPARACION",
  "descripcion": "Cambio de batería",
  "observaciones": "",
  "resultado": "Operativo",
  "resultadoCodigo": "OPERATIVO",
  "estadoAnterior": "En reparación",
  "estadoAnteriorCodigo": "EN_REPARACION",
  "estadoNuevo": "Operativo",
  "estadoNuevoCodigo": "OPERATIVO",
  "registradoPor": "admin",
  "registradoPorNombre": "Administrador TI",
  "equipoDescripcion": "Laptop Lenovo ThinkPad T14",
  "creadoEn": "2026-03-10T11:00:00-05:00",
  "actualizadoEn": "2026-03-10T11:00:00-05:00"
}
```

### 6.2 Endpoints

| Método | Ruta | Notas |
|---|---|---|
| `GET` | `/api/mantenimientos/` | Admin: todos. Técnico: propios/asignados. |
| `POST` | `/api/mantenimientos/` | Admin: cualquier técnico. Técnico: se fuerza `tecnico` al usuario. |
| `GET` | `/api/mantenimientos/<id>/` | **Solo GET.** Técnico ajeno: `404`. |

> No existe `PATCH` de mantenimiento. Si la app necesita editar una intervención, se debe agregar en una fase posterior con reglas de rol y auditoría; no forma parte de Fase 1.

Reglas de negocio:
- No se permite intervenir un equipo dado de baja.
- No se puede dar de baja un equipo con asignación activa.
- La fecha no puede ser futura.
- El resultado actualiza el estado del equipo y registra estado anterior/nuevo.

---

## 7. Estadísticas

`GET /api/estadisticas/` responde con `alcance: "administrador"` o `"tecnico"`.

### 7.1 Administrador

Incluye:
- `equipos`: total, operativos, reparación, baja, porcentaje, por tipo.
- `asignaciones`: disponibles, asignados, activas, devueltas, vencidas, porVencer, tasaDevolucion.
- `mantenimientos`: resumen + `recientes` + `porMes`.
- `areas`, `tecnicos`, `usuarios`, `actividad`.

### 7.2 Técnico

Incluye únicamente:
- `alcance: "tecnico"`.
- `equipos` (contexto general).
- `mantenimientos` (solo propios/asignados).
- `actividad` (lista de mantenimientos recientes).

No incluye `asignaciones`, `areas`, `tecnicos` ni `usuarios`. El modelo Flutter debe ser discriminado por `alcance` y tolerar campos ausentes.

---

## 8. Usuarios (solo administrador)

| Método | Ruta | Notas |
|---|---|---|
| `GET` | `/api/usuarios/` | Lista completa. |
| `POST` | `/api/usuarios/` | Crear; `password` obligatoria. |
| `GET` | `/api/usuarios/<username>/` | Detalle. |
| `PATCH` | `/api/usuarios/<username>/` | Rol, estado o contraseña; `username` inmutable. |

---

## 9. Paginación y filtros (implementado)

Los listados conservan el array completo para la web y ofrecen paginación
opt-in para Flutter:

- Sin parámetros: respuesta actual (array).
- Con `page` o `pageSize`: respuesta paginada `{count, next, previous, results}`.
- `page` empieza en 1; `pageSize` vale 20 por defecto y 100 como máximo. Una
  página fuera de rango responde `404`.
- Filtros implementados por listado:
  - Equipos: `search`, `estado`, `tipo`.
  - Asignaciones: `search`, `estado` (`ACTIVA` o `DEVUELTA`).
  - Mantenimientos: `search`, `tipo`, `resultado`, `tecnico`.
  - Solicitudes: `search`, `estado`, `prioridad`, `tecnico`.
  - Usuarios: `search`, `rol`.
  - Áreas, empleados, técnicos y “mis equipos”: `search`.
- Un valor de filtro enumerado inválido responde `400` con el parámetro
  afectado.
- La app Flutter debe usar paginación para listados grandes y la web puede
  seguir sin ella.
- Los parámetros y la forma condicional de la respuesta están documentados en
  OpenAPI.

---

## 10. Versionado y cambios

- Versión actual: **v0** sobre `/api/`.
- Cambios aditivos permitidos (nuevos campos opcionales).
- Cambios incompatibles: nueva versión `/api/v1/` o adaptación simultánea de web, Flutter y pruebas.
- El esquema OpenAPI ya documenta JWT (`SessionAuth` + `jwtAuth`), paginación y filtros; debe regenerarse y validarse en cada cambio del contrato.
- Definir si `/api/docs/`, `/api/redoc/` y `/api/schema/` serán públicos o restringidos en producción.

---

## 11. Pendientes de decisión

1. ID de aplicación/bundle de la UNP.
2. ¿iOS es objetivo? Requiere macOS.
3. ¿Escáner en Windows? `mobile_scanner` no soporta Windows.
4. ¿Offline es parte de la entrega?
5. ¿Render free es demo o producción?
