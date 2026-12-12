# Contrato de API — Control TI (v2.0.0)

**Estado:** Refactor de responsables sobre `Usuario` · 28/11/2026

**Fuente de verdad:** `ticontrol/apps/api/urls.py`, `serializers.py` y `views.py`

**Clientes:** web (`panel.html`, sesión + CSRF) y app Flutter (JWT con `Authorization: Bearer`)

> Este documento congela el contrato que ambos clientes deben respetar. La
> versión 2.0 elimina los recursos de áreas/empleados y sustituye
> `Asignacion.empleado` por `Asignacion.responsable`, una FK directa a `Usuario`.
> Los cambios incompatibles requieren actualizar web, Flutter y pruebas en el
> mismo cambio.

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
| `/facultades/` GET | Todas | Solo las que cubre | Su facultad |
| `/facultades/` POST/PATCH/PUT | Sí | `403` | `403` |
| `/tecnicos/` | Sí | `403` | `403` |
| `/areas/`, `/empleados/` | No existen | No existen | No existen |
| `/equipos/` GET | Todas | Solo sus facultades | Solo su facultad, en lectura |
| `/equipos/` POST/PATCH/PUT | Sí | `403` | `403` |
| `/equipos/disponibles/` | Sí | `403` | `403` |
| `/escaner/<codigo>/` | Sí | Solo sus facultades | Solo su facultad (`404` fuera de alcance) |
| `/asignaciones/` | Sí | `403` | `403` |
| `/mis-equipos/` | Asignaciones activas propias | Asignaciones activas propias | Asignaciones activas propias |
| `/solicitudes/` GET/POST/PATCH | Todas | Asignadas o pendientes de sus facultades | Propias; crea sobre equipos de su facultad |
| `/mantenimientos/` GET | Todos | Solo propios o registrados por él | `403` |
| `/mantenimientos/` POST | Para técnico que cubre la facultad | Solo para sí mismo y equipos de sus facultades | `403` |
| `/mantenimientos/<id>/` GET | Sí | Solo propios o registrados por él (`404` para ajenos) | `403` |
| `/estadisticas/` | Global, con filtro `facultad` | Inventario de sus facultades | Inventario de su facultad |
| `/estadisticas/facultades/` | Sí | `403` | `403` |
| `/auditoria/` | Bitácora consolidada y filtros | `403` | `403` |
| `/auditoria/usuarios/` y detalle/sesiones/actividad | Sí | `403` | `403` |
| `/usuarios/` | Sí | `403` | `403` |

> **Notas implementadas:** “propios/asignados” significa `tecnico == usuario` **o** `registrado_por == usuario`. Las solicitudes pendientes visibles para un técnico se limitan a sus facultades; una solicitud ya asignada sigue visible aunque se retire su cobertura. Solo el administrador puede confirmar `Dado de baja`. Una asignación nueva exige que equipo y responsable sean de la misma facultad activa y que el responsable sea un usuario activo con rol `SOLICITANTE`. “Mis equipos” filtra por `responsable == request.user`. Los equipos sin facultad solo son visibles para el administrador.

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

El login web y el login JWT aceptan usuario o correo y solo requieren
`username` y `password`; no existe `empleadoId` ni selección de empleado.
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
- Ambos tokens incluyen el claim `sid` con el ID de la sesión auditada. El
  backend lo usa para cerrar la sesión en el logout y relacionar cada evento.
- Flutter envía `X-Client: flutter`, `X-Client-Platform`, `X-Client-Version`,
  `X-Device-Name` y `X-Device-Os` para completar el origen y el dispositivo de
  la sesión. La web se identifica con el `User-Agent` y la cookie de sesión.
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
  "rol": "ADMIN",
  "rolLabel": "Administrador",
  "email": "admin@ticontrol.local",
  "facultadId": null,
  "facultadNombre": "",
  "facultades": []
}
```

### 2.4 Mi perfil

- `GET /api/perfil/` devuelve exclusivamente los datos del usuario autenticado;
  cualquier parámetro para consultar otra cuenta se ignora. Incluye identidad,
  facultad o coberturas, métricas y actividad según el rol, además de equipos y
  solicitudes propios cuando corresponden.
- `PATCH /api/perfil/` permite cambiar solo `first_name`, `last_name` y `email`.
  Rechaza `username`, `rol`, estado, permisos y facultades con `400`.
- El cambio de contraseña usa los validadores de Django, exige la contraseña
  actual y mantiene activa la sesión desde la que se realiza el cambio.

---

## 3. Catálogos y facultades

Las facultades se pueden leer con autenticación dentro del alcance del usuario; su escritura es exclusiva del administrador. El listado de técnicos también es exclusivo del administrador. No existen catálogos ni endpoints de áreas o empleados.

| Método | Ruta | Respuesta |
|---|---|---|
| `GET` | `/api/tecnicos/` | `[{id, username, nombre, rol, rolLabel, email, facultadId, facultadNombre, facultades}]` |
| `GET/POST` | `/api/facultades/` | `[{id, codigo, nombre, activo}]` |
| `GET/PATCH/PUT` | `/api/facultades/<id>/` | `{id, codigo, nombre, activo}` |

### 3.1 Facultades

- El administrador lista todas las facultades, activas e inactivas.
- El técnico lista únicamente las facultades que cubre; el solicitante, su facultad directa.
- Filtros de facultades: `search` por nombre y `activo=true/false` (también acepta `1`/`0`). El alcance por rol se aplica antes de cualquier filtro; no hay un parámetro `facultad` en este listado.
- El nombre es obligatorio y único sin distinguir mayúsculas, espacios repetidos ni acentos.
- `codigo` se genera automáticamente al crear la facultad: `F` más las iniciales de las palabras significativas, ignorando «Facultad» y conectores. Ejemplos: `Facultad de Ciencias` → `FC`; `Facultad de Ciencias Administrativas` → `FCA`.
- El código tiene un máximo de 20 caracteres. Si colisiona, recibe un sufijo numérico (`FC`, `FC2`, `FC3`). Es único, siempre se devuelve en mayúsculas y no puede escribirse ni editarse mediante la API.
- Cambiar el nombre no modifica el código. Las facultades existentes reciben código durante la migración `inventario.0003_facultad_codigo`.
- No existe `DELETE`: `activo=false` conserva equipos e historial.
- Las facultades inactivas no se aceptan para nuevas clasificaciones o coberturas.
- Un técnico nuevo debe indicar `facultadesIds` con al menos una facultad activa. Un solicitante nuevo debe indicar `facultadId` activa; la facultad vive en la cuenta y no existe `empleadoId`.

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
  "facultadId": 1,
  "facultadNombre": "Facultad de Ingeniería",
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
| `GET` | `/api/equipos/` | Admin: todos; técnico: sus facultades; solicitante: su facultad en lectura. Filtros `search`, `estado`, `tipo`, `facultad`. |
| `POST` | `/api/equipos/` | Solo admin. Exige `facultadId` activa. |
| `GET` | `/api/equipos/<codigo>/` | Solo dentro del alcance; `404` si es ajeno. Código en mayúsculas. |
| `PATCH/PUT` | `/api/equipos/<codigo>/` | Solo admin. No permite quitar facultad ni cambiarla con asignación activa. |
| `GET` | `/api/equipos/disponibles/` | Solo admin. Operativos sin asignación activa; admite `facultad`. |

La facultad es obligatoria para equipos nuevos. Los registros heredados sin clasificar se conservan como `facultadId: null` y solo aparecen para el administrador. El filtro `facultad` siempre restringe el queryset ya autorizado; nunca amplía el alcance.

### 4.3 Escáner

`GET /api/escaner/<codigo>/` devuelve la ficha completa:

```json
{
  "equipo": { "...": "objeto Equipo" },
  "asignacionActiva": { "...": "objeto Asignación o null" },
  "historial": [{ "...": "objeto Mantenimiento" }]
}
```

`404` si el código no existe **o pertenece a una facultad fuera del alcance del usuario**. No devuelve datos de equipos dados de baja de forma especial; el cliente debe revisar `estado`.

---

## 5. Asignaciones (solo administrador)

### 5.1 Objeto Asignación

```json
{
  "id": 10,
  "equipoCodigo": "TI-LAP-001",
  "responsableId": 3,
  "fechaEntrega": "2026-02-01",
  "fechaPrevista": "2026-03-01",
  "fechaDevolucion": null,
  "obsEntrega": "",
  "obsDevolucion": "",
  "registradoPor": "admin",
  "registradoPorNombre": "Administrador TI",
  "devueltoPor": null,
  "devueltoPorNombre": null,
  "responsableNombre": "Ana Pérez",
  "responsableUsername": "ana.perez",
  "responsableDetalle": "Ana Pérez · ana.perez",
  "equipoDescripcion": "Laptop Lenovo ThinkPad T14",
  "facultadId": 1,
  "facultadNombre": "Facultad de Ingeniería",
  "activa": true,
  "creadoEn": "2026-02-01T09:00:00-05:00",
  "actualizadoEn": "2026-02-01T09:00:00-05:00"
}
```

| Método | Ruta | Notas |
|---|---|---|
| `GET` | `/api/asignaciones/` | Historial completo para admin; filtros `search`, `estado`, `facultad`. |
| `POST` | `/api/asignaciones/` | Exige equipo operativo y `responsableId`: usuario activo con rol `SOLICITANTE` y la misma facultad activa que el equipo. `409` si ya existe asignación activa. |
| `GET` | `/api/asignaciones/<id>/` | Detalle. |
| `POST` | `/api/asignaciones/<id>/devolver/` | Cuerpo `{fechaDevolucion, obsDevolucion}`. |

`responsableId` es obligatorio al crear y apunta directamente a `Usuario`. Al
guardar una asignación nueva se copia el nombre completo del responsable en
`responsableNombre`; ese nombre histórico no cambia al editar la cuenta.
`responsableUsername` es `null` si no hay cuenta vinculada. Las asignaciones
migradas cuya ficha de empleado no tenía usuario conservan
`responsableId: null` y `responsableNombre`; solo pueden aparecer en respuestas
de lectura, nunca como alternativa para crear una asignación.
`responsableDetalle` es una cadena (`"nombre · username"`, o
`"nombre · Sin cuenta"`), no un objeto.

---

## 6. Mantenimientos

### 6.1 Objeto Mantenimiento

```json
{
  "id": 20,
  "equipoCodigo": "TI-LAP-001",
  "facultadId": 1,
  "facultadNombre": "Facultad de Ingeniería",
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
| `GET` | `/api/mantenimientos/` | Admin: todos. Técnico: solo propios o registrados por él. Filtro `facultad`. |
| `POST` | `/api/mantenimientos/` | El técnico debe cubrir la facultad del equipo. Admin: solo técnicos que cubran esa facultad. |
| `GET` | `/api/mantenimientos/<id>/` | **Solo GET.** Técnico ajeno: `404`. |

> No existe `PATCH` de mantenimiento. Si la app necesita editar una intervención, se debe agregar en una fase posterior con reglas de rol y auditoría; no forma parte de Fase 1.

Reglas de negocio:
- No se permite intervenir un equipo dado de baja.
- No se puede dar de baja un equipo con asignación activa.
- La fecha no puede ser futura.
- El equipo debe tener facultad y el técnico debe cubrirla.
- El resultado actualiza el estado del equipo y registra estado anterior/nuevo.

---

## 7. Estadísticas

`GET /api/estadisticas/` responde con `alcance: "administrador"`, `"tecnico"` o `"solicitante"`. Los dos primeros aceptan `facultad=<id>` para intersectar su alcance autorizado.

### 7.1 Administrador

Incluye:
- `equipos`: total, operativos, reparación, baja, porcentaje, por tipo.
- `asignaciones`: disponibles, asignados, activas, devueltas, vencidas, porVencer, tasaDevolucion.
- `mantenimientos`: resumen + `recientes` + `porMes`.
- `responsables`, `tecnicos`, `usuarios`, `actividad`.

`GET /api/estadisticas/facultades/` es exclusivo del administrador y devuelve una fila por facultad:

```json
[
  {
    "facultadId": 1,
    "facultadCodigo": "FI",
    "facultadNombre": "Facultad de Ingeniería",
    "activo": true,
    "total": 5,
    "operativos": 3,
    "enMantenimiento": 1,
    "dadosDeBaja": 1,
    "disponibles": 2
  }
]
```

`enMantenimiento` cuenta el estado interno `EN_REPARACION`. Si existen equipos sin clasificar, se agrega una fila con `facultadId: null`, `facultadCodigo: null` y `facultadNombre: "Sin facultad"`.

### 7.2 Técnico

Incluye únicamente:
- `alcance: "tecnico"`.
- `equipos` (solo sus facultades).
- `mantenimientos` (solo propios o registrados por el técnico).
- `actividad` (lista de mantenimientos recientes dentro del alcance).

No incluye `asignaciones`, `responsables`, `tecnicos` ni `usuarios`. Un técnico sin cobertura recibe totales en cero.

### 7.3 Solicitante

Incluye:
- `alcance: "solicitante"`.
- `equiposAsignados`: sus asignaciones activas.
- `inventario`: `total`, `operativos`, `enMantenimiento` y `dadosDeBaja` de su facultad.
- `solicitudes`: totales personales por estado.
- `recientes`: sus solicitudes recientes.

El modelo Flutter debe discriminarse por `alcance` y tolerar campos ausentes.

---

## 8. Usuarios (solo administrador)

| Método | Ruta | Notas |
|---|---|---|
| `GET` | `/api/usuarios/` | Lista completa; filtros `search`, `rol`, `facultad`. |
| `POST` | `/api/usuarios/` | Crear; `password` obligatoria. Técnico: `facultadesIds` obligatorio. Solicitante: `facultadId` obligatoria. |
| `GET` | `/api/usuarios/<username>/` | Detalle. |
| `PATCH` | `/api/usuarios/<username>/` | Rol, estado, contraseña, facultad del solicitante y coberturas; `username` inmutable. |

Las respuestas incluyen `facultadId`, `facultadNombre` y `facultades: [{id, codigo, nombre, activo}]`. La escritura usa `facultadId` solo para solicitantes y `facultadesIds: [1, 2]` solo para técnicos. Un técnico debe conservar al menos una facultad activa; `facultadesIds: []` se rechaza. Un solicitante requiere facultad directa. Al cambiar a administrador o solicitante se eliminan las coberturas; al abandonar el rol solicitante se limpia `facultadId`. Una facultad inactiva ya asignada se conserva si no se modifica. No existe `empleadoId`.

### 8.1 Auditoría de actividad (solo administrador)

| Método | Ruta | Notas |
|---|---|---|
| `GET` | `/api/auditoria/usuarios/` | Usuarios con último acceso, IP, dispositivo, sesiones activas y acciones. Filtros `search`, `rol`, `activo`, `desde`, `hasta`, `page`, `pageSize`. |
| `GET` | `/api/auditoria/usuarios/<username>/` | Detalle del usuario y resumen de sesiones/actividad. Registra un evento `CONSULTAR`. |
| `GET` | `/api/auditoria/usuarios/<username>/sesiones/` | Sesiones paginadas. Filtros `estado` (`ACTIVA`, `CERRADA`, `EXPIRADA`), `origen`, `desde`, `hasta`. |
| `GET` | `/api/auditoria/usuarios/<username>/actividad/` | Actividad paginada. Filtros `modulo`, `accion`, `resultado`, `desde`, `hasta`. |

El listado responde `{count, next, previous, results, resumen}`; `resumen`
incluye `totalUsuarios`, `conSesionActiva` y `accionesPeriodo`. Cada usuario
incluye `username`, `nombre`, `email`, `rol`, `rolLabel`, `facultad`, `activo`,
`ultimoAcceso`, `ultimaActividad`, `ultimaIp`, `ultimoDispositivo`,
`sesionesActivas`, `acciones`, `ultimaAccion` y `fechaRegistro` en el detalle.

Las sesiones exponen `id`, `iniciadaEn`, `ultimaActividad`, `cerradaEn`,
`duracionSegundos`, `ip`, `origen`, `origenLabel`, `dispositivo`, `navegador`,
`sistemaOperativo`, `appVersion`, `estado`, `motivoCierre` y
`motivoCierreLabel`. Los eventos exponen `fecha`, `modulo`, `moduloLabel`,
`accion`, `accionLabel`, `referencia`, `detalle`, `resultado`,
`resultadoLabel`, `ip`, `dispositivo`, `sesionId` y `duracionMs`.

Reglas:
- Solo el administrador accede; otro rol recibe `403`. Un `username`
  desconocido recibe `404`; la búsqueda no distingue mayúsculas.
- Se auditan inicios de sesión web y JWT, fallos y bloqueos de login, logout,
  cambio de contraseña, edición de perfil y las mutaciones de equipos,
  asignaciones, devoluciones, mantenimientos, solicitudes, usuarios y
  facultades. La consulta del detalle de auditoría también deja evidencia.
- La retención es de 180 días por defecto
  (`AUDITORIA_RETENCION_DIAS`). El comando
  `python manage.py limpiar_auditoria` elimina eventos y sesiones cerradas
  antiguas; `python manage.py cerrar_sesiones_expiradas` cierra sesiones
  vencidas.
- Un cambio de contraseña cierra las demás sesiones del usuario. El logout JWT
  usa `blacklist/` y cierra la sesión asociada al claim `sid`.
- Cada sesión web guarda su expiración de servidor. Un nuevo inicio de sesión
  en el mismo navegador cierra la sesión anterior con motivo `REEMPLAZADA`.

---

## 9. Solicitudes

| Método | Ruta | Notas |
|---|---|---|
| `GET` | `/api/solicitudes/` | Admin: todas. Técnico: asignadas o pendientes de sus facultades. Solicitante: propias. Filtros `search`, `estado`, `prioridad`, `tecnico`, `facultad`. |
| `POST` | `/api/solicitudes/` | Admin: cualquier equipo de su alcance. Solicitante: equipos de su facultad directa. Técnico: `403`. |
| `GET/PATCH` | `/api/solicitudes/<id>/` | Según alcance y transiciones del rol; un técnico ajeno recibe `404`. |

Reglas para solicitudes nuevas del rol Solicitante:

- La cuenta debe tener `facultadId`; el equipo debe pertenecer a esa misma
  facultad y no puede estar `DADO_DE_BAJA`.
- No exige una asignación activa ni que el equipo esté disponible.
  Puede reportar equipos `OPERATIVO` y `EN_REPARACION`.
- `estado`, `tecnicoAsignado` y `mantenimiento` enviados por el cliente se
  ignoran: siempre se crea `PENDIENTE`, sin técnico y sin mantenimiento.
- El servidor vuelve a validar la facultad dentro de la transacción de
  creación, después de bloquear el equipo.
- Los técnicos que cubren la facultad ven la solicitud pendiente y pueden
  tomarla. Un técnico de otra facultad no puede verla ni gestionarla.
- El administrador ve todas las solicitudes y solo puede asignar técnicos que
  cubran la facultad del equipo.

`GET /api/mis-equipos/` devuelve únicamente asignaciones activas con
`responsable=request.user`; no se amplía por compartir facultad ni por crear una
solicitud. Crear una solicitud no modifica el estado del equipo ni genera
notificaciones automáticas.

---

## 10. Paginación y filtros (implementado)

Los listados conservan el array completo para la web y ofrecen paginación
opt-in para Flutter:

- Sin parámetros: respuesta actual (array).
- Con `page` o `pageSize`: respuesta paginada `{count, next, previous, results}`.
- `page` empieza en 1; `pageSize` vale 20 por defecto y 100 como máximo. Una
  página fuera de rango responde `404`.
- Filtros implementados por listado:
  - Equipos: `search`, `estado`, `tipo`, `facultad`.
  - Asignaciones: `search`, `estado` (`ACTIVA` o `DEVUELTA`), `facultad`.
  - Mantenimientos: `search`, `tipo`, `resultado`, `tecnico`, `facultad`.
  - Solicitudes: `search`, `estado`, `prioridad`, `tecnico`, `facultad`.
  - Usuarios: `search`, `rol`, `facultad` (facultad directa del solicitante o cobertura del técnico).
  - Auditoría de usuarios: `search`, `rol`, `activo`, `desde`, `hasta`.
  - Sesiones auditadas: `estado`, `origen`, `desde`, `hasta`.
  - Actividad auditada: `modulo`, `accion`, `resultado`, `desde`, `hasta`.
  - Facultades: `search`, `activo`.
  - Técnicos: `search`, `facultad` (cobertura del técnico).
  - “Mis equipos”: `search`.
- Un valor de filtro enumerado inválido responde `400` con el parámetro
  afectado. `facultad` debe ser un ID numérico y siempre se combina con el
  queryset autorizado del rol; un ID sin resultados no amplía el alcance.
- La app Flutter debe usar paginación para listados grandes y la web puede
  seguir sin ella.
- Los parámetros y la forma condicional de la respuesta están documentados en
  OpenAPI.

---

## 11. Versionado y cambios

- Versión actual: **v2.0.0** sobre `/api/`. Los cambios de esta versión se
  aplicaron de forma coordinada a web, Flutter y pruebas.
- Cambios incompatibles de v2.0: se eliminan `Area`, `Empleado`,
  `Usuario.empleado`, `/api/areas/` y `/api/empleados/`;
  `Asignacion.empleado` pasa a `Asignacion.responsable` (FK a `Usuario`) y
  `empleadoId` desaparece de usuarios, login y asignaciones. Las respuestas de
  asignación usan `responsableId`, `responsableNombre`,
  `responsableUsername` y `responsableDetalle`.
- Las asignaciones históricas sin cuenta conservan `responsableId: null` y su
  nombre histórico; las nuevas exigen un solicitante activo de la misma
  facultad que el equipo.
- Cambios aditivos permitidos (nuevos campos opcionales). Otros cambios
  incompatibles requieren adaptación simultánea de web, Flutter y pruebas.
- El esquema OpenAPI ya documenta JWT (`SessionAuth` + `jwtAuth`), paginación y filtros; debe regenerarse y validarse en cada cambio del contrato. `python ticontrol/scripts/check_flutter_api_parity.py` comprueba que las rutas usadas por Flutter sigan documentadas.
- En Render, `DJANGO_SERVE_API_DOCS=False` hace que `/api/docs/`,
  `/api/redoc/` y `/api/schema/` respondan `404`. Generar y validar el esquema
  en CI o en un entorno de desarrollo.

---

## 12. Pendientes de decisión

1. ¿iOS es objetivo? Requiere macOS.
2. ¿Escáner en Windows? `mobile_scanner` no soporta Windows.
3. ¿Offline es parte de la entrega?
4. ¿Render free es demo o producción?
