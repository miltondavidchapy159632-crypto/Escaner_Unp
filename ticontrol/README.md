# Control TI — Django + PostgreSQL (Fases 2–5)

Aplicación completa del Sistema de Control de Equipos Informáticos. Django
sirve el login y la pantalla única `panel.html` (con secciones según el rol),
expone la API JSON con Django REST Framework y persiste todo en PostgreSQL.
El frontend y el backend comparten la misma sesión y la misma base de datos;
las etiquetas Code128 se generan localmente.

> **Estado:** versión 2.0 implementada y verificada localmente (28/11/2026).
> La fuente de verdad es PostgreSQL y la interfaz se organiza en una sola
> pantalla con secciones para administrador, técnico y solicitante. El
> administrador gestiona facultades, equipos, asignaciones, usuarios y
> solicitudes; los técnicos trabajan dentro de sus coberturas; los solicitantes
> consultan su facultad, sus equipos asignados y sus solicitudes. Las
> asignaciones apuntan directamente a un usuario solicitante activo de la misma
> facultad y conservan un nombre histórico. El despliegue con Gunicorn,
> WhiteNoise, HTTPS/HSTS está preparado; la publicación pública en Render queda
> pendiente de credenciales externas. La evidencia de respaldo existente es
> histórica y debe repetirse con el esquema actual.

## 1. Inicio rápido con Docker

Requisitos: Docker Desktop con Docker Compose.

```powershell
cd ticontrol
Copy-Item .env.example .env
# Editar .env y cambiar DJANGO_SECRET_KEY (y la contraseña si no es local)

docker compose up -d db
docker compose run --rm web python manage.py migrate
docker compose run --rm web python manage.py seed_demo
docker compose up -d web
```

Abrir:

- Sistema: **http://localhost:8000/**
- Admin: **http://localhost:8000/admin/**
- Health check: **http://localhost:8000/health/**
- Documentación OpenAPI: **http://localhost:8000/api/docs/**

Credenciales de demostración:

| Correo registrado | Contraseña | Rol | Acceso al admin |
|---|---|---|---|
| `admin@ticontrol.local` | `admin123` | Administrador | Sí, superusuario |
| `luis.garcia@ticontrol.local` | `tec123` | Técnico | No |
| `pedro.sanchez@ticontrol.local` | `tec123` | Técnico | No |
| `rosa.diaz@ticontrol.local` | `tec123` | Técnico | No |
| `juan.perez@ticontrol.local` | `sol123` | Solicitante | No |
| `maria.torres@ticontrol.local` | `sol123` | Solicitante | No |
| `carlos.ruiz@ticontrol.local` | `sol123` | Solicitante | No |
| `ana.lopez@ticontrol.local` | `sol123` | Solicitante | No |
| `jorge.salas@ticontrol.local` | `sol123` | Solicitante | No |

Las credenciales son sintéticas y solo para la demostración académica.

### Si el puerto 8000 está ocupado

Cambiar en `.env`:

```env
DJANGO_PORT=8001
```

y abrir **http://localhost:8001/**. El puerto de PostgreSQL se puede cambiar
con `POSTGRES_PORT` si hay otra instancia en 5432.

## 2. Ejecución local sin contenedor web

El contenedor `db` se puede usar igualmente para PostgreSQL:

```powershell
cd ticontrol
Copy-Item .env.example .env
docker compose up -d db

python -m venv .venv
.venv\Scripts\activate
pip install -r requirements.txt

python manage.py migrate
python manage.py seed_demo
python manage.py runserver
```

En `.env`, `POSTGRES_HOST` debe ser `127.0.0.1` (valor por defecto en el
ejemplo). Si Windows bloquea el ejecutable del entorno virtual o una DLL de
`psycopg`, usar la ruta Docker de la sección anterior; el código es el mismo.

## 3. Comandos útiles

```powershell
# Estado de los contenedores
docker compose ps

# Aplicar migraciones
docker compose run --rm web python manage.py migrate

# Cargar o actualizar la demo
docker compose run --rm web python manage.py seed_demo

# Borrar los datos de las apps y usuarios demo, y volver a cargar
docker compose run --rm web python manage.py seed_demo --reset

# Suite de pruebas (crea una base test_ticontrol y no borra la demo)
docker compose run --rm web python manage.py test

# Validar el esquema OpenAPI
docker compose exec web python manage.py spectacular --file /tmp/schema.yml --validate

# Verificar que no faltan migraciones
docker compose exec web python manage.py makemigrations --check --dry-run

# Crear respaldo y verificar la restauración en una base temporal
python scripts/backup_restore.py backup
python scripts/backup_restore.py verify

# Cerrar sesiones expiradas y aplicar la retención de auditoría
python manage.py cerrar_sesiones_expiradas
python manage.py limpiar_auditoria --dry-run

# Consola de Django
docker compose run --rm web python manage.py shell

# Consola SQL
docker compose exec db psql -U ticontrol -d ticontrol
```

`seed_demo` es idempotente: se puede ejecutar varias veces sin duplicar los
registros. Crea 9 usuarios, 14 facultades y 140 equipos sintéticos, 10 por
facultad, todos operativos o en reparación; también conserva 5 asignaciones,
6 mantenimientos y 1 solicitud para probar los flujos. `--reset` elimina
**todos** los datos de las tablas de la aplicación, no solo los de la demo.

La bitácora de sesiones y actividad se conserva 180 días por defecto
(`AUDITORIA_RETENCION_DIAS`). Programe a diario
`cerrar_sesiones_expiradas` y `limpiar_auditoria`; el segundo admite
`--dry-run` y `--dias`.

## 4. Autenticación web, JWT, sesión y CSRF

- `POST /api/auth/login/` valida las credenciales con el backend de
  autenticación de Django y crea la sesión.
- La opción *Recordarme* extiende la sesión a 30 días; sin ella, la cookie es
  de sesión del navegador.
- La sesión viaja en una cookie `HttpOnly`; el frontend no puede leerla. La
  pantalla de acceso puede recordar en `localStorage` solo el usuario, el
  nombre y el rol para el selector de cuentas; nunca guarda contraseñas ni
  tokens.
- En la web, las escrituras requieren el token CSRF. El login también lo exige
  y la pantalla de acceso establece la cookie; los endpoints JWT no usan CSRF.
- Las páginas internas usan `login_required`; la API devuelve `401` sin sesión
  y `403` cuando el rol no permite la operación. La pantalla única
  (`panel.html?seccion=…`) solo muestra las secciones del rol.
- El cierre de sesión web es un `POST /api/auth/logout/` autenticado.
- Flutter usa `POST /api/auth/token/` con usuario o correo. El access dura 20
  minutos, el refresh 7 días y rota en cada uso; el anterior queda en la lista
  negra. `POST /api/auth/token/blacklist/` permite cerrar la sesión móvil.
- Los endpoints JWT comparten el bloqueo persistente por cuenta/IP del login
  web y tienen throttling. Un cambio de contraseña invalida los tokens
  anteriores.
- `/api/auth/me/` acepta cookie de sesión o `Authorization: Bearer`.
- Los listados aceptan paginación y filtros opt-in (`page`, `pageSize`,
  `search`, `estado`, `tipo`, `resultado`, `tecnico`, `prioridad`, `rol`); sin
  esos parámetros devuelven el array de siempre para no romper la web.

Roles:

| Operación | Administrador | Técnico | Solicitante |
|---|---|---|---|
| Panel de control | Completo | Sus indicadores | Su facultad y actividad |
| Consultar equipos y escáner | Todos | Sus facultades | Su facultad |
| Crear o editar equipos | Sí | No (`403`) | No (`403`) |
| Ver/crear asignaciones y devoluciones | Sí | No (`403`, ni las ve) | No (`403`) |
| Mis equipos | Sí, si es responsable | Sí, si es responsable | Asignaciones activas propias |
| Ver/registrar mantenimientos | Sí, todos y elige técnico | Propios o registrados por él | No |
| Crear solicitudes | Sí | No | En su facultad |
| Gestionar solicitudes | Todas | Asignadas o pendientes de sus facultades | Propias |
| Gestionar usuarios y facultades | Sí | No (`403`) | No (`403`) |
| Administrar el back-office | Sí (`/admin/`) | No | No |

Ocultar un botón o una sección en la interfaz es solo una ayuda visual; la
decisión real se toma en Django (la API devuelve `401` o `403` y aplica el
alcance por facultad cuando corresponde).

## 5. API

La API está documentada y validada con `drf-spectacular`:

- `/api/schema/`: esquema OpenAPI 3.0.3.
- `/api/docs/`: Swagger UI offline con assets del sidecar.
- `/api/redoc/`: ReDoc.

| Método | Endpoint | Descripción |
|---|---|---|
| `POST` | `/api/auth/login/` | Iniciar sesión |
| `GET` | `/api/auth/me/` | Usuario de la sesión |
| `POST` | `/api/auth/logout/` | Cerrar sesión |
| `POST` | `/api/auth/password/` | Cambiar la contraseña propia |
| `POST` | `/api/auth/token/` | Obtener tokens JWT (usuario o correo) |
| `POST` | `/api/auth/token/refresh/` | Renovar y rotar el refresh token |
| `POST` | `/api/auth/token/blacklist/` | Invalidar un refresh token |
| `GET` | `/api/auth/csrf/` | Establecer cookie CSRF |
| `GET/PATCH` | `/api/perfil/` | Consultar o editar los datos propios de la cuenta |
| `GET/POST` | `/api/facultades/` | Catálogo de facultades (escritura solo admin) |
| `GET/PATCH/PUT` | `/api/facultades/<id>/` | Detalle o edición de facultad (solo admin) |
| `GET` | `/api/tecnicos/` | Técnicos activos (solo admin) |
| `GET/POST` | `/api/equipos/` | Listar según rol/facultad o crear equipos (admin) |
| `GET/PATCH` | `/api/equipos/<codigo>/` | Ficha o edición (edición solo admin) |
| `GET` | `/api/equipos/disponibles/` | Operativos sin asignación activa (solo admin) |
| `GET` | `/api/escaner/<codigo>/` | Ficha completa; `404` si no existe o está fuera del alcance |
| `GET/POST` | `/api/asignaciones/` | Historial o nueva asignación (solo admin) |
| `GET` | `/api/asignaciones/<id>/` | Detalle de asignación (solo admin) |
| `POST` | `/api/asignaciones/<id>/devolver/` | Registrar devolución (solo admin) |
| `GET` | `/api/mis-equipos/` | Asignaciones activas con `responsable=request.user` |
| `GET/POST` | `/api/mantenimientos/` | Historial o nueva intervención según rol y cobertura |
| `GET` | `/api/mantenimientos/<id>/` | Detalle de intervención |
| `GET/POST` | `/api/solicitudes/` | Solicitudes según alcance; alta de admin o solicitante |
| `GET/PATCH` | `/api/solicitudes/<id>/` | Detalle y transiciones permitidas |
| `GET` | `/api/estadisticas/` | Métricas del panel según rol |
| `GET` | `/api/estadisticas/facultades/` | Conteos de equipos por facultad (solo admin) |
| `GET` | `/api/auditoria/` | Eventos de auditoría (solo admin) |
| `GET` | `/api/auditoria/usuarios/` | Usuarios con accesos, IP, dispositivo y acciones (solo admin) |
| `GET` | `/api/auditoria/usuarios/<username>/` | Detalle de usuario y resumen de auditoría (solo admin) |
| `GET` | `/api/auditoria/usuarios/<username>/sesiones/` | Sesiones paginadas con filtros de estado y fecha (solo admin) |
| `GET` | `/api/auditoria/usuarios/<username>/actividad/` | Actividad paginada por módulo, acción y resultado (solo admin) |
| `GET/POST` | `/api/usuarios/` | Listar o crear usuarios (solo admin) |
| `GET/PATCH` | `/api/usuarios/<username>/` | Editar rol, facultad/cobertura, estado y contraseña (solo admin) |

No existen endpoints `/api/areas/` ni `/api/empleados/`.

Códigos de respuesta relevantes:

- `200`/`201`: operación correcta.
- `400`: validación de negocio, por ejemplo código duplicado, fechas
  incoherentes o intentar desactivarse a uno mismo.
- `401`: no hay sesión ni token válido.
- `403`: el usuario está autenticado pero su rol no permite la acción.
- `404`: equipo, asignación, mantenimiento o usuario inexistente (o
  mantenimiento ajeno para un técnico).

## 6. Estructura

```text
ticontrol/
├── manage.py
├── config/
│   ├── settings.py           # env, PostgreSQL, DRF, CSRF, estáticos y OpenAPI
│   ├── urls.py               # páginas, API, admin, salud y documentación
│   ├── views.py              # login y vistas protegidas
│   ├── wsgi.py
│   └── asgi.py
├── apps/
│   ├── api/                  # serializers, vistas, permisos, auth y tests
│   ├── core/                 # timestamps, seed_demo y check_production
│   ├── usuarios/             # Usuario personalizado (ADMIN/TECNICO/SOLICITANTE)
│   ├── inventario/           # Facultad y Equipo
│   ├── auditoria/            # Sesiones, actividad, retención y endpoints admin
│   ├── asignaciones/         # Asignacion.responsable e historial
│   └── mantenimiento/        # Mantenimiento y solicitudes por facultad
├── templates/                # index.html (login) y panel.html (pantalla única)
├── static/
│   ├── css/
│   ├── js/
│   │   ├── core/             # api.js, session.js, labels.js y utils.js
│   │   ├── data/             # api-store.js (interfaz TI.data sobre la API)
│   │   ├── panel.js          # enrutador de secciones según el rol
│   │   ├── dashboard.js      # tarjetas del panel (por rol)
│   │   ├── login.js
│   │   ├── equipos.js
│   │   ├── asignaciones.js   # solo admin
│   │   ├── mantenimiento.js
│   │   ├── escaner.js
│   │   └── usuarios.js       # solo admin
│   └── vendor/               # Bootstrap, Icons, jQuery, DataTables, JsBarcode y ZXing
├── database/
│   ├── schema.sql            # volcado histórico; no restaurar como esquema actual
│   ├── seed.sql              # volcado histórico; no restaurar
│   ├── queries.sql           # consultas de reporte vigentes
│   └── README.md
├── scripts/
│   ├── export_sql.py         # regenera schema.sql y seed.sql
│   └── backup_restore.py     # pg_dump + restauración verificable
├── Dockerfile                # usuario sin privilegios + Gunicorn
├── compose.yaml
├── gunicorn.conf.py
├── requirements.txt
├── .env.example
└── README.md
```

## 7. Modelo y reglas implementadas

- `Usuario` extiende `AbstractUser`; `AUTH_USER_MODEL = "usuarios.Usuario"`.
- Roles estables: `ADMIN`, `TECNICO` y `SOLICITANTE`. Solo el administrador
  demo es `is_staff` y puede entrar al admin de Django.
- El solicitante tiene una `facultad` directa; el técnico tiene una o varias
  `facultades` de cobertura. La facultad del equipo es obligatoria y la
  ubicación física se guarda en `Equipo.ubicacion`.
- `Facultad.nombre` y `Facultad.codigo` son únicos; el código se genera con las
  iniciales y prefijo `F`, y se puede editar sin cambiar el alcance ya asignado.
- No existen modelos `Area` ni `Empleado`, ni `Usuario.empleado`.
- `Asignacion.responsable` apunta a un usuario activo con rol `SOLICITANTE` de
  la misma facultad que el equipo. `responsable_nombre` conserva el nombre al
  momento de la entrega y permite consultar asignaciones históricas sin cuenta.
- `Equipo.codigo_identificacion` es único y se normaliza a mayúsculas; tiene
  un `CHECK` en PostgreSQL que lo exige.
- `Equipo.numero_serie` es único solo cuando no está vacío (índice parcial).
- `Asignacion` tiene un índice único parcial: **una sola asignación activa por
  equipo** (`fecha_devolucion IS NULL`). Las asignaciones devueltas quedan en
  el historial.
- La creación de una asignación bloquea el equipo con `select_for_update()`
  dentro de una transacción; dos solicitudes simultáneas no pueden dejar dos
  asignaciones activas.
- La devolución también se ejecuta en transacción y bloquea la asignación.
- `Mantenimiento` valida que el técnico tenga rol `TECNICO` y que el resultado
  coincida con el estado nuevo. La API guarda la intervención y actualiza el
  estado del equipo en la misma transacción.
- No se permite dar de baja un equipo con una asignación activa.
- FKs con `PROTECT` para no borrar equipos o usuarios con historial.
- Las solicitudes de mantenimiento las crea un solicitante para equipos de su
  facultad y quedan inicialmente `PENDIENTE`; el técnico solo ve las de sus
  coberturas y el administrador puede derivarlas o resolverlas.
- Todas las operaciones sensibles usan el ORM de Django; no se concatena SQL
  con datos del usuario.

## 8. Exportar los SQL

Con `db` activo y los datos cargados:

```powershell
cd ticontrol
python scripts/export_sql.py
```

Genera `database/schema.sql` y `database/seed.sql` en UTF-8 cuando se ejecuta
contra una base PostgreSQL disponible. **Los dos archivos actualmente
versionados son volcados históricos previos al refactor de facultades y
responsables; no deben restaurarse ni usarse como esquema vigente.** La fuente
de verdad actual son las migraciones Django. Ver
[`database/README.md`](database/README.md) para regenerarlos de forma aislada.

## 9. Persistencia

El volumen `ticontrol_pgdata` conserva los datos entre reinicios:

```powershell
docker compose restart db
docker compose exec db psql -U ticontrol -d ticontrol -c "SELECT COUNT(*) FROM equipos;"
```

Para borrar también el volumen (operación destructiva):

```powershell
docker compose down -v
```

## 10. Pruebas y verificación

La suite actual contiene **160 pruebas** de modelos, API, permisos, CSRF,
sesión, JWT con rotación y blacklist, bloqueo por intentos fallidos, reglas de
negocio, paginación y filtros, alcance por facultad, facultad directa del
solicitante, responsables válidos, nombres históricos, solicitudes, perfil y
contraseña, gestión de usuarios y facultades, seed, health check, admin,
documentación y bloqueo de credenciales demo en producción:

```powershell
docker compose run --rm web python manage.py test -v 1
```

También se verificó con `drf-spectacular` que el esquema OpenAPI no tiene
errores y que `/api/docs/`, `/api/schema/` y los assets locales de Swagger
responden `200`.

Las pruebas E2E de Playwright están en `../tests/e2e/` y se ejecutan desde la
raíz del repositorio. En Windows usan Edge instalado; en Linux/CI requieren
Chromium:

```powershell
npm ci
npx playwright install chromium
npm run test:e2e
```

El E2E contiene 10 pruebas y comprueba:

1. Jerarquía, filtros y lectura móvil del inventario.
2. Alta, edición y desactivación de facultades sin eliminarlas.
3. Tema y preferencia recordada en el perfil.
4. Panel único y accesos diferenciados para administrador y técnico.
5. Perfil individual y autoedición de datos.
6. Impresión y decodificación de una etiqueta Code128.
7. Respaldo ZXing cuando `BarcodeDetector` no existe.
8. Login con correo institucional.
9. Login del administrador con su correo registrado.
10. Conservación del correo en el perfil recordado.

Las reglas de responsables, facultades, “Mis equipos” y asignaciones históricas
se cubren además en las pruebas Django y en la verificación funcional aislada.

El workflow `.github/workflows/ci.yml` ejecuta las pruebas Django y el E2E en
cada push y pull request. Después de una ejecución local conviene restaurar la
demo con `docker compose run --rm web python manage.py seed_demo --reset`.

## 11. Despliegue en Render y producción

El Blueprint [`../render.yaml`](../render.yaml) crea el servicio web y la base
PostgreSQL. El build instala dependencias y ejecuta `collectstatic`; el arranque
ejecuta migraciones, `check --deploy`, `check_production` y Gunicorn con
WhiteNoise.

```bash
# Comprobar la configuración de producción (dentro del contenedor)
DJANGO_DEBUG=False python manage.py check --deploy --fail-level WARNING
DJANGO_DEBUG=False python manage.py check_production
```

Variables principales:

| Variable | Uso |
|---|---|
| `DJANGO_DEBUG=False` | Desactiva el modo de desarrollo. |
| `DJANGO_SECRET_KEY` | Secreto generado por Render; nunca en Git. |
| `DATABASE_URL` | Cadena PostgreSQL enlazada por Render. |
| `RENDER_EXTERNAL_HOSTNAME` | Render la inyecta; el proyecto deriva hosts y CSRF. |
| `DJANGO_SECURE_SSL_REDIRECT=True` | Redirección HTTPS por defecto en producción. |
| `DJANGO_SECURE_COOKIES=True` | Cookies de sesión y CSRF `Secure`. |
| `DJANGO_SECURE_HSTS_SECONDS=31536000` | HSTS de un año. |
| `PORT` / `WEB_CONCURRENCY` | Puerto y trabajadores de Gunicorn. |

El health check `/health/` queda exento de la redirección HTTPS para que Render
pueda comprobarlo. La imagen Docker usa Gunicorn y un usuario sin privilegios;
`runserver` queda solo para desarrollo local.

Después de aplicar el Blueprint, crear el administrador desde Render Shell con
`createsuperuser` y una contraseña única. **No** ejecutar `seed_demo` en
producción: `check_production` bloquea `admin123` y `tec123`. Ver el
[`CHECKLIST-PRODUCCION.md`](../DOCUMENTOS/CHECKLIST-PRODUCCION.md) para el
procedimiento y la evidencia local.

## 12. Respaldo y restauración

```powershell
cd ticontrol
python scripts/backup_restore.py backup
python scripts/backup_restore.py verify
```

`backup` genera un `pg_dump` custom y su SHA-256 en `backups/` (ignorado por
Git). `verify` restaura en una base temporal, compara filas, tablas,
restricciones e índices, y elimina la base temporal. La evidencia del
26/10/2026 restauró 4 usuarios, 5 áreas, 5 empleados, 8 equipos, 5 asignaciones
y 6 mantenimientos; esa prueba es histórica y no acredita el esquema 2.0. Antes
de aplicar el refactor a una base real debe crearse un respaldo, verificar su
restauración y repetir la prueba con las tablas actuales. Programar `backup` a
diario y `verify` semanalmente.

El plan gratuito de Render no ofrece respaldos administrados; para una
operación real usar una base con backup del proveedor o programar un `pg_dump`
externo seguro.

Ver [`../PLAN-MEJORAS.md`](../PLAN-MEJORAS.md) para el estado de las fases y
las tareas externas pendientes.
