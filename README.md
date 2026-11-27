# Sistema de Control de Equipos Informáticos (TI)

Sistema web para la gestión del parque informático de una universidad. La
interfaz es una **pantalla única** (`panel.html`) cuyas secciones y acciones se
derivan del rol del usuario; está integrada con una API Django REST Framework y
una base de datos PostgreSQL. No existe un frontend separado ni persistencia de
datos en el navegador.

> **Estado:** Fases 0–4 implementadas y verificadas localmente (26/10/2026).
> Con la Fase 5 (roles y pantalla única) el administrador y el técnico tienen
> funcionalidades claramente separadas: el admin gestiona equipos, asignaciones,
> usuarios y catálogos; el técnico solo consulta equipos, escanea y registra sus
> propios mantenimientos. La demo funciona con Docker, los datos son compartidos
> entre navegadores, las etiquetas Code128 se imprimen desde la interfaz y el
> flujo crítico se ejecuta con Playwright. La configuración de Render/Gunicorn/
> WhiteNoise, el respaldo restaurado y las capturas del manual están listos; la
> publicación HTTPS pública queda pendiente de conectar el repositorio a una
> cuenta de Render. Ver [`PLAN-MEJORAS.md`](PLAN-MEJORAS.md) y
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
  `login_required`. La interfaz es una única pantalla (`panel.html`) con
  secciones internas: la visibilidad de cada sección y de cada acción depende
  del rol del usuario autenticado.
- Las URLs legacy (`/equipos.html`, `/asignaciones.html`, …) redirigen a la
  sección correspondiente del panel para no romper enlaces ni favoritos.
- La sesión real vive en una cookie `HttpOnly` de Django. El frontend no
  guarda usuarios, contraseñas ni registros en `localStorage`.
- En la web, las operaciones de escritura exigen el token CSRF; la API responde
  `401` cuando no hay sesión ni token válido y `403` cuando el rol no autoriza
  la operación.
- El escáner consulta la ficha completa del equipo en la API. Un código
  inexistente devuelve `404`.
- Bootstrap 5.3.3, Bootstrap Icons 1.11.3, jQuery 3.7.1, DataTables 2.1.8,
  JsBarcode 3.11.6, ZXing 0.21.3 y Swagger UI se sirven localmente desde
  `ticontrol/static/vendor/` y `drf-spectacular-sidecar`. Una vez levantado el
  entorno, la interfaz, las etiquetas y la documentación funcionan sin internet.
- El panel usa un **tema oscuro total** (fondo `#0D1017`, acentos
  turquesa/esmeralda, pills de estado translúcidos) con **sidebar oscuro** y
  barra superior con búsqueda global. El **login** es una composición
  split-screen clara: collage visual a la izquierda (oculto en móvil) y acceso
  con selector de perfil recordado a la derecha, implementado solo con CSS local
  y fuentes del sistema.

## 2. Funcionalidad

- **Login y sesión:** autenticación contra Django, opción *Recordarme* con
  sesión extendida a 30 días, selector de perfil recordado (solo usuario,
  nombre y rol; nunca contraseñas), acceso rápido con la credencial del
  navegador, cierre de sesión y redirección segura a la pantalla solicitada.
- **Panel único:** una sola pantalla con secciones (Panel, Equipos,
  Asignaciones, Mantenimiento, Escáner y Usuarios). El menú y las acciones se
  muestran u ocultan según el rol; forzar una sección ajena desde la URL es
  bloqueado también en el servidor.
- **Equipos:** inventario con métricas, búsqueda, filtro por estado, alta,
  edición y ficha técnica con responsable e historial. La ficha y la tabla
  permiten imprimir una etiqueta Code128 con el código del equipo.
- **Etiquetas:** JsBarcode genera el código de barras localmente y la vista de
  impresión aísla la etiqueta del resto de la interfaz. El código impreso se
  puede leer con el escáner del sistema.
- **Asignaciones (solo admin):** vínculo equipo-empleado con fecha de
  devolución prevista, validación de disponibilidad, devolución e historial.
  El técnico no accede a esta sección ni a sus endpoints.
- **Mantenimiento:** revisiones y reparaciones que actualizan el estado del
  equipo en una transacción. El técnico autenticado solo puede registrarse a
  sí mismo y solo ve sus propias intervenciones; el administrador ve el
  historial completo y elige el técnico responsable.
- **Escáner:** cámara con `BarcodeDetector` y respaldo automático a ZXing cuando
  el navegador no implementa la API nativa. Conserva el lector USB, el ingreso
  manual, la ficha completa y la impresión de etiquetas. Disponible para ambos
  roles; la cámara se apaga al cambiar de sección.
- **Usuarios (solo admin):** alta y edición de cuentas, rol (Administrador /
  Técnico), estado activo/inactivo y cambio de contraseña. El backend protege
  la cuenta propia y garantiza que siempre quede al menos un administrador
  activo.
- **Catálogos (solo admin):** alta de áreas y empleados desde la API (los
  equipos y las asignaciones los consumen).

### Matriz de roles

| Funcionalidad | Administrador | Técnico |
|---|---|---|
| Panel de control | Completo | Solo sus indicadores |
| Equipos (consultar) y escáner | ✅ | ✅ |
| Equipos (crear/editar) | ✅ | ❌ |
| Asignaciones y devoluciones | ✅ | ❌ (ni las ve) |
| Mantenimientos | Ve y registra todos | Ve y registra solo los suyos |
| Usuarios, áreas y empleados | ✅ | ❌ |

La autorización real se aplica en el servidor: el frontend oculta controles,
pero la API devuelve `403` si un técnico intenta una operación administrativa.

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
| Panel único (todas las secciones) | `http://localhost:8000/panel.html` |
| Panel → equipos | `http://localhost:8000/panel.html?seccion=equipos` |
| Panel → asignaciones | `http://localhost:8000/panel.html?seccion=asignaciones` |
| Panel → mantenimiento | `http://localhost:8000/panel.html?seccion=mantenimiento` |
| Panel → escáner | `http://localhost:8000/panel.html?seccion=escaner` |
| Panel → usuarios | `http://localhost:8000/panel.html?seccion=usuarios` |
| Admin de Django | `http://localhost:8000/admin/` |
| Health check | `http://localhost:8000/health/` |
| Documentación OpenAPI | `http://localhost:8000/api/docs/` |

Las URLs anteriores (`equipos.html`, `asignaciones.html`, `mantenimiento.html`
y `escaner.html`) redirigen a la sección correspondiente del panel.

### Credenciales de demostración

| Correo registrado | Contraseña | Rol | Acceso al admin |
|---|---|---|---|
| `admin@ticontrol.local` | `admin123` | Administrador | Sí, superusuario |
| `luis.garcia@ticontrol.local` | `tec123` | Técnico | No |
| `pedro.sanchez@ticontrol.local` | `tec123` | Técnico | No |
| `rosa.diaz@ticontrol.local` | `tec123` | Técnico | No |

Las credenciales son sintéticas y solo para la demostración académica.

## 4. API y permisos

La API usa sesión de Django y CSRF para la web, y JWT `Bearer` para Flutter.
Los listados aceptan `page`/`pageSize` y filtros opt-in sin cambiar la respuesta
que consume la web. Los endpoints principales son:

| Método | Endpoint | Uso |
|---|---|---|
| `POST` | `/api/auth/login/` | Iniciar sesión web |
| `GET` | `/api/auth/me/` | Usuario autenticado (cookie o JWT) |
| `POST` | `/api/auth/logout/` | Cerrar sesión web |
| `POST` | `/api/auth/password/` | Cambiar la contraseña propia |
| `POST` | `/api/auth/token/` | Obtener tokens JWT (Flutter) |
| `POST` | `/api/auth/token/refresh/` | Renovar y rotar el refresh token |
| `POST` | `/api/auth/token/blacklist/` | Invalidar un refresh token |
| `GET/PATCH` | `/api/perfil/` | Consultar o editar los datos propios de la cuenta |
| `GET` | `/api/equipos/` | Listar inventario (ambos roles) |
| `POST` | `/api/equipos/` | Crear equipo (solo admin) |
| `GET/PATCH` | `/api/equipos/<codigo>/` | Consultar o editar equipo (edición solo admin) |
| `GET` | `/api/equipos/disponibles/` | Equipos operativos sin asignación activa (solo admin) |
| `GET/POST` | `/api/asignaciones/` | Historial o nueva asignación (solo admin) |
| `POST` | `/api/asignaciones/<id>/devolver/` | Registrar devolución (solo admin) |
| `GET/POST` | `/api/mantenimientos/` | Historial o nueva intervención (el técnico solo ve las suyas) |
| `GET` | `/api/escaner/<codigo>/` | Ficha del equipo o `404` (ambos roles) |
| `GET` | `/api/estadisticas/` | Métricas del panel (reducidas para el técnico) |
| `GET/POST` | `/api/usuarios/` | Listar o crear usuarios (solo admin) |
| `GET/PATCH` | `/api/usuarios/<username>/` | Consultar o editar rol, estado y contraseña (solo admin) |
| `GET/POST` | `/api/areas/` | Catálogo de áreas (solo admin) |
| `GET/POST` | `/api/empleados/` | Catálogo de empleados (solo admin) |
| `GET` | `/api/tecnicos/` | Catálogo de técnicos (solo admin) |

Las reglas de negocio se validan en serializers y vistas: código y serie
únicos, una sola asignación activa por equipo, fechas coherentes, baja
prohibida con asignación activa, actualización atómica del estado por
mantenimiento, un técnico no puede ver intervenciones ajenas y el sistema
no puede quedarse sin administradores activos.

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

La suite de Django tiene **114 pruebas en verde**. Incluye login/logout, CSRF,
JWT con refresh rotativo y blacklist, bloqueo por intentos fallidos, protección
de páginas, consistencia entre dos clientes, `403` del técnico en asignaciones
y catálogos, filtro de mantenimientos por técnico, paginación y filtros
opt-in, código duplicado `400`, escáner `404`, asignación/devolución,
mantenimiento, estadísticas por rol, perfil y contraseña, gestión de usuarios
(alta, edición, protecciones de la cuenta propia y del último administrador),
catálogos, documentación y bloqueo de credenciales demo en producción.

Las **8 pruebas E2E** viven en `tests/e2e/` y usan Playwright. Cubren la
pantalla única con dos sesiones independientes (administrador y técnico), la
visibilidad de secciones según el rol (el técnico no ve Asignaciones ni
Usuarios ni puede forzarlas por URL), inventario responsive, perfil individual
y autoedición, gestión de usuarios, escáner, etiqueta Code128 decodificada por
ZXing, respaldo ZXing con una cámara sintética, acceso con correo institucional
y perfil recordado:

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
    ├── templates/              # index.html (login) y panel.html (pantalla única)
    ├── static/
    │   ├── css/
    │   ├── js/
    │   │   ├── core/           # API, sesión, etiquetas y utilidades
    │   │   ├── data/           # adaptador TI.data -> API
    │   │   ├── panel.js        # enrutador de secciones de la pantalla única
    │   │   └── ...             # lógica de cada sección (equipos, asignaciones, …)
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
