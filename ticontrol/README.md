# Control TI — Backend Django + PostgreSQL (Fase 1)

Backend base del Sistema de Control de Equipos Informáticos. En esta fase se
implementan el modelo de datos, las migraciones, el admin de Django, los datos
de demostración y PostgreSQL 16 con Docker Compose. La API JSON y la conexión
del frontend corresponden a la Fase 2.

> El frontend de `Interfax/` sigue funcionando con su repositorio demo en
> `localStorage`. Todavía no comparte datos con este backend; esa integración
> se hará en la Fase 2.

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

- Admin: **http://localhost:8000/admin/**
- Health check: **http://localhost:8000/health/**

Credenciales de demostración:

| Usuario | Contraseña | Rol | Acceso al admin |
|---|---|---|---|
| `admin` | `admin123` | Administrador | Sí, superusuario |
| `tecnico` | `tec123` | Técnico | No |
| `psanchez` | `tec123` | Técnico | No |
| `rdiaz` | `tec123` | Técnico | No |

Las credenciales son sintéticas y solo para la demostración académica.

### Si el puerto 8000 está ocupado

El frontend demo también usa el puerto 8000. Si se quieren ejecutar ambos,
cambiar en `.env`:

```env
DJANGO_PORT=8001
```

y abrir **http://localhost:8001/admin/**. El puerto de PostgreSQL se puede
cambiar con `POSTGRES_PORT` si hay otra instancia en 5432.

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

# Borrar datos de las apps y usuarios demo, y volver a cargar
docker compose run --rm web python manage.py seed_demo --reset

# Pruebas (crean una base test_ticontrol y no borran la demo)
docker compose run --rm web python manage.py test

# Consola de Django
docker compose run --rm web python manage.py shell

# Consola SQL
docker compose exec db psql -U ticontrol -d ticontrol
```

`seed_demo` es idempotente: se puede ejecutar varias veces sin duplicar los
registros de la demo. `--reset` elimina **todos** los datos de las tablas de la
aplicación, no solo los de la demo.

## 4. Estructura

```text
ticontrol/
├── manage.py
├── config/
│   ├── settings.py              # .env, PostgreSQL, auth, estáticos, zona horaria
│   ├── urls.py                  # /admin/, /health/
│   ├── views.py
│   ├── wsgi.py
│   └── asgi.py
├── apps/
│   ├── core/                    # modelo abstracto de timestamps y seed_demo
│   ├── usuarios/                # Usuario personalizado (ADMIN/TECNICO)
│   ├── inventario/              # Area, Empleado, Equipo
│   ├── asignaciones/            # Asignacion con índice único parcial
│   └── mantenimiento/           # Mantenimiento
├── database/
│   ├── schema.sql               # DDL exportado
│   ├── seed.sql                 # datos demo exportados
│   ├── queries.sql              # consultas de reporte
│   └── README.md
├── scripts/
│   └── export_sql.py            # regenera schema.sql y seed.sql
├── compose.yaml
├── Dockerfile
├── requirements.txt
├── .env.example
└── README.md
```

## 5. Modelo y reglas implementadas

- `Usuario` extiende `AbstractUser`; `AUTH_USER_MODEL = "usuarios.Usuario"`.
- Roles estables: `ADMIN` y `TECNICO`; el admin de Django requiere
  `is_staff`, por lo que solo el usuario administrador demo entra al panel.
- `Area.nombre` y `Empleado.documento` son únicos.
- `Equipo.codigo_identificacion` es único y se normaliza a mayúsculas; tiene
  un `CHECK` en PostgreSQL que lo exige.
- `Equipo.numero_serie` es único solo cuando no está vacío (índice parcial).
- `Asignacion` tiene un índice único parcial: **una sola asignación activa por
  equipo** (`fecha_devolucion IS NULL`). Las asignaciones devueltas quedan en
  el historial.
- Restricciones `CHECK` para fechas de entrega/devolución coherentes.
- `Mantenimiento.clean()` valida que el técnico tenga rol `TECNICO` y que el
  resultado coincida con el estado nuevo. El cambio automático de estado del
  equipo se implementará en la Fase 3, dentro de una transacción.
- FKs con `PROTECT` para no borrar equipos, empleados o usuarios con historial.

## 6. Exportar los SQL

Con `db` activo y los datos cargados:

```powershell
cd ticontrol
python scripts/export_sql.py
```

Genera `database/schema.sql` y `database/seed.sql` en UTF-8. El primero es el
DDL completo; el segundo contiene solo las tablas de la aplicación. Ver
[`database/README.md`](database/README.md) para más detalle.

## 7. Persistencia

El volumen `ticontrol_pgdata` conserva los datos entre reinicios:

```powershell
docker compose restart db
docker compose exec db psql -U ticontrol -d ticontrol -c "SELECT COUNT(*) FROM equipos;"
```

Para borrar también el volumen (operación destructiva):

```powershell
docker compose down -v
```

## 8. Pruebas y verificación

La Fase 1 incluye 20 pruebas de modelos, restricciones, seed, health check y
admin:

```powershell
docker compose run --rm web python manage.py test
```

Verificación manual realizada el 26/10/2026:

1. `docker compose up -d db` y migraciones aplicadas.
2. `seed_demo` cargó 4 usuarios, 5 áreas, 5 empleados, 8 equipos, 5
   asignaciones y 6 mantenimientos.
3. Login en el admin con `admin / admin123`, con equipos y asignaciones
   visibles.
4. `docker compose restart db` conservó los mismos conteos.
5. `/health/` respondió `{"status": "ok", "database": "ok"}`.
6. `schema.sql` + `seed.sql` se restauraron en una base temporal
   (`ticontrol_restore_test`) con los mismos conteos y luego se eliminó.

## 9. Siguiente fase

La Fase 2 agrega Django REST Framework, autenticación por sesión, CSRF,
serializers, permisos, endpoints y la sustitución progresiva de `TI.data` en
el frontend por llamadas `fetch()`. Ver [`../PLAN-MEJORAS.md`](../PLAN-MEJORAS.md).
