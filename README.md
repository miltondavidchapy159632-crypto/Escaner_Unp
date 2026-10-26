# Sistema de Control de Equipos Informáticos (TI)

Sistema web para la gestión del parque informático de una universidad. Las
cinco pantallas de la interfaz están integradas con una API Django REST
Framework y una base de datos PostgreSQL; ya no existe un frontend separado ni
persistencia de datos en el navegador.

> **Estado:** Fases 0–4 implementadas y verificadas localmente (26/10/2026).
> La demo funciona con Docker, los datos son compartidos entre navegadores, las
> etiquetas Code128 se imprimen desde la interfaz y el flujo crítico se ejecuta
> con Playwright. La configuración de Render/Gunicorn/WhiteNoise, el respaldo
> restaurado y las capturas del manual están listos; la publicación HTTPS
> pública queda pendiente de conectar el repositorio a una cuenta de Render.
> Ver [`PLAN-MEJORAS.md`](PLAN-MEJORAS.md) y
> [`DOCUMENTOS/CHECKLIST-PRODUCCION.md`](DOCUMENTOS/CHECKLIST-PRODUCCION.md).

---

## 1. Arquitectura

```text
Navegador
  HTML + Bootstrap 5 + JavaScript
  fetch() JSON + cookie de sesión + token CSRF
        |
        v
Django 5.2 + Django REST Framework
  Autenticación, permisos, serializers y reglas de negocio
        |
        v
PostgreSQL 16
  Fuente de verdad de usuarios, equipos, asignaciones y mantenimiento
```

- Las páginas HTML son plantillas servidas por Django y protegidas con
  `login_required`.
- La sesión real vive en una cookie `HttpOnly` de Django. El frontend no
  guarda usuarios, contraseñas ni registros en `localStorage`.
- Las operaciones de escritura exigen el token CSRF; la API responde `401`
  cuando no hay sesión y `403` cuando el rol no autoriza la operación.
- El escáner consulta la ficha completa del equipo en la API. Un código
  inexistente devuelve `404`.
- Bootstrap 5.3.3, Bootstrap Icons 1.11.3, jQuery 3.7.1, DataTables 2.1.8,
  JsBarcode 3.11.6, ZXing 0.21.3 y Swagger UI se sirven localmente desde
  `ticontrol/static/vendor/` y `drf-spectacular-sidecar`. Una vez levantado el
  entorno, la interfaz, las etiquetas y la documentación funcionan sin internet.

## 2. Funcionalidad

- **Login y sesión:** autenticación contra Django, opción *Recordarme* con
  sesión extendida a 30 días, cierre de sesión y redirección segura a la
  pantalla solicitada.
- **Equipos:** inventario con métricas, búsqueda, filtro por estado, alta,
  edición y ficha técnica con responsable e historial. La ficha y la tabla
  permiten imprimir una etiqueta Code128 con el código del equipo.
- **Etiquetas:** JsBarcode genera el código de barras localmente y la vista de
  impresión aísla la etiqueta del resto de la interfaz. El código impreso se
  puede leer con el escáner del sistema.
- **Asignaciones:** vínculo equipo-empleado con fecha de devolución prevista,
  validación de disponibilidad, devolución e historial.
- **Mantenimiento:** revisiones y reparaciones que actualizan el estado del
  equipo en una transacción. El técnico autenticado solo puede registrarse a
  sí mismo; el administrador puede elegir el técnico responsable.
- **Escáner:** cámara con `BarcodeDetector` y respaldo automático a ZXing cuando
  el navegador no implementa la API nativa. Conserva el lector USB, el ingreso
  manual, la ficha completa y la impresión de etiquetas.
- **Roles:** el administrador gestiona equipos, asignaciones y devoluciones;
  el técnico puede consultar y registrar mantenimiento. La autorización real
  se aplica en el servidor.
- **Documentación:** OpenAPI interactivo en `/api/docs/`, esquema en
  `/api/schema/` y Redoc en `/api/redoc/`.

## 3. Inicio rápido con Docker

Requisitos: Docker Desktop con Docker Compose.

```powershell
cd ticontrol
Copy-Item .env.example .env
# Editar .env y cambiar DJANGO_SECRET_KEY si no es una demo local

docker compose up -d db
docker compose run --rm web python manage.py migrate
docker compose run --rm web python manage.py seed_demo
docker compose up -d web
```

Abrir **http://localhost:8000/**. El detalle del backend y las alternativas de
ejecución están en [`ticontrol/README.md`](ticontrol/README.md).

### URLs principales

| Pantalla | URL |
|---|---|
| Login | `http://localhost:8000/` |
| Equipos | `http://localhost:8000/equipos.html` |
| Asignaciones | `http://localhost:8000/asignaciones.html` |
| Mantenimiento | `http://localhost:8000/mantenimiento.html` |
| Escáner | `http://localhost:8000/escaner.html` |
| Admin de Django | `http://localhost:8000/admin/` |
| Health check | `http://localhost:8000/health/` |
| Documentación OpenAPI | `http://localhost:8000/api/docs/` |

### Credenciales de demostración

| Usuario | Contraseña | Rol | Acceso al admin |
|---|---|---|---|
| `admin` | `admin123` | Administrador | Sí, superusuario |
| `tecnico` | `tec123` | Técnico | No |
| `psanchez` | `tec123` | Técnico | No |
| `rdiaz` | `tec123` | Técnico | No |

Las credenciales son sintéticas y solo para la demostración académica.

## 4. API y permisos

La API usa autenticación por sesión de Django y CSRF para escrituras. Los
endpoints principales son:

| Método | Endpoint | Uso |
|---|---|---|
| `POST` | `/api/auth/login/` | Iniciar sesión |
| `GET` | `/api/auth/me/` | Usuario autenticado |
| `POST` | `/api/auth/logout/` | Cerrar sesión |
| `GET` | `/api/equipos/` | Listar inventario |
| `POST` | `/api/equipos/` | Crear equipo (solo admin) |
| `GET/PATCH` | `/api/equipos/<codigo>/` | Consultar o editar equipo |
| `GET` | `/api/equipos/disponibles/` | Equipos operativos sin asignación activa |
| `GET/POST` | `/api/asignaciones/` | Historial o nueva asignación (admin para escritura) |
| `POST` | `/api/asignaciones/<id>/devolver/` | Registrar devolución (admin) |
| `GET/POST` | `/api/mantenimientos/` | Historial o nueva intervención |
| `GET` | `/api/escaner/<codigo>/` | Ficha del equipo o `404` |
| `GET` | `/api/estadisticas/` | Métricas del dashboard |

Las reglas de negocio se validan en serializers y vistas: código y serie
únicos, una sola asignación activa por equipo, fechas coherentes, baja
prohibida con asignación activa y actualización atómica del estado por
mantenimiento.

## 5. Datos de demostración

`seed_demo` carga 4 usuarios, 5 áreas, 5 empleados, 8 equipos, 5 asignaciones
y 6 mantenimientos. Es idempotente.

```powershell
cd ticontrol

# Cargar o actualizar la demo
docker compose run --rm web python manage.py seed_demo

# Reiniciar la demo (borra los datos de las apps y vuelve a cargarlos)
docker compose run --rm web python manage.py seed_demo --reset
```

Los datos viven en PostgreSQL. Dos navegadores que inicien sesión contra el
mismo servidor ven los mismos registros; los cambios de uno aparecen al
recargar la pantalla del otro.

## 6. Pruebas y verificación

```powershell
cd ticontrol

# Suite completa: modelos, API, permisos, CSRF y aceptación del backend
docker compose run --rm web python manage.py test

# Validar el esquema OpenAPI
docker compose exec web python manage.py spectacular --file /tmp/schema.yml --validate

# Comprobar que no faltan migraciones
docker compose exec web python manage.py makemigrations --check --dry-run
```

La suite de Django tiene **41 pruebas en verde**. Incluye login/logout, CSRF,
protección de páginas, consistencia entre dos clientes, `403` del técnico,
código duplicado `400`, escáner `404`, asignación/devolución, mantenimiento,
estadísticas, documentación y bloqueo de credenciales demo en producción.

Las **3 pruebas E2E** viven en `tests/e2e/` y usan Playwright. Cubren dos
sesiones independientes (administrador y técnico), alta y duplicado, permisos
reales, asignación, devolución, mantenimiento, escáner, etiqueta Code128
decodificada por ZXing y respaldo ZXing con una cámara sintética:

```powershell
npm ci
npx playwright install chromium   # en Linux; en Windows se usa Edge por defecto
npm run test:e2e
```

El servidor demo debe estar activo en `http://127.0.0.1:8000` o Playwright
puede iniciarlo si Python y la base de datos están disponibles. Para dejar la
demo limpia después de las pruebas:

```powershell
cd ticontrol
docker compose run --rm web python manage.py seed_demo --reset
```

El workflow [`.github/workflows/ci.yml`](.github/workflows/ci.yml) ejecuta la
suite Django con PostgreSQL de servicio, la validación de producción y
`collectstatic`, y después las pruebas E2E con Chromium en cada push y pull
request.

Las capturas reales del manual se regeneran con la demo activa:

```powershell
npm run capture:manual
```

## 7. Estructura

```text
EScam-UNP/
├── README.md
├── PLAN-MEJORAS.md
├── render.yaml                # Blueprint de Render (web + PostgreSQL)
├── package.json               # Playwright E2E y capturas
├── playwright.config.cjs
├── tests/
│   ├── e2e/                   # flujo integral, etiqueta y ZXing
│   └── screenshots/           # generador de capturas del manual
├── .github/workflows/ci.yml   # Django + producción + Playwright
├── DOCUMENTOS/
│   ├── MANUAL-Frontend-TI.md
│   ├── CHECKLIST-PRODUCCION.md
│   └── capturas/              # capturas reales del manual
└── ticontrol/
    ├── manage.py
    ├── config/                 # settings, URLs, vistas de páginas y salud
    ├── apps/
    │   ├── api/                # DRF: serializers, vistas, permisos y tests
    │   ├── core/               # timestamps, seed_demo y check_production
    │   ├── usuarios/           # usuario personalizado y roles
    │   ├── inventario/         # áreas, empleados y equipos
    │   ├── asignaciones/       # asignaciones y restricciones
    │   └── mantenimiento/      # intervenciones técnicas
    ├── templates/              # cinco pantallas servidas por Django
    ├── static/
    │   ├── css/
    │   ├── js/
    │   │   ├── core/           # API, sesión, etiquetas y utilidades
    │   │   ├── data/           # adaptador TI.data -> API
    │   │   └── ...             # lógica de cada pantalla
    │   └── vendor/             # Bootstrap, Icons, jQuery, DataTables, JsBarcode y ZXing
    ├── database/               # schema.sql, seed.sql y queries.sql
    ├── scripts/                # export_sql.py y backup_restore.py
    ├── Dockerfile              # usuario sin privilegios + Gunicorn
    ├── compose.yaml
    ├── gunicorn.conf.py
    ├── requirements.txt
    └── README.md
```

## 8. Documentación

- [`ticontrol/README.md`](ticontrol/README.md): instalación, API, comandos y
  operación del backend.
- [`DOCUMENTOS/MANUAL-Frontend-TI.md`](DOCUMENTOS/MANUAL-Frontend-TI.md):
  manual de la interfaz, roles, capturas reales y guion de exposición.
- [`DOCUMENTOS/CHECKLIST-PRODUCCION.md`](DOCUMENTOS/CHECKLIST-PRODUCCION.md):
  evidencia local, seguridad, despliegue, respaldo y criterios de aceptación.
- [`PLAN-MEJORAS.md`](PLAN-MEJORAS.md): diagnóstico, arquitectura, fases y
  criterios de aceptación.

## 9. Despliegue en Render

El archivo [`render.yaml`](render.yaml) define el servicio web y PostgreSQL. El
build ejecuta `collectstatic`; el arranque ejecuta migraciones, las
verificaciones de producción y Gunicorn con WhiteNoise.

1. Subir el repositorio a GitHub.
2. En Render, **New → Blueprint**, conectar el repositorio y aplicar
   `render.yaml`.
3. En Render Shell, crear un administrador con contraseña única:

```bash
python manage.py createsuperuser
python manage.py shell -c "from apps.usuarios.models import Usuario; Usuario.objects.filter(is_superuser=True).update(rol='ADMIN')"
```

4. Verificar HTTPS, login, `/health/` y `/api/docs/`.

No ejecutar `seed_demo` en producción; `check_production` bloquea las
contraseñas académicas. El plan gratuito de Render puede suspenderse y su base
tiene vigencia limitada.

## 10. Respaldo y restauración

Con PostgreSQL activo:

```powershell
cd ticontrol
python scripts/backup_restore.py backup
python scripts/backup_restore.py verify
```

El respaldo queda en `backups/` (ignorado por Git) con SHA-256. La verificación
lo restaura en una base temporal y compara filas, tablas, restricciones e
índices. La prueba local del 26/10/2026 restauró 4 usuarios, 5 áreas, 5
empleados, 8 equipos, 5 asignaciones y 6 mantenimientos. Programar `backup` a
diario y `verify` semanalmente.

## 11. Estado de la Fase 4

La funcionalidad, las etiquetas, el escaneo extendido, la automatización
E2E/CI, la configuración de producción, el respaldo restaurado y el manual con
capturas están completos y verificados localmente. La única condición externa
pendiente es publicar en Render y registrar la URL HTTPS comprobada.
