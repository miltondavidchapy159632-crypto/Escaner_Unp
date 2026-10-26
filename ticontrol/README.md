# Control TI — Django + PostgreSQL (Fases 2–3)

Aplicación completa del Sistema de Control de Equipos Informáticos. Django
sirve las cinco pantallas, expone la API JSON con Django REST Framework y
persiste todo en PostgreSQL. El frontend y el backend comparten la misma
sesión y la misma base de datos; las etiquetas Code128 se generan localmente.

> **Estado:** Fase 3 completada (26/10/2026). No quedan repositorios de datos
> en `localStorage` ni una aplicación frontend separada. La fuente de verdad es
> PostgreSQL y el flujo crítico se valida con Playwright y GitHub Actions.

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

| Usuario | Contraseña | Rol | Acceso al admin |
|---|---|---|---|
| `admin` | `admin123` | Administrador | Sí, superusuario |
| `tecnico` | `tec123` | Técnico | No |
| `psanchez` | `tec123` | Técnico | No |
| `rdiaz` | `tec123` | Técnico | No |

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

# Consola de Django
docker compose run --rm web python manage.py shell

# Consola SQL
docker compose exec db psql -U ticontrol -d ticontrol
```

`seed_demo` es idempotente: se puede ejecutar varias veces sin duplicar los
registros. `--reset` elimina **todos** los datos de las tablas de la
aplicación, no solo los de la demo.

## 4. Autenticación, sesión y CSRF

- `POST /api/auth/login/` valida las credenciales con el backend de
  autenticación de Django y crea la sesión.
- La opción *Recordarme* extiende la sesión a 30 días; sin ella, la cookie es
  de sesión del navegador.
- La sesión viaja en una cookie `HttpOnly`; el frontend no puede leerla ni
  almacena el usuario en `localStorage`.
- Las escrituras requieren el token CSRF. El login también lo exige y la
  pantalla de acceso establece la cookie.
- Las páginas internas usan `login_required`; la API devuelve `401` sin sesión
  y `403` cuando el rol no permite la operación.
- El cierre de sesión es un `POST /api/auth/logout/` autenticado.

Roles:

| Operación | Administrador | Técnico |
|---|---|---|
| Consultar equipos, asignaciones y mantenimientos | Sí | Sí |
| Crear o editar equipos | Sí | No (`403`) |
| Crear asignaciones y devoluciones | Sí | No (`403`) |
| Registrar mantenimiento | Sí, elige técnico | Sí, forzado a sí mismo |
| Administrar el back-office | Sí (`/admin/`) | No |

Ocultar un botón en la interfaz es solo una ayuda visual; la decisión real se
toma en Django.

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
| `GET` | `/api/auth/csrf/` | Establecer cookie CSRF |
| `GET` | `/api/areas/` | Áreas activas |
| `GET` | `/api/empleados/` | Empleados activos |
| `GET` | `/api/tecnicos/` | Usuarios con rol técnico |
| `GET/POST` | `/api/equipos/` | Listar o crear equipos |
| `GET/PATCH` | `/api/equipos/<codigo>/` | Ficha o edición |
| `GET` | `/api/equipos/disponibles/` | Operativos sin asignación activa |
| `GET` | `/api/escaner/<codigo>/` | Ficha completa; `404` si no existe |
| `GET/POST` | `/api/asignaciones/` | Historial o nueva asignación |
| `GET` | `/api/asignaciones/<id>/` | Detalle de asignación |
| `POST` | `/api/asignaciones/<id>/devolver/` | Registrar devolución |
| `GET/POST` | `/api/mantenimientos/` | Historial o nueva intervención |
| `GET` | `/api/mantenimientos/<id>/` | Detalle de intervención |
| `GET` | `/api/estadisticas/` | Métricas de los dashboards |

Códigos de respuesta relevantes:

- `200`/`201`: operación correcta.
- `400`: validación de negocio, por ejemplo código duplicado o fechas
  incoherentes.
- `401`: no hay sesión activa.
- `403`: el usuario está autenticado pero su rol no permite la acción.
- `404`: equipo, asignación o mantenimiento inexistente.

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
│   ├── core/                 # timestamps, context processor y seed_demo
│   ├── usuarios/             # Usuario personalizado (ADMIN/TECNICO)
│   ├── inventario/           # Area, Empleado y Equipo
│   ├── asignaciones/         # Asignacion con índice único parcial
│   └── mantenimiento/        # Mantenimiento
├── templates/                # login, equipos, asignaciones, mantenimiento y escáner
├── static/
│   ├── css/
│   ├── js/
│   │   ├── core/             # api.js, session.js, labels.js y utils.js
│   │   ├── data/             # api-store.js (interfaz TI.data sobre la API)
│   │   ├── login.js
│   │   ├── equipos.js
│   │   ├── asignaciones.js
│   │   ├── mantenimiento.js
│   │   └── escaner.js
│   └── vendor/               # Bootstrap, Icons, jQuery, DataTables, JsBarcode y ZXing
├── database/
│   ├── schema.sql            # DDL exportado
│   ├── seed.sql              # datos demo exportados
│   ├── queries.sql           # consultas de reporte
│   └── README.md
├── scripts/
│   └── export_sql.py         # regenera schema.sql y seed.sql
├── Dockerfile
├── compose.yaml
├── requirements.txt
├── .env.example
└── README.md
```

## 7. Modelo y reglas implementadas

- `Usuario` extiende `AbstractUser`; `AUTH_USER_MODEL = "usuarios.Usuario"`.
- Roles estables: `ADMIN` y `TECNICO`; solo el administrador demo es
  `is_staff` y puede entrar al admin de Django.
- `Area.nombre` y `Empleado.documento` son únicos.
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
- FKs con `PROTECT` para no borrar equipos, empleados o usuarios con historial.
- Todas las operaciones sensibles usan el ORM de Django; no se concatena SQL
  con datos del usuario.

## 8. Exportar los SQL

Con `db` activo y los datos cargados:

```powershell
cd ticontrol
python scripts/export_sql.py
```

Genera `database/schema.sql` y `database/seed.sql` en UTF-8. El primero es el
DDL completo; el segundo contiene solo las tablas de la aplicación. Ver
[`database/README.md`](database/README.md) para más detalle.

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

La suite actual contiene **39 pruebas** de modelos, API, permisos, CSRF,
sesión, reglas de negocio, seed, health check, admin y documentación:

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

El E2E comprueba:

1. Protección de páginas, login de administrador/técnico y logout real.
2. El técnico no ve acciones de administrador y la API le responde `403`.
3. El administrador crea un equipo y el otro navegador lo ve al recargar.
4. Un código duplicado devuelve `400` y el mensaje aparece en el modal.
5. Asignación, devolución y actualización del estado por mantenimiento.
6. El escáner devuelve ficha para un código existente y `404` para uno
   inexistente.
7. La etiqueta Code128 se imprime y ZXing decodifica el SVG generado.
8. ZXing se activa automáticamente cuando `BarcodeDetector` no existe.

El workflow `.github/workflows/ci.yml` ejecuta las pruebas Django y el E2E en
cada push y pull request. Después de una ejecución local conviene restaurar la
demo con `docker compose run --rm web python manage.py seed_demo --reset`.

## 11. Notas de despliegue

La configuración actual está preparada para una demo local con `runserver`.
Antes de publicar en producción:

- Servir con Gunicorn/WhiteNoise o un servidor web y activar HTTPS.
- Configurar `DJANGO_DEBUG=False`, `DJANGO_ALLOWED_HOSTS`,
  `DJANGO_CSRF_TRUSTED_ORIGINS`, `SESSION_COOKIE_SECURE` y HSTS.
- Usar un usuario de PostgreSQL con privilegios mínimos y respaldos diarios.
- Eliminar o cambiar las credenciales demo.
- Ejecutar `collectstatic` y las migraciones en el entorno de destino.

Ver [`../PLAN-MEJORAS.md`](../PLAN-MEJORAS.md) para las fases pendientes.
