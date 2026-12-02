# Sistema de Control de Equipos Informáticos (TI)

Sistema web para la gestión del parque informático de una universidad. La
interfaz web es una **pantalla única** (`panel.html`) cuyas secciones y acciones
se derivan del rol del usuario; está integrada con una API Django REST Framework
y una base de datos PostgreSQL. La web no guarda datos de negocio en el
navegador. Además, `flutter_prototipo/` contiene el cliente Flutter para
Android, Windows y Web, conectado a la misma API mediante JWT y almacenamiento
seguro de tokens.

> **Estado:** versión 3.0.0+3 del cliente Flutter consolidada localmente
> (02/12/2026), sobre el backend v2.0 refactorizado. El administrador gestiona
> facultades, equipos, asignaciones, usuarios y solicitudes; el técnico consulta
> y registra mantenimientos dentro de sus coberturas; el solicitante consulta
> su facultad, sus equipos asignados y sus solicitudes. Las asignaciones apuntan
> directamente a un usuario solicitante activo de la misma facultad y conservan
> un nombre histórico. La sincronización Flutter es de 10 segundos. Se
> verificaron 52 pruebas Flutter, 171 pruebas Django, 10 E2E web y 11 E2E de
> Flutter Web con capturas; el build Web terminó correctamente. Android,
> Windows, dispositivos físicos, respaldo productivo, publicación HTTPS y
> aprobación formal siguen pendientes. La publicación HTTPS pública queda
> pendiente de conectar el repositorio a una cuenta externa.
> Ver [plan de entrega](DOCUMENTOS/CHECKLIST-ENTREGA-FLUTTER.md),
> [notas de versión](DOCUMENTOS/NOTAS-VERSION-3.0.0.md) y
> [checklist de producción](DOCUMENTOS/CHECKLIST-PRODUCCION.md).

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
  Fuente de verdad de facultades, usuarios, equipos, asignaciones,
  mantenimientos y solicitudes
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
- El cliente Flutter comparte la paleta y el flujo principal, con plataformas
  `android/`, `windows/` y `web/` generadas con Flutter 3.50.1 y bundle ID
  `pe.edu.unp.ticontrol`. Usa JWT, refresh rotativo y repositorios API; los datos
  simulados quedan como apoyo para pruebas.

## 2. Funcionalidad

- **Login y sesión:** autenticación contra Django, opción *Recordarme* con
  sesión extendida a 30 días, selector de perfil recordado (solo usuario,
  nombre y rol; nunca contraseñas), acceso rápido con la credencial del
  navegador, cierre de sesión y redirección segura a la pantalla solicitada.
- **Panel único:** una sola pantalla con secciones (Panel, Equipos,
  Facultades, Asignaciones, Mantenimiento, Mis equipos, Solicitudes, Escáner,
  Usuarios y Auditoría). El menú y las acciones se muestran u ocultan según el
  rol; forzar una sección ajena desde la URL es bloqueado también en el servidor.
- **Equipos:** inventario con métricas, búsqueda, filtro por estado y facultad,
  alta, edición y ficha técnica con responsable e historial. La facultad es
  obligatoria y la ubicación física se guarda en `Equipo.ubicacion`. La ficha y la
  tabla permiten imprimir una etiqueta Code128 con el código del equipo.
- **Etiquetas:** JsBarcode genera el código de barras localmente y la vista de
  impresión aísla la etiqueta del resto de la interfaz. El código impreso se
  puede leer con el escáner del sistema.
- **Asignaciones (solo admin):** vínculo entre un equipo operativo y un usuario
  activo con rol `SOLICITANTE` de la misma facultad. Incluye fecha de entrega,
  devolución prevista, devolución e historial. `responsable_nombre` conserva el
  nombre histórico de asignaciones antiguas sin cuenta. El técnico no accede a
  esta sección ni a sus endpoints.
- **Mantenimiento:** revisiones y reparaciones que actualizan el estado del
  equipo en una transacción. El técnico autenticado solo puede registrarse a
  sí mismo y ve las intervenciones propias o registradas por él; el administrador
  ve el historial completo y elige el técnico responsable.
- **Escáner:** cámara con `BarcodeDetector` y respaldo automático a ZXing cuando
  el navegador no implementa la API nativa. Conserva el lector USB, el ingreso
  manual, la ficha completa y la impresión de etiquetas. El alcance depende del
  rol; la cámara se apaga al cambiar de sección.
- **Usuarios (solo admin):** alta y edición de cuentas, rol (Administrador /
  Técnico / Solicitante), facultad directa para solicitantes, coberturas para
  técnicos, estado activo/inactivo y cambio de contraseña. El backend protege la
  cuenta propia y garantiza que siempre quede al menos un administrador activo.
- **Facultades (solo admin para escritura):** catálogo con código automático,
  activación/desactivación y alcance de técnicos y solicitantes. No hay
  catálogos de áreas ni empleados.
- **Mis equipos y solicitudes:** “Mis equipos” filtra asignaciones activas por
  `responsable = request.user`. El solicitante puede reportar fallas de equipos
  operativos o en reparación de su facultad, aunque no estén asignados a él.

### Matriz de roles

| Funcionalidad | Administrador | Técnico | Solicitante |
|---|---|---|---|
| Panel de control | Completo | Solo sus indicadores | Su facultad y actividad |
| Equipos y escáner | Todos | Sus facultades | Su facultad, lectura |
| Equipos (crear/editar) | Sí | No | No |
| Asignaciones y devoluciones | Sí | No | No |
| Mis equipos | Sí (si es responsable) | Sí (si es responsable) | Asignaciones activas propias |
| Mantenimientos | Ve y registra todos | Ve propios o registrados por él; registra para sí | No |
| Solicitudes | Todas | Asignadas o pendientes de sus facultades | Propias; crea en su facultad |
| Usuarios y facultades | Sí (escritura) | No | No (facultades solo lectura) |

La autorización real se aplica en el servidor: el frontend oculta controles,
pero la API devuelve `403` si el rol no autoriza la operación.

- **Documentación:** OpenAPI interactivo en `/api/docs/`, esquema en
  `/api/schema/` y Redoc en `/api/redoc/`. Están disponibles en desarrollo y se
  ocultan en producción salvo que `DJANGO_SERVE_API_DOCS=True` se configure de
  forma explícita.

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
| `juan.perez@ticontrol.local` | `sol123` | Solicitante | No |
| `maria.torres@ticontrol.local` | `sol123` | Solicitante | No |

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
| `GET` | `/api/equipos/` | Listar inventario según rol y facultad |
| `POST` | `/api/equipos/` | Crear equipo (solo admin) |
| `GET/PATCH` | `/api/equipos/<codigo>/` | Consultar o editar equipo (edición solo admin) |
| `GET` | `/api/equipos/disponibles/` | Equipos operativos sin asignación activa (solo admin) |
| `GET/POST` | `/api/asignaciones/` | Historial o nueva asignación a solicitante activo (solo admin) |
| `GET` | `/api/asignaciones/<id>/` | Detalle de asignación (solo admin) |
| `POST` | `/api/asignaciones/<id>/devolver/` | Registrar devolución (solo admin) |
| `GET` | `/api/mis-equipos/` | Asignaciones activas con `responsable=request.user` |
| `GET/POST` | `/api/mantenimientos/` | Historial o nueva intervención (el técnico ve propios o registrados por él) |
| `GET` | `/api/escaner/<codigo>/` | Ficha del equipo o `404` (según alcance) |
| `GET` | `/api/estadisticas/` | Métricas del panel según rol |
| `GET/POST` | `/api/usuarios/` | Listar o crear usuarios (solo admin) |
| `GET/PATCH` | `/api/usuarios/<username>/` | Consultar o editar rol, estado y contraseña (solo admin) |
| `GET/POST` | `/api/facultades/` | Catálogo de facultades (escritura solo admin) |
| `GET/PATCH/PUT` | `/api/facultades/<id>/` | Detalle o edición de facultad (solo admin) |
| `GET` | `/api/tecnicos/` | Catálogo de técnicos activos (solo admin) |
| `GET/POST` | `/api/solicitudes/` | Solicitudes según alcance; alta de admin o solicitante |
| `GET/PATCH` | `/api/solicitudes/<id>/` | Detalle y transiciones permitidas |

No existen endpoints `/api/areas/` ni `/api/empleados/`.

Las reglas de negocio se validan en serializers y vistas: código y serie
únicos, una sola asignación activa por equipo, responsable solicitante activo con
la misma facultad que el equipo, fechas coherentes, baja prohibida con asignación
activa, actualización atómica del estado por mantenimiento, un técnico no puede
ver intervenciones ajenas y el sistema no puede quedarse sin administradores
activos. El login usa usuario o correo y no recibe `empleadoId`.

## 5. Datos de demostración

`seed_demo` carga 9 usuarios, 14 facultades, 140 equipos, 5 asignaciones,
6 mantenimientos y 1 solicitud de demostración. Cada facultad recibe 10 equipos,
todos `OPERATIVO` o `EN_REPARACION`; los equipos adicionales se marcan como
sintéticos. Es idempotente. Los solicitantes tienen facultad directa; las
asignaciones usan sus cuentas como responsables.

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

> **Artefactos SQL:** `ticontrol/database/schema.sql` y `seed.sql` todavía son
> volcados históricos previos al refactor y no deben restaurarse como esquema
> vigente. No fue posible regenerarlos en un PostgreSQL aislado en este entorno;
> consulta la advertencia y el procedimiento en
> [`ticontrol/database/README.md`](ticontrol/database/README.md).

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

La paridad entre OpenAPI y las rutas del cliente Flutter se verifica desde la
raíz del repositorio, porque necesita leer `flutter_prototipo/`:

```powershell
python ticontrol/scripts/check_flutter_api_parity.py
```

La suite de Django cubre login/logout, CSRF, JWT con refresh rotativo y
blacklist, bloqueo por intentos fallidos, protección de páginas, consistencia
entre dos clientes, permisos por rol y facultad, filtro de mantenimientos por
técnico, paginación y filtros opt-in, código duplicado `400`, escáner `404`,
asignación/devolución con responsable solicitante, mantenimiento, estadísticas
por rol, perfil y contraseña, gestión de usuarios, documentación y bloqueo de
credenciales demo en producción. Ejecutar la suite para registrar el conteo
vigente; no se declara aquí un total posterior al refactor sin esa ejecución.

Las pruebas E2E viven en `tests/e2e/` y usan Playwright. Cubren la pantalla
única con sesiones independientes, visibilidad de secciones según el rol,
inventario responsive, perfil individual y autoedición, gestión de usuarios,
escáner, etiqueta Code128 decodificada por ZXing, respaldo ZXing con una cámara
sintética, acceso con correo institucional y perfil recordado:

```powershell
npm ci
npm run test:e2e:isolated
```

El runner aislado crea una base SQLite temporal, carga la demo sintética y
levanta Django en `http://127.0.0.1:8123`; elimina la base al finalizar. Las
E2E rechazan los puertos 8000 (datos reales) y 8010 (demo persistente). No es
necesario reiniciar la demo ni ejecutar `seed_demo --reset` sobre datos reales.

### Prototipo Flutter

Con Flutter 3.50.1 instalado y las plataformas ya versionadas:

```powershell
cd flutter_prototipo
flutter pub get
flutter analyze
flutter test
flutter build web --release --dart-define=APP_ENV=demo

# Desde la raíz del repositorio
cd ..
npm run test:flutter:isolated
python ticontrol/scripts/run_flutter_e2e.py
```

La integración Flutter con WebDriver (`npm run test:flutter:isolated`) usa
`flutter drive` en Edge/Chrome headless, levanta Django en
`http://127.0.0.1:8123`, Flutter Web en el puerto 8124 y el WebDriver en el
puerto 4444, y elimina la base temporal al finalizar. Requiere
`msedgedriver` o `chromedriver` compatible en `PATH`, o las variables
`MSEDGEDRIVER`/`CHROMEDRIVER` con la ruta del ejecutable. Cubre login y menús
de los tres roles, inventario compartido y propagación de un cambio externo al
perfil dentro del ciclo de 10 segundos.

La aceptación E2E de Flutter Web (`python ticontrol/scripts/run_flutter_e2e.py`)
crea una SQLite temporal, levanta Django en `http://127.0.0.1:8124`, publica el
build estático en `http://127.0.0.1:8130` y ejecuta 11 recorridos Playwright con
Edge, incluidas capturas en `DOCUMENTOS/capturas/flutter/`. Con `--skip-build`
reutiliza el build y verifica que `API_BASE_URL` esté embebida en
`main.dart.js`. Ninguno de los dos recorridos usa los puertos 8000 (datos
reales) ni 8010 (demo persistente).

Para producción defina `APP_ENV=prod` y `API_BASE_URL` HTTPS. La configuración
de firma Android y los requisitos de Windows están en la
[guía de instalación y distribución](DOCUMENTOS/GUIA-INSTALACION-DISTRIBUCION.md).

El bundle ID Android es `pe.edu.unp.ticontrol`. Para ejecutar en web local puede
usarse `flutter run -d edge`; APK y Windows requieren Android SDK y Visual
Studio con el workload “Desktop development with C++”, además del Modo de
desarrollador en Windows. No son necesarios para `analyze`, `test` ni el build
web.

El workflow [`.github/workflows/ci.yml`](.github/workflows/ci.yml) ejecuta la
suite Django con PostgreSQL de servicio, la validación de producción,
`collectstatic`, la paridad OpenAPI/Flutter, las pruebas E2E con Chromium y
`flutter analyze` + `flutter test` + build Web en cada push y pull request.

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
├── .github/workflows/ci.yml   # Django + Flutter + producción + Playwright
├── DOCUMENTOS/
│   ├── MANUAL-Frontend-TI.md
│   ├── CHECKLIST-PRODUCCION.md
│   └── capturas/              # capturas reales del manual
├── flutter_prototipo/         # Cliente Flutter (Android/Windows/Web)
│   ├── android/               # applicationId pe.edu.unp.ticontrol
│   ├── windows/
│   ├── web/
│   ├── lib/                   # cliente Flutter con JWT y repositorios API
│   ├── test/                  # pruebas del cliente Flutter
│   └── pubspec.yaml
└── ticontrol/
    ├── manage.py
    ├── config/                 # settings, URLs, vistas de páginas y salud
    ├── apps/
    │   ├── api/                # DRF: serializers, vistas, permisos y tests
    │   ├── core/               # timestamps, seed_demo y check_production
    │   ├── usuarios/           # usuario personalizado y roles
    │   ├── inventario/         # facultades y equipos
    │   ├── asignaciones/       # asignaciones y restricciones
    │   └── mantenimiento/      # intervenciones y solicitudes
    ├── templates/              # index.html (login) y panel.html (pantalla única)
    ├── static/
    │   ├── css/
    │   ├── js/
    │   │   ├── core/           # API, sesión, etiquetas y utilidades
    │   │   ├── data/           # adaptador TI.data -> API
    │   │   ├── panel.js        # enrutador de secciones de la pantalla única
    │   │   └── ...             # lógica de cada sección (equipos, asignaciones, …)
    │   └── vendor/             # Bootstrap, Icons, jQuery, DataTables, JsBarcode y ZXing
    ├── database/               # dumps históricos, consultas y advertencias
    ├── scripts/                # export_sql.py y backup_restore.py
    ├── Dockerfile              # usuario sin privilegios + Gunicorn
    ├── compose.yaml
    ├── gunicorn.conf.py
    ├── requirements.txt
    └── README.md
```

## 8. Documentación

- [`ticontrol/README.md`](ticontrol/README.md): notas de instalación y operación
  del backend; contiene secciones históricas anteriores al refactor.
- [`DOCUMENTOS/MANUAL-Frontend-TI.md`](DOCUMENTOS/MANUAL-Frontend-TI.md):
  manual de la interfaz, roles, capturas reales y guion de exposición.
- [`DOCUMENTOS/CHECKLIST-PRODUCCION.md`](DOCUMENTOS/CHECKLIST-PRODUCCION.md):
  evidencia histórica, seguridad, despliegue, respaldo y criterios de aceptación.
- [`DOCUMENTOS/CHECKLIST-ENTREGA-FLUTTER.md`](DOCUMENTOS/CHECKLIST-ENTREGA-FLUTTER.md):
  fases 0–9, resultados verificados y pendientes externos.
- [`DOCUMENTOS/MANUAL-USUARIO-FLUTTER.md`](DOCUMENTOS/MANUAL-USUARIO-FLUTTER.md):
  uso por rol, sesión, sincronización, escáner y errores.
- [`DOCUMENTOS/GUIA-INSTALACION-DISTRIBUCION.md`](DOCUMENTOS/GUIA-INSTALACION-DISTRIBUCION.md):
  compilación Web/Android/Windows, firma, backend y distribución.
- [`DOCUMENTOS/GUIA-RED-PERMISOS.md`](DOCUMENTOS/GUIA-RED-PERMISOS.md):
  red, CORS/TLS, permisos y diagnóstico.
- [`DOCUMENTOS/INVENTARIO-ENTREGA.md`](DOCUMENTOS/INVENTARIO-ENTREGA.md),
  [`ACTA-ACEPTACION.md`](DOCUMENTOS/ACTA-ACEPTACION.md) y
  [`PLAN-SOPORTE-REVERSION.md`](DOCUMENTOS/PLAN-SOPORTE-REVERSION.md):
  custodios, aceptación, respaldo y reversión.
- [`DOCUMENTOS/LICENCIAS-DEPENDENCIAS.md`](DOCUMENTOS/LICENCIAS-DEPENDENCIAS.md):
  licencias directas, avisos y pendientes de distribución.
- [`PLAN-MEJORAS.md`](PLAN-MEJORAS.md): diagnóstico y fases históricas; no usar
  sus modelos de áreas/empleados como diseño vigente.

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

4. Verificar HTTPS, login, `/health/`, cabeceras y que `/api/docs/` permanezca oculto salvo habilitación explícita.

No ejecutar `seed_demo` en producción; `check_production` bloquea las
contraseñas `admin123`, `tec123` y `sol123`. El plan gratuito de Render puede
suspenderse y su base tiene vigencia limitada.

## 10. Respaldo y restauración

Con PostgreSQL activo:

```powershell
cd ticontrol
python scripts/backup_restore.py backup
python scripts/backup_restore.py verify
```

El respaldo queda en `backups/` (ignorado por Git) con SHA-256. La verificación
lo restaura en una base temporal y compara filas de las tablas de aplicación,
migraciones, tablas, restricciones e índices. La evidencia del 26/10/2026 que
menciona áreas y empleados es histórica y no valida el esquema refactorizado.
El esquema actual se verificó el 29/11/2026 (dump de 72,2 KiB, SHA-256
`cbbf85641de1b3f7c7df8f6f1dac4fc1e70fb5e053b718f592e80b1b43fee6bc`) y se
repitió el 30/11/2026 (72,1 KiB, SHA-256
`01439b55ed6d4fc4d126a1d720455681b8355a70d89bc2782e1220c39da67573`), con
conteos y estructura coincidentes. Programar `backup` a diario y `verify`
semanalmente en el entorno productivo.

## 11. Estado de las versiones 2.0 y 3.0.0+3

La funcionalidad Web/backend, las etiquetas, el escaneo extendido, la
automatización E2E/CI y la configuración de producción están implementados. El
refactor de responsables eliminó los modelos `Empleado`/`Area` y sus endpoints;
las asignaciones nuevas usan la cuenta del solicitante y las antiguas conservan
`responsable_nombre`. El cliente Flutter 3.0.0+3 cubre los flujos de los tres
roles, sincronización de 10 segundos y configuración de release.

El respaldo/restauración del esquema actual se verificó localmente en bases
temporales y las capturas de aceptación Flutter se regeneraron con la suite E2E.
La publicación en Render, la compilación/firma Android y Windows, el respaldo
productivo, las pruebas físicas, la URL HTTPS y la aceptación formal siguen
pendientes. El build Web local es una evidencia de compilación, no de
despliegue productivo.
