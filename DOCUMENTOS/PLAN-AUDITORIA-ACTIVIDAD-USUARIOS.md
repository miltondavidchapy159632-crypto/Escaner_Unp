[[Bienvenido]]

# Plan: auditoría de actividad y detalle de usuarios

> **Estado vigente:** el administrador ya puede consultar el detalle de un
> usuario, sus sesiones y sus acciones desde Auditoría. El diseño y los
> criterios siguientes conservan el alcance de la propuesta. La aceptación
> en dispositivos físicos se registra en el [acta](ACTA-ACEPTACION.md).
>
> **Fecha:** 2026-12-04.  
> **Alcance:** backend Django, panel web y app Flutter.  
> **Objetivo:** agregar un botón **Ver** en Auditoría para consultar, por usuario, sus datos, inicios/cierres de sesión, dispositivo/IP y acciones realizadas en el sistema.

---

## 1. Resumen ejecutivo

La auditoría actual permite consultar movimientos de equipos, asignaciones, devoluciones, mantenimientos, solicitudes y usuarios, pero **no registra de forma persistente quién inició sesión, desde qué dispositivo lo hizo, cuándo salió ni qué acciones ejecutó**.

La propuesta es incorporar una bitácora real de actividad:

1. Un registro de **sesiones** por usuario, con origen (web/Flutter), IP, navegador, sistema operativo, dispositivo, inicio, última actividad y cierre.
2. Un registro de **eventos de actividad**, asociado a la sesión y al usuario, con módulo, acción, referencia, resultado y detalle.
3. Una vista administrativa **Usuarios y actividad**, con un botón **Ver** por cada usuario.
4. Un detalle con tres pestañas: **Datos**, **Sesiones** y **Actividad**.
5. El mismo flujo en el panel web y en Flutter, respetando el diseño nativo de cada cliente.

El endpoint actual `GET /api/auditoria/` se conserva para no romper la web ni Flutter. La nueva información se expone mediante endpoints nuevos y compatibles.

---

## 2. Situación actual

### 2.1 Lo que ya existe

| Componente | Estado actual |
|---|---|
| Auditoría web | Sección `auditoria` en `ticontrol/templates/panel.html`, con tabla y filtros en `ticontrol/static/js/auditoria.js`. |
| Auditoría Flutter | `AuditoriaScreen` con filtros, tarjetas, resumen y paginación. |
| API de auditoría | `GET /api/auditoria/` en `ticontrol/apps/api/views.py`, solo para administradores. |
| Eventos mostrados | Se generan en memoria recorriendo equipos, asignaciones, devoluciones, mantenimientos, solicitudes y usuarios. |
| Login web | `POST /api/auth/login/`, con sesión Django y CSRF. |
| Login Flutter | `POST /api/auth/token/`, con JWT y refresh token. |
| Logout web | `POST /api/auth/logout/`. |
| Logout Flutter | `POST /api/auth/token/blacklist/`. |
| Datos de usuario | `Usuario` tiene nombre, correo, rol, facultad, estado, `last_login`, pero no dispositivo ni historial de sesiones. |
| Intentos fallidos | Existe `IntentoLogin` para bloqueo por cuenta/IP, pero no es una bitácora visible de accesos. |

### 2.2 Limitaciones

- El endpoint actual **no lee una tabla de auditoría**: reconstruye eventos a partir de fechas `creado_en`/`actualizado_en`.
- No registra inicios ni cierres de sesión.
- No registra IP, navegador, sistema operativo ni dispositivo.
- No registra acciones que no cambian una entidad, como cambiar contraseña, actualizar perfil o consultar información sensible.
- No existe una relación entre una acción y la sesión desde la que se hizo.
- No hay un botón **Ver** para profundizar por usuario.
- La auditoría actual no distingue entre web y Flutter.

---

## 3. Objetivo y alcance

### 3.1 Objetivo funcional

Como administrador, quiero abrir **Auditoría → Usuarios y actividad**, pulsar **Ver** en un usuario y consultar:

- Sus datos personales y de cuenta.
- Todos sus inicios y cierres de sesión.
- La IP y el dispositivo usado en cada sesión.
- Las acciones que realizó, con fecha, módulo, referencia y resultado.
- Su última actividad y sus sesiones activas.

### 3.2 Historias de usuario

1. **Como administrador**, quiero ver una lista de usuarios con su último acceso, último dispositivo y cantidad de acciones.
2. **Como administrador**, quiero pulsar **Ver** y revisar los datos de la cuenta sin acceder a contraseñas ni tokens.
3. **Como administrador**, quiero ver si el usuario entró desde Chrome/Windows, desde la app Android o desde Flutter Windows.
4. **Como administrador**, quiero ver la hora de entrada, la hora de salida y la duración de cada sesión.
5. **Como administrador**, quiero ver las acciones del usuario ordenadas de más reciente a más antigua.
6. **Como administrador**, quiero filtrar la actividad por módulo, acción y rango de fechas.
7. **Como administrador**, quiero que un técnico o solicitante no pueda acceder a esta información.
8. **Como usuario del sistema**, no quiero que se registren contraseñas, tokens ni cuerpos completos de solicitudes.

### 3.3 Fuera de alcance inicial

- Reemplazar el endpoint actual de auditoría o borrar sus datos.
- Grabar video, capturas de pantalla o contenido de formularios.
- Registrar cada lectura de listados o cada clic de navegación.
- Mostrar la actividad a usuarios no administradores.
- Implementar firma digital o inmutabilidad criptográfica de la bitácora.
- Exportar la actividad a CSV en la primera fase; puede añadirse después.

---

## 4. Decisiones de diseño

### 4.1 Separar sesiones de eventos

Se usarán dos entidades:

- **Sesión**: una entrada y una salida, con dispositivo, IP y duración.
- **Evento de actividad**: una acción concreta dentro de una sesión.

Esto evita repetir los datos del dispositivo en cada acción y permite mostrar primero un resumen de sesiones y luego el detalle de lo ocurrido.

### 4.2 Mantener la auditoría actual

`GET /api/auditoria/` seguirá existiendo para la tabla actual de movimientos. Los nuevos endpoints se enfocarán en usuarios, sesiones y actividad. Así no se rompe la web ni la app Flutter ya publicada.

### 4.3 Registrar acciones de negocio, no todas las peticiones

Se registrarán:

- Inicios, cierres y fallos de login.
- Cambios de contraseña y de perfil.
- Altas y modificaciones de equipos, usuarios, facultades, asignaciones, devoluciones, mantenimientos y solicitudes.
- Consultas o exportaciones sensibles, si se decide activarlas.

No se registrarán por defecto los `GET` de listados y fichas, para evitar ruido y crecimiento innecesario. La decisión queda configurable si más adelante se necesita un modo “todo”.

### 4.4 La auditoría no debe tumbar la operación principal

Si falla la escritura de un evento, la operación de negocio debe continuar. El error se registrará en el log del servidor y se mostrará una alerta técnica, pero no se perderá la operación del usuario.

Para login/logout, se intentará registrar siempre; si falla, el acceso no se bloqueará por ese motivo.

### 4.5 Privacidad y mínimo privilegio

- La información será visible solo para administradores.
- No se guardarán contraseñas, tokens JWT, cookies, CSRF ni cuerpos completos de peticiones.
- La IP y el `User-Agent` se consideran datos de auditoría y se mostrarán solo en la vista administrativa.
- Se definirá una retención configurable; valor inicial recomendado: **180 días**.

---

## 5. Arquitectura propuesta

### 5.1 Flujo general

```text
Login web / Login JWT
        │
        ▼
Crear SesionUsuario
        │
        ▼
Acción del usuario (equipo, asignación, perfil, etc.)
        │
        ▼
Registrar EventoActividad ──► asociado a usuario + sesión + dispositivo
        │
        ▼
GET /api/auditoria/usuarios/<username>/...
        │
        ▼
Panel web: botón Ver ──► modal con Datos / Sesiones / Actividad
App Flutter: botón Ver ──► pantalla de detalle
```

### 5.2 Nueva app de Django

Crear una app dedicada:

```text
ticontrol/apps/auditoria/
├── __init__.py
├── admin.py
├── apps.py
├── authentication.py
├── device.py
├── middleware.py
├── models.py
├── services.py
├── urls.py
├── views.py
├── management/
│   └── commands/
│       └── cerrar_sesiones_expiradas.py
├── migrations/
│   └── 0001_initial.py
└── tests.py
```

Agregar `"apps.auditoria"` a `INSTALLED_APPS`.

> Alternativa más pequeña: poner los modelos en `apps/usuarios`. Se recomienda una app separada porque la actividad cruza todos los módulos y no pertenece solo a usuarios.

---

## 6. Modelo de datos

### 6.1 `SesionUsuario`

Representa una entrada y salida del sistema.

| Campo | Tipo | Descripción |
|---|---|---|
| `id` | BigAutoField | Identificador. |
| `usuario` | FK a `Usuario`, `SET_NULL`, nullable | Usuario autenticado. |
| `usuario_username` | CharField(150) | Copia histórica del username. |
| `usuario_nombre` | CharField(255) | Copia histórica del nombre. |
| `origen` | CharField con choices | `WEB`, `FLUTTER_ANDROID`, `FLUTTER_WINDOWS`, `FLUTTER_WEB`, `API`, `DESCONOCIDO`. |
| `session_key` | CharField(64), blank, indexado | Clave de sesión Django para web. |
| `jwt_jti` | CharField(64), blank, indexado | Identificador del refresh token para JWT. |
| `ip` | GenericIPAddressField, nullable | IP del cliente. |
| `user_agent` | TextField, blank | User-Agent recibido. |
| `dispositivo` | CharField(120), blank | Modelo o nombre legible del dispositivo. |
| `sistema_operativo` | CharField(80), blank | Ejemplo: Android 14, Windows 11. |
| `navegador` | CharField(80), blank | Ejemplo: Chrome 131, app Flutter. |
| `app_version` | CharField(40), blank | Versión de la app o del cliente. |
| `iniciada_en` | DateTimeField | Fecha/hora de login. |
| `ultima_actividad` | DateTimeField | Última petición o acción registrada. |
| `expira_en` | DateTimeField, nullable | Expiración de la sesión o refresh token. |
| `cerrada_en` | DateTimeField, nullable | Fecha/hora de logout o expiración. |
| `motivo_cierre` | CharField con choices | `LOGOUT`, `EXPIRADA`, `REVOCADA`, `CAMBIO_PASSWORD`, `ADMINISTRATIVA`. |
| `activa` | BooleanField | Indicador rápido de sesión vigente. |
| `metadata` | JSONField | Datos auxiliares no sensibles. |

Índices recomendados:

- `(usuario, iniciada_en)`
- `(usuario, activa)`
- `(session_key)`
- `(jwt_jti)`
- `(ip)`
- `(iniciada_en)`

Restricciones:

- `session_key` único cuando no esté vacío.
- `jwt_jti` único cuando no esté vacío.

### 6.2 `EventoActividad`

Representa una acción concreta.

| Campo | Tipo | Descripción |
|---|---|---|
| `id` | BigAutoField | Identificador. |
| `usuario` | FK a `Usuario`, `SET_NULL`, nullable | Autor de la acción. |
| `usuario_username` | CharField(150) | Copia histórica. |
| `usuario_nombre` | CharField(255) | Copia histórica. |
| `sesion` | FK a `SesionUsuario`, `SET_NULL`, nullable | Sesión relacionada. |
| `fecha` | DateTimeField, indexado | Fecha/hora del evento. |
| `modulo` | CharField con choices | `AUTH`, `PERFIL`, `EQUIPO`, `ASIGNACION`, `DEVOLUCION`, `MANTENIMIENTO`, `SOLICITUD`, `USUARIO`, `FACULTAD`, `AUDITORIA`, `SISTEMA`. |
| `accion` | CharField con choices | Código estable, por ejemplo `LOGIN`, `LOGOUT`, `CREAR`, `ACTUALIZAR`, `ASIGNAR`, `DEVOLVER`, `REGISTRAR`, `CAMBIO_PASSWORD`. |
| `accion_label` | CharField(120) | Texto legible para la interfaz. |
| `referencia` | CharField(160), blank | Código de equipo, username, número de solicitud, etc. |
| `detalle` | TextField, blank | Descripción breve y segura. |
| `objeto_tipo` | CharField(80), blank | Modelo afectado. |
| `objeto_id` | CharField(64), blank | Identificador del objeto. |
| `resultado` | CharField con choices | `EXITO`, `FALLO`, `BLOQUEADO`. |
| `ip` | GenericIPAddressField, nullable | IP del cliente al momento de la acción. |
| `dispositivo` | CharField(120), blank | Resumen del dispositivo. |
| `metadata` | JSONField | Datos auxiliares allowlisted. |
| `duracion_ms` | PositiveIntegerField, nullable | Duración opcional de la operación. |

Índices recomendados:

- `(usuario, fecha)`
- `(sesion, fecha)`
- `(modulo, fecha)`
- `(accion, fecha)`
- `(resultado, fecha)`

### 6.3 Catálogo inicial de eventos

| Módulo | Acción | Cuándo se registra | Referencia |
|---|---|---|---|
| `AUTH` | `LOGIN` | Login web o JWT exitoso. | `username` |
| `AUTH` | `LOGIN_FALLIDO` | Credenciales incorrectas. | Identificador intentado |
| `AUTH` | `LOGIN_BLOQUEADO` | Intento durante bloqueo. | Identificador intentado |
| `AUTH` | `LOGOUT` | Logout web o blacklist JWT. | `username` |
| `AUTH` | `CAMBIO_PASSWORD` | Cambio de contraseña exitoso. | `username` |
| `PERFIL` | `ACTUALIZAR` | Cambio de datos propios. | `username` |
| `EQUIPO` | `CREAR` | Alta de equipo. | Código de equipo |
| `EQUIPO` | `ACTUALIZAR` | Edición de equipo. | Código de equipo |
| `ASIGNACION` | `CREAR` | Nueva asignación. | Código de equipo |
| `ASIGNACION` | `DEVOLVER` | Devolución registrada. | Código de equipo |
| `MANTENIMIENTO` | `REGISTRAR` | Nuevo mantenimiento. | Código de equipo |
| `SOLICITUD` | `CREAR` | Nueva solicitud. | `#id` |
| `SOLICITUD` | `ACTUALIZAR` | Cambio de estado o técnico. | `#id` |
| `USUARIO` | `CREAR` | Alta de usuario. | `username` |
| `USUARIO` | `ACTUALIZAR` | Edición de usuario. | `username` |
| `FACULTAD` | `CREAR` | Alta de facultad. | Nombre/código |
| `FACULTAD` | `ACTUALIZAR` | Edición de facultad. | Nombre/código |
| `AUDITORIA` | `CONSULTAR` | Apertura del detalle de un usuario. | `username` |
| `AUDITORIA` | `EXPORTAR` | Exportación CSV, si se implementa. | Filtros aplicados |
| `SISTEMA` | `SESION_EXPIRADA` | Cierre automático por expiración. | `username` |

No se guardará el valor de campos sensibles. Para equipos se puede guardar `campos_modificados` como lista de nombres; para usuarios, nunca contraseña, tokens ni hash.

---

## 7. Captura de sesiones y eventos

### 7.1 Login web

En `login_api`:

1. Autenticar y llamar a `login(request, user)`.
2. Crear `SesionUsuario` con:
   - `origen=WEB`
   - `session_key=request.session.session_key`
   - IP, User-Agent y dispositivo detectados.
   - `expira_en` según `request.session.get_expiry_age()`.
3. Registrar evento `AUTH/LOGIN`.
4. Si falla la creación de la sesión, no impedir el login; registrar el error en logs.

### 7.2 Logout web

En `logout_api`:

1. Localizar la sesión por `request.session.session_key`.
2. Marcar `cerrada_en`, `activa=False`, `motivo_cierre=LOGOUT`.
3. Registrar evento `AUTH/LOGOUT`.
4. Ejecutar `logout(request)`.

### 7.3 Login JWT

En `TokenObtainPairSerializer`:

1. Después de `super().validate(attrs)`, crear `SesionUsuario` con `jwt_jti` del refresh token.
2. Añadir un claim `sid` con el ID de la sesión a los tokens de acceso y refresh.
3. Registrar `AUTH/LOGIN`.
4. Guardar `origen`, dispositivo e IP a partir de las cabeceras del cliente.

El claim `sid` permite asociar cada acción JWT a su sesión sin cambiar la forma en que Flutter guarda los tokens.

### 7.4 Refresh y logout JWT

- En `TokenRefreshSerializer`, conservar el claim `sid`, actualizar `ultima_actividad` y la expiración.
- En `TokenBlacklistView`, antes de invalidar el refresh, localizar la sesión por `sid`/`jti`; después del blacklist, marcarla cerrada y registrar `AUTH/LOGOUT`.
- Si el token no tiene `sid` (tokens emitidos antes del cambio), registrar el evento sin sesión y no romper la operación.

### 7.5 Autenticación JWT con sesión

Crear `AuditoriaJWTAuthentication` que herede de `JWTAuthentication`:

1. Llame a `super().authenticate(request)`.
2. Lea el claim `sid`.
3. Cargue la `SesionUsuario` activa y asígnela a `request.audit_session`.
4. Actualice `ultima_actividad` como máximo una vez por minuto para evitar escrituras excesivas.

Reemplazar la clase JWT en `REST_FRAMEWORK["DEFAULT_AUTHENTICATION_CLASSES"]` por esta versión auditada.

### 7.6 Acciones de negocio

Agregar llamadas explícitas a un servicio común después de cada operación exitosa:

```python
registrar_evento(
    request,
    modulo="EQUIPO",
    accion="ACTUALIZAR",
    referencia=equipo.codigo_identificacion,
    detalle="Se actualizaron datos del equipo.",
    objeto=equipo,
    metadata={"campos_modificados": ["marca", "modelo"]},
)
```

Puntos mínimos a instrumentar:

| Archivo / vista | Acción |
|---|---|
| `apps/api/views.py` → `login_api` | Login web |
| `apps/api/views.py` → `logout_api` | Logout web |
| `apps/api/views.py` → `cambiar_password_api` | Cambio de contraseña |
| `apps/api/views.py` → `perfil_api` (PATCH) | Actualización de perfil |
| `apps/api/views.py` → `equipos_api` (POST) | Alta de equipo |
| `apps/api/views.py` → `equipo_detalle_api` (PATCH/PUT) | Edición de equipo |
| `apps/api/views.py` → `asignaciones_api` (POST) | Nueva asignación |
| `apps/api/views.py` → `devolver_asignacion_api` | Devolución |
| `apps/api/views.py` → `mantenimientos_api` (POST) | Mantenimiento |
| `apps/api/views.py` → `solicitudes_api` (POST) | Nueva solicitud |
| `apps/api/views.py` → `solicitud_detalle_api` (PATCH) | Actualización de solicitud |
| `apps/api/views.py` → `usuarios_api` (POST) | Alta de usuario |
| `apps/api/views.py` → `usuario_detalle_api` (PATCH) | Edición de usuario |
| `apps/api/views.py` → `facultades_api` (POST/PATCH) | Facultades |
| `apps/api/jwt_auth.py` | Login, refresh y logout JWT |

La instrumentación debe hacerse después de confirmar la operación y antes de devolver la respuesta. Para operaciones dentro de una transacción, usar el mismo `atomic()` o registrar en `on_commit`; la decisión final se tomará al implementar.

### 7.7 Detección de dispositivo e IP

Crear `apps/auditoria/device.py` con una función única:

```python
def datos_cliente(request) -> dict:
    return {
        "ip": ip_cliente(request),
        "user_agent": user_agent(request),
        "origen": origen_cliente(request),
        "dispositivo": dispositivo_legible(request),
        "sistema_operativo": sistema_operativo(request),
        "navegador": navegador(request),
        "app_version": request.headers.get("X-Client-Version", ""),
    }
```

Reglas:

- **Web:** usar `User-Agent`, `Accept-Language` y `REMOTE_ADDR`.
- **Flutter Android/Windows:** enviar cabeceras propias desde `ApiClient`.
- **Proxy:** usar `X-Forwarded-For` solo si `TRUST_X_FORWARDED_FOR` está activo; en Render se activará explícitamente. Refactorizar `clave_ip` de `login_security.py` para usar la misma función.
- **Parser:** usar `user-agents` si se aprueba la dependencia; si no, un helper propio para Chrome, Edge, Firefox, Safari, Android, Windows, Linux, iOS y macOS.
- **Fallback:** si no se puede detectar, mostrar `Desconocido`, nunca fallar el login.
- **Longitud:** truncar `user_agent` y descripciones para evitar abusos.

Cabeceras propuestas para Flutter:

```text
X-Client: flutter
X-Client-Platform: android | windows | web
X-Client-Version: 3.0.0+3
X-Device-Name: <modelo o nombre del equipo>
X-Device-Os: <versión del sistema>
```

Para obtener el modelo y la versión se propone agregar `device_info_plus` y `package_info_plus`, inicializados antes de construir el `ApiClient`. En Flutter Web se enviará `X-Client-Platform: web` y se usará el User-Agent del navegador como respaldo.

Agregar esas cabeceras a `CORS_ALLOW_HEADERS` para el caso de Flutter Web.

---

## 8. API propuesta

### 8.1 Mantener el endpoint actual

`GET /api/auditoria/` no cambia. Sigue devolviendo `resumen` y `eventos`/`results` para la tabla actual.

### 8.2 Listado de usuarios auditados

```http
GET /api/auditoria/usuarios/
```

Permiso: `EsAdministrador`.

Parámetros:

| Parámetro | Descripción |
|---|---|
| `search` | Nombre, username o correo. |
| `rol` | `ADMIN`, `TECNICO`, `SOLICITANTE`. |
| `activo` | `true`/`false`. |
| `desde`, `hasta` | Rango de última actividad. |
| `page`, `pageSize` | Paginación; máximo 100. |

Respuesta:

```json
{
  "count": 12,
  "results": [
    {
      "username": "admin",
      "nombre": "Administrador TI",
      "email": "admin@ticontrol.local",
      "rol": "ADMIN",
      "rolLabel": "Administrador",
      "facultad": null,
      "activo": true,
      "ultimoAcceso": "2026-12-04T08:15:00-05:00",
      "ultimaActividad": "2026-12-04T09:42:00-05:00",
      "ultimaIp": "192.168.100.25",
      "ultimoDispositivo": "Chrome · Windows 11",
      "sesionesActivas": 1,
      "acciones": 42,
      "ultimaAccion": "Actualizó equipo TI-LAP-001"
    }
  ],
  "resumen": {
    "totalUsuarios": 12,
    "conSesionActiva": 2,
    "accionesPeriodo": 128
  }
}
```

### 8.3 Detalle de usuario

```http
GET /api/auditoria/usuarios/<username>/
```

Respuesta:

```json
{
  "usuario": {
    "id": 1,
    "username": "admin",
    "nombre": "Administrador TI",
    "email": "admin@ticontrol.local",
    "rol": "ADMIN",
    "rolLabel": "Administrador",
    "facultad": null,
    "activo": true,
    "fechaRegistro": "2026-10-26T09:31:31-05:00",
    "ultimoAcceso": "2026-12-04T08:15:00-05:00"
  },
  "resumen": {
    "sesiones": 8,
    "sesionesActivas": 1,
    "acciones": 42,
    "ultimaActividad": "2026-12-04T09:42:00-05:00",
    "ultimaIp": "192.168.100.25",
    "ultimoDispositivo": "Chrome · Windows 11"
  }
}
```

No se devuelve `password`, `last_login` sin formatear, tokens ni permisos internos.

### 8.4 Sesiones del usuario

```http
GET /api/auditoria/usuarios/<username>/sesiones/?page=1&pageSize=20
```

Respuesta:

```json
{
  "count": 8,
  "results": [
    {
      "id": 15,
      "iniciadaEn": "2026-12-04T08:15:00-05:00",
      "ultimaActividad": "2026-12-04T09:42:00-05:00",
      "cerradaEn": null,
      "duracionSegundos": null,
      "ip": "192.168.100.25",
      "origen": "WEB",
      "origenLabel": "Web",
      "dispositivo": "PC de laboratorio",
      "navegador": "Chrome 131",
      "sistemaOperativo": "Windows 11",
      "appVersion": "",
      "estado": "ACTIVA",
      "motivoCierre": ""
    }
  ]
}
```

Filtros opcionales: `estado`, `desde`, `hasta`, `origen`.

### 8.5 Actividad del usuario

```http
GET /api/auditoria/usuarios/<username>/actividad/?page=1&pageSize=20&modulo=EQUIPO
```

Respuesta:

```json
{
  "count": 42,
  "results": [
    {
      "id": 101,
      "fecha": "2026-12-04T09:42:00-05:00",
      "modulo": "EQUIPO",
      "moduloLabel": "Equipo",
      "accion": "ACTUALIZAR",
      "accionLabel": "Actualizó equipo",
      "referencia": "TI-LAP-001",
      "detalle": "Se actualizaron marca y modelo.",
      "resultado": "EXITO",
      "resultadoLabel": "Éxito",
      "ip": "192.168.100.25",
      "dispositivo": "Chrome · Windows 11",
      "sesionId": 15
    }
  ]
}
```

Filtros opcionales: `modulo`, `accion`, `resultado`, `desde`, `hasta`.

### 8.6 Opcional: sesiones globales

```http
GET /api/auditoria/sesiones/?estado=ACTIVA
```

Útil para una futura pestaña “Sesiones activas”. No es necesario para el primer MVP.

### 8.7 Permisos y errores

- Sin autenticación: `401`.
- Autenticado sin rol administrador: `403`.
- Usuario inexistente: `404` con mensaje genérico.
- Parámetros inválidos: `400`.
- Paginación fuera de rango: respuesta vacía, no error.

---

## 9. Interfaz web

### 9.1 Estructura

Dentro de la sección **Auditoría** agregar dos pestañas:

- **Movimientos**: la tabla actual.
- **Usuarios y actividad**: nueva tabla.

La pestaña nueva tendrá:

- Buscador por nombre, username o correo.
- Filtro por rol y estado.
- Filtro por rango de última actividad.
- Tabla con columnas:
  - Usuario
  - Nombre
  - Rol
  - Último acceso
  - Último dispositivo
  - IP
  - Sesiones activas
  - Acciones
  - Botón **Ver**

### 9.2 Modal de detalle

Al pulsar **Ver**:

- Se abre un modal amplio, accesible y responsive.
- Cabecera con iniciales, nombre, username, rol y estado.
- Pestañas:
  1. **Datos**: correo, facultad, rol, estado, fecha de registro, último acceso.
  2. **Sesiones**: línea de tiempo con entrada, salida, duración, IP, dispositivo, navegador, SO y origen.
  3. **Actividad**: tabla paginada con fecha, módulo, acción, referencia, detalle, resultado, IP y dispositivo.
- Botón **Actualizar** para recargar.
- Botón **Cerrar** y cierre con `Esc`.
- Mensajes de carga, vacío y error.

### 9.3 Archivos a modificar

- `ticontrol/templates/panel.html`: pestañas, tabla de usuarios y modal.
- `ticontrol/static/js/auditoria.js`: carga de usuarios, detalle, sesiones y actividad.
- `ticontrol/static/js/data/api-store.js`: nuevos métodos de API.
- `ticontrol/static/js/panel.js`: búsqueda global y registro de la nueva tabla, si aplica.
- `ticontrol/static/css/` o estilos existentes: timeline y ajustes del modal.

### 9.4 Consideraciones

- Escapar todo contenido dinámico con `TI.utils.escapeHtml`.
- No insertar HTML sin sanitizar.
- Reutilizar DataTables para la tabla de usuarios y la actividad.
- Evitar inicializar dos veces la misma tabla.
- Mantener la búsqueda global existente.
- Añadir `aria-label` a los botones **Ver**.

---

## 10. Interfaz Flutter

### 10.1 Estructura

En `AuditoriaScreen` agregar un selector de vista:

- **Eventos**: comportamiento actual.
- **Usuarios**: nuevo listado.

El listado de usuarios tendrá:

- Buscador.
- Filtro por rol/estado.
- Tarjetas o tabla responsive con:
  - Nombre y username.
  - Rol.
  - Último acceso.
  - Último dispositivo.
  - Sesiones activas.
  - Acciones.
  - Botón **Ver**.

### 10.2 Pantalla de detalle

Agregar una ruta dentro del `ShellRoute`:

```text
/panel/auditoria/usuarios/:username
```

La ruta ya queda protegida por la guardia `soloAdmin` porque comienza con `/panel/auditoria`.

La pantalla tendrá:

- Cabecera con avatar/iniciales, nombre, username y rol.
- Resumen con KPIs: sesiones, sesiones activas, acciones, última actividad.
- Pestañas **Datos**, **Sesiones** y **Actividad**.
- Listas responsive; en pantallas anchas se pueden usar tarjetas en dos columnas.
- `AutoRefresh` o botón de actualización.
- Estados de carga, error y vacío.

### 10.3 Archivos previstos

- `flutter_prototipo/lib/features/auditoria/domain/usuario_auditoria.dart`
- `flutter_prototipo/lib/features/auditoria/domain/sesion_auditoria.dart`
- `flutter_prototipo/lib/features/auditoria/domain/actividad_auditoria.dart`
- `flutter_prototipo/lib/features/auditoria/data/auditoria_repository.dart`
- `flutter_prototipo/lib/features/auditoria/presentation/auditoria_screen.dart`
- `flutter_prototipo/lib/features/auditoria/presentation/usuario_auditoria_screen.dart`
- `flutter_prototipo/lib/core/router/app_router.dart`
- `flutter_prototipo/lib/core/network/api_client.dart`
- `flutter_prototipo/pubspec.yaml` si se aprueban `device_info_plus` y `package_info_plus`.
- Pruebas en `flutter_prototipo/test/`.

### 10.4 Compatibilidad

- Mantener el modelo `EventoAuditoria` actual para la pestaña **Eventos**.
- Los nuevos modelos usan campos opcionales y `fromJson` tolerante a nulos.
- No usar WebView; conservar el diseño nativo.
- Verificar 320×568 y escala de texto 1.5, como en las pruebas responsive existentes.

---

## 11. Seguridad y privacidad

1. **Solo administradores**: reutilizar `EsAdministrador`; probar 401/403.
2. **Sin secretos**: no guardar contraseñas, tokens, cookies, CSRF, `Authorization` ni cuerpos completos.
3. **Metadatos allowlisted**: guardar solo campos necesarios; para cambios, nombres de campos y referencias, no valores sensibles.
4. **IP de confianza**: no confiar en `X-Forwarded-For` salvo configuración explícita.
5. **Sanitización**: truncar cadenas, eliminar saltos de línea y caracteres de control.
6. **XSS**: escapar todo en la web.
7. **Retención**: comando `cerrar_sesiones_expiradas` y `limpiar_auditoria` con días configurables.
8. **Integridad**: no permitir que un fallo de auditoría rompa la operación principal; registrar el error.
9. **Rendimiento**: índices, `select_related`, paginación y límite de `pageSize`.
10. **Acceso**: no exponer la actividad de un usuario a técnicos ni solicitantes.

Configuración propuesta:

```env
AUDITORIA_RETENCION_DIAS=180
AUDITORIA_REGISTRAR_LECTURAS=false
TRUST_X_FORWARDED_FOR=false
```

En Render, `TRUST_X_FORWARDED_FOR=true`.

---

## 12. Plan de implementación

### Fase 0 — Contrato y preparación

- Aprobar este plan y el alcance web/Flutter.
- Confirmar retención, IP visible y si se registrarán lecturas.
- Crear la app `apps.auditoria` y la migración inicial.
- Agregar configuración y dependencias necesarias.

**Entregable:** tablas creadas, migración aplicada, modelos registrados en admin.

### Fase 1 — Sesiones y autenticación

- Implementar `SesionUsuario`, `device.py` y `services.py`.
- Instrumentar login/logout web.
- Instrumentar login/refresh/logout JWT con claim `sid`.
- Implementar `AuditoriaJWTAuthentication`.
- Agregar comando de cierre de sesiones expiradas.
- Pruebas de sesiones web/JWT, IP y dispositivo.

**Entregable:** cada login/logout queda registrado y asociado a su sesión.

### Fase 2 — Acciones de negocio

- Instrumentar las vistas de la tabla de la sección 7.6.
- Agregar catálogo de módulos/acciones y etiquetas.
- Evitar duplicados y datos sensibles.
- Pruebas de cada evento y de fallos de auditoría.

**Entregable:** las acciones principales aparecen en la bitácora.

### Fase 3 — API de consulta

- Implementar `/api/auditoria/usuarios/`.
- Implementar detalle, sesiones y actividad.
- Agregar filtros, paginación y resumen.
- Pruebas de permisos y contrato JSON.
- Actualizar `DOCUMENTOS/CONTRATO-API.md`.

**Entregable:** API lista para web y Flutter.

### Fase 4 — Panel web

- Agregar pestaña **Usuarios y actividad**.
- Agregar tabla, filtros y botón **Ver**.
- Implementar modal con Datos, Sesiones y Actividad.
- Actualizar `api-store.js` y `auditoria.js`.
- Pruebas E2E y revisión responsive.

**Entregable:** el administrador puede consultar todo desde la web.

### Fase 5 — Flutter

- Agregar modelos, repositorio y providers.
- Agregar pestaña **Usuarios** y botón **Ver**.
- Crear pantalla de detalle y ruta.
- Agregar cabeceras de dispositivo.
- Pruebas unitarias, de widget y responsive.

**Entregable:** la app muestra el mismo detalle sin WebView.

### Fase 6 — Endurecimiento y entrega

- Comando de retención y limpieza.
- Revisión de rendimiento y consultas.
- Documentación de usuario y API.
- Pruebas completas y aceptación física.
- Verificar que no se registren secretos.

**Entregable:** funcionalidad documentada, probada y lista para demo/producción.

---

## 13. Pruebas

### 13.1 Backend

- Login web crea `SesionUsuario` con IP y User-Agent.
- Logout web cierra la sesión correcta.
- Login JWT crea sesión y añade `sid`.
- Refresh mantiene `sid` y actualiza actividad.
- Blacklist cierra la sesión.
- Sesión expirada se cierra con el comando.
- Cada mutación genera un evento con módulo, acción y referencia.
- No se guardan contraseñas, tokens ni cuerpos completos.
- Fallo de auditoría no rompe la operación principal.
- Endpoints de usuarios: 401, 403, 200, 404.
- Filtros, paginación y orden descendente.
- Detalle devuelve datos seguros del usuario.
- El endpoint antiguo `/api/auditoria/` sigue funcionando.

### 13.2 Web / E2E

- Un administrador ve la pestaña **Usuarios y actividad**.
- Puede buscar y filtrar usuarios.
- El botón **Ver** abre el modal correcto.
- El modal muestra Datos, Sesiones y Actividad.
- Un técnico o solicitante no ve la sección y recibe 403 en la API.
- No hay errores de XSS con nombres que contengan `<` o `>`.

### 13.3 Flutter

- Parseo de JSON con campos nulos.
- Repositorio construye correctamente las consultas.
- La pestaña **Usuarios** muestra datos y botón **Ver**.
- El botón navega al detalle correcto.
- El detalle muestra las tres pestañas.
- Estados de carga, error y vacío.
- Sin overflow en 320×568 y escala 1.5.
- `flutter analyze` limpio y suite completa en verde.

### 13.4 Prueba manual de aceptación

1. Abrir la web en el PC y la app en el Android.
2. Iniciar sesión con el mismo usuario desde ambos dispositivos.
3. Realizar una acción en cada cliente: actualizar un equipo, registrar una solicitud, cambiar el perfil.
4. Cerrar sesión en uno de los clientes.
5. Entrar como administrador y abrir **Auditoría → Usuarios y actividad**.
6. Pulsar **Ver** en el usuario.
7. Verificar:
   - Dos sesiones con dispositivos/IP diferentes.
   - La sesión cerrada tiene hora de salida y duración.
   - La sesión activa aparece como activa.
   - Las acciones aparecen con módulo, referencia y resultado.
   - No aparece ninguna contraseña ni token.

---

## 14. Criterios de aceptación

- [ ] Existe una pestaña **Usuarios y actividad** en Auditoría.
- [ ] Cada usuario tiene un botón **Ver**.
- [ ] El detalle muestra datos de la cuenta, sesiones y acciones.
- [ ] Se registran login/logout web y JWT.
- [ ] Se registra el dispositivo, navegador/SO, IP y origen.
- [ ] Se registran las acciones principales del sistema.
- [ ] La sesión activa y las cerradas se distinguen correctamente.
- [ ] Solo los administradores pueden consultar la información.
- [ ] No se almacenan contraseñas, tokens ni cuerpos sensibles.
- [ ] El endpoint y la vista actuales de auditoría siguen funcionando.
- [ ] Las pruebas backend, web, Flutter y E2E pasan.
- [ ] La app funciona en el teléfono físico sin WebView y sin overflow.

---

## 15. Riesgos y mitigaciones

| Riesgo | Impacto | Mitigación |
|---|---|---|
| Correlacionar mal una acción JWT con su sesión | Medio | Claim `sid` en access/refresh; fallback sin sesión. |
| IP incorrecta detrás de proxy | Medio | Configuración explícita de `X-Forwarded-For`; misma función que login. |
| Crecimiento excesivo de la tabla | Medio | Índices, paginación, retención y limpieza programada. |
| Duplicar eventos | Bajo | Instrumentar una sola vez por operación; pruebas de conteo. |
| Registrar datos sensibles | Alto | Allowlist de metadatos y revisión de pruebas. |
| Fallo de auditoría bloquea login | Alto | Registro best-effort; nunca bloquear por auditoría. |
| Múltiples sesiones por usuario | Bajo | Mostrar cada sesión con su dispositivo y estado. |
| Cambios incompatibles en API | Medio | Endpoints nuevos; conservar `/api/auditoria/`. |
| Migración en producción | Medio | Backup previo, migración probada en SQLite y PostgreSQL. |
| Dependencia de parser de User-Agent | Bajo | Fallback a “Desconocido” y guardar el UA crudo. |

---

## 16. Decisiones pendientes

Antes de implementar, confirmar:

1. ¿Se registran también las consultas de solo lectura o solo las acciones que modifican datos?
   - Recomendación: solo acciones de negocio y lecturas sensibles; no todos los `GET`.
2. ¿Cuántos días se conserva la actividad?
   - Recomendación inicial: 180 días.
3. ¿Se muestra la IP completa o enmascarada?
   - Recomendación: completa solo para administradores; enmascarar en exportaciones si se agregan.
4. ¿Se registran los intentos fallidos de login?
   - Recomendación: sí, como `LOGIN_FALLIDO` y `LOGIN_BLOQUEADO`.
5. ¿La primera entrega incluye web y Flutter, o solo web?
   - Recomendación: backend + web primero, Flutter inmediatamente después.
6. ¿El botón se llama **Ver** o **Ver actividad**?
   - Recomendación: **Ver**, con `aria-label="Ver actividad de <usuario>"`.
7. ¿Se permite que un usuario vea su propia actividad?
   - Recomendación: no en la primera fase; solo administración.

---

## 17. Archivos afectados (previsión)

### Backend

- `ticontrol/config/settings.py`
- `ticontrol/config/urls.py`
- `ticontrol/apps/auditoria/` (nueva app)
- `ticontrol/apps/api/views.py`
- `ticontrol/apps/api/urls.py`
- `ticontrol/apps/api/jwt_auth.py`
- `ticontrol/apps/api/login_security.py`
- `ticontrol/apps/api/tests.py`
- `ticontrol/apps/auditoria/tests.py`

### Web

- `ticontrol/templates/panel.html`
- `ticontrol/static/js/auditoria.js`
- `ticontrol/static/js/data/api-store.js`
- `ticontrol/static/js/panel.js`
- Estilos de auditoría/modal.

### Flutter

- `flutter_prototipo/pubspec.yaml`
- `flutter_prototipo/lib/core/network/api_client.dart`
- `flutter_prototipo/lib/core/router/app_router.dart`
- `flutter_prototipo/lib/features/auditoria/domain/`
- `flutter_prototipo/lib/features/auditoria/data/auditoria_repository.dart`
- `flutter_prototipo/lib/features/auditoria/presentation/auditoria_screen.dart`
- `flutter_prototipo/lib/features/auditoria/presentation/usuario_auditoria_screen.dart`
- `flutter_prototipo/test/`

### Documentación

- `DOCUMENTOS/CONTRATO-API.md`
- `DOCUMENTOS/MANUAL-Frontend-TI.md`
- `DOCUMENTOS/MANUAL-USUARIO-FLUTTER.md`
- Este plan.

---

## 18. Resultado esperado

Al finalizar, el administrador podrá entrar a **Auditoría**, abrir **Usuarios y actividad**, pulsar **Ver** en cualquier usuario y responder en una sola pantalla:

- ¿Quién es el usuario y qué rol tiene?
- ¿Cuándo entró y cuándo salió?
- ¿Desde qué dispositivo, navegador, sistema operativo e IP lo hizo?
- ¿Qué acciones realizó y con qué resultado?
- ¿Tiene una sesión activa en este momento?

La información quedará registrada de forma persistente, separada por sesiones y eventos, sin exponer secretos y sin romper la auditoría actual.
