# Plan de mejora — Sistema de Control de Equipos Informáticos (TI)

> **Advertencia de vigencia (28/11/2026):** este documento conserva el plan y
> la evidencia de las fases iniciales. Es contexto histórico, no el diseño
> vigente. El sistema actual incluye el rol `SOLICITANTE`, facultades y
> coberturas, solicitudes por facultad y `Asignacion.responsable`; ya no existen
> `Area`, `Empleado` ni endpoints de áreas/empleados. Consultar
> [`README.md`](README.md), [`PLAN-FACULTADES.md`](PLAN-FACULTADES.md) y
> [`DOCUMENTOS/CONTRATO-API.md`](DOCUMENTOS/CONTRATO-API.md).

## Estado de la entrega vigente (12/12/2026)

Las migraciones y los SQL de entrega usan facultades y responsables vinculados
a cuentas `SOLICITANTE`. La restauración aislada y las consultas se comprueban
con los [SQL de entrega](ticontrol/database/README.md).

| Mejora | Estado y alcance vigente |
|---|---|
| Búsqueda general | La barra superior filtra la sección activa. La búsqueda entre secciones queda pendiente y debe respetar el alcance de cada rol. |
| Enviar un equipo a mantenimiento | El solicitante reporta la falla. El técnico autorizado registra una intervención con resultado **En reparación**. La selección de la intervención al cerrar una solicitud en el panel web corresponde al [PR #1](https://github.com/miltondavidchapy159632-crypto/Escaner_Unp/pull/1). |
| Alta delegada de equipos | El administrador realiza el alta actualmente. La mejora pendiente es habilitar un rol con permiso para registrar equipos y validar ese alcance en la API y los clientes. |
| Resumen para el administrador | El [resumen operativo](DOCUMENTOS/README.md#resumen-para-el-administrador) reúne los recorridos y documentos vigentes. La exportación general a PDF figura entre los extras del plan. |
| Publicación por HTTPS | El Blueprint prepara la demo en Render con PostgreSQL 16 y el primer administrador. Quedan por validar la URL pública, las pruebas físicas, el respaldo del entorno publicado y el acta. [Guía de publicación](DOCUMENTOS/GUIA-INSTALACION-DISTRIBUCION.md#6-backend) |

---

> **Fecha:** 26/10/2026<br>
> **Estado actual:** Fases 0–5 implementadas y verificadas localmente (16/11/2026). El frontend y el backend están unificados en `ticontrol/`: Django sirve el login y la pantalla única `panel.html` con secciones por rol, la API DRF usa autenticación por sesión y CSRF, y PostgreSQL es la fuente de verdad. La Fase 3 añade etiquetas Code128, respaldo ZXing y pruebas E2E con GitHub Actions. La Fase 4 añade Render/Gunicorn/WhiteNoise, HTTPS/HSTS, respaldo restaurado, capturas reales y checklist de producción. La Fase 5 separa por completo los roles (admin vs técnico) y consolida la interfaz en una sola pantalla con gestión de usuarios. La publicación HTTPS pública queda pendiente de conectar el repositorio a Render.<br>
> **Objetivo:** convertir la maqueta en un sistema completo Django + PostgreSQL, defendible en la universidad y desplegable.

---

## 1. Diagnóstico del proyecto actual

### 1.1 Lo que ya está bien

- Las 5 pantallas están maquetadas y son coherentes: login, equipos, asignaciones, mantenimiento y escáner.
- Se usan Bootstrap 5, Bootstrap Icons y DataTables; el diseño es responsive y se ve profesional.
- Ya están identificados los endpoints futuros y las reglas de negocio principales.
- El escáner tiene una base correcta: cámara con `getUserMedia`, ingreso manual y simulación.
- La documentación del proyecto (arquitectura, diagramas, ERD y comunicaciones) es bastante completa.

### 1.2 Brechas críticas

| # | Hallazgo | Evidencia | Impacto | Corrección |
|---|---|---|---|---|
| 1 | El login no redirige | `assets/js/login.js`: la línea `window.location.href = 'equipos.html'` está comentada | Después de iniciar sesión el usuario se queda en el login; la demo no avanza | Descomentar/implementar la redirección y probar el flujo completo |
| 2 | No hay protección de rutas | `equipos.js`, `asignaciones.js`, etc. usan por defecto `rol: "administrador"` si no hay sesión | Se puede abrir una pantalla interna sin autenticarse y ver acciones de administrador | Redirigir a `index.html` si no hay sesión; validar siempre en el backend |
| 3 | Los datos están duplicados y no son consistentes entre pantallas | Cada JS tiene su propio `MOCK_EQUIPOS`, `MOCK_ASIGNACIONES`, etc. | Un equipo creado en Equipos no aparece en Asignaciones; el escáner solo conoce 3 equipos | Una sola fuente de datos: API real o, mientras tanto, un módulo `mock-data.js` compartido |
| 4 | El mantenimiento no actualiza el estado del equipo | `mantenimiento.js`: solo muestra el mensaje “Estado actualizado” | El inventario y el historial quedan desincronizados | Guardar intervención + cambio de estado en una transacción del backend |
| 5 | `fechaPrevista` se captura pero se descarta | `asignaciones.js`: el formulario la pide, pero el objeto guardado no la incluye | Se pierde la fecha de devolución prevista | Agregar `fecha_devolucion_prevista` al modelo y a la API |
| 6 | Riesgo de XSS al insertar datos con `innerHTML` | `equipos.js`, `asignaciones.js`, `mantenimiento.js`, `escaner.js` | Si un usuario guarda HTML malicioso, se ejecuta en el navegador de otro | Escapar HTML o construir el DOM con `textContent`; el backend también debe validar |
| 7 | Fechas calculadas en UTC | `new Date().toISOString().split('T')[0]` en varios archivos | En Perú (UTC-5), después de las 19:00 el “hoy” pasa al día siguiente | Helper de fecha local (`getFullYear`, `getMonth`, `getDate`) |
| 8 | Los mensajes de validación del login no se ven | El `.invalid-feedback` está fuera del `.input-group` | Al enviar vacío solo se ven bordes rojos, sin texto explicativo | Mover el feedback dentro del `input-group` o usar validación personalizada |
| 9 | El escaneo real no está implementado | `escaner.js` solo simula la lectura | No se puede demostrar el escaneo con cámara | Integrar ZXing/Quagga o priorizar el lector USB + ingreso manual |
| 10 | Dependencias solo por CDN | Los 5 HTML cargan Bootstrap/DataTables desde jsDelivr | Si el laboratorio no tiene internet, la interfaz se rompe | Copiar las librerías a `assets/vendor/` o usar un build local |
| 11 | No hay control de versiones | La carpeta no es un repositorio Git | Se pierden cambios y no hay historial para la entrega | `git init`, `.gitignore`, README y commits por fase |
| 12 | No hay pruebas | No existen tests de frontend ni de backend | Los errores se detectan recién en la exposición | Tests de Django para reglas críticas + checklist manual del frontend |

### 1.3 Conclusión del diagnóstico

La maqueta es una buena base visual, pero **el sistema como tal todavía no existe**: no persiste datos, no autentica de verdad y no aplica las reglas de negocio en el servidor. La mejora principal no es “más CSS”, sino **construir la capa Django + PostgreSQL** y conectar el frontend a ella.

### 1.4 Estado tras la Fase 0 (26/10/2026)

| Brecha del diagnóstico | Estado |
|---|---|
| 1. Login no redirige | **Corregido**: login → `equipos.html`, con spinner y mensaje de bienvenida |
| 2. Sin protección de rutas | **Mitigado en el frontend**: `guard.js` redirige al login; la autorización real queda para Django |
| 3. Datos duplicados/inconsistentes | **Corregido en la demo**: `mock-data.js` + `demo-store.js` como fuente única con persistencia local |
| 4. Mantenimiento no actualizaba el estado | **Corregido en la demo**: la intervención y el cambio de estado se guardan juntos |
| 5. `fechaPrevista` se descartaba | **Corregido**: se guarda, se muestra en tabla/detalle y se valida |
| 6. Riesgo de XSS | **Corregido en el frontend**: escape de HTML en tablas y fichas; Django debe validar al recibir datos |
| 7. Fechas en UTC | **Corregido**: helper `TI.utils.hoyLocal()` y formato local |
| 8. Feedback del login invisible | **Corregido**: `.invalid-feedback` dentro del `input-group` con `has-validation` |
| 9. Escaneo real ausente | **Completado en Fase 3**: `BarcodeDetector` con respaldo ZXing, lector USB e ingreso manual |
| 10. Dependencias solo por CDN | **Corregido**: Bootstrap, Icons, jQuery y DataTables locales en `assets/vendor/` |
| 11. Sin control de versiones | **Corregido**: repositorio Git, `.gitignore` y README de ejecución |
| 12. Sin pruebas | **Completado**: 41 pruebas Django, 3 E2E de Playwright y CI con PostgreSQL |

**Conclusión:** la Fase 0 deja una demo defendible y reproducible, pero sigue siendo una demostración. La persistencia real, la autenticación y las restricciones concurrentes se implementan en la Fase 1/2.

### 1.5 Estado tras la Fase 1 (26/10/2026)

| Elemento | Estado |
|---|---|
| PostgreSQL 16 en Docker Compose | **Completado**: volumen `ticontrol_pgdata`, healthcheck y `.env`. |
| Proyecto Django y usuario personalizado | **Completado**: Django 5.2.18, `AUTH_USER_MODEL = usuarios.Usuario`, roles `ADMIN`/`TECNICO`. |
| Modelos y migraciones | **Completado**: áreas, empleados, equipos, asignaciones y mantenimientos; source of truth en migraciones. |
| Admin de Django | **Completado**: búsqueda, filtros, autocompletado y validaciones de modelo. |
| Datos de demostración | **Completado**: `seed_demo` idempotente y `seed_demo --reset`; 4 usuarios, 5 áreas, 5 empleados, 8 equipos, 5 asignaciones y 6 mantenimientos. |
| Restricciones SQL | **Completado**: código único y en mayúsculas, serie única no vacía, una asignación activa por equipo y fechas coherentes. |
| Artefactos SQL | **Completado**: `database/schema.sql`, `database/seed.sql` y `database/queries.sql`; script reproducible `scripts/export_sql.py` y restauración verificada en una base temporal. |
| Pruebas y persistencia | **Completado**: 20 pruebas Django en Fase 1; la suite acumulada de la Fase 2 tiene 39. Datos conservados al reiniciar el contenedor de PostgreSQL. |
| API JSON y conexión del frontend | **Completado en la Fase 2**: DRF, sesión, CSRF, permisos, serializers, endpoints, OpenAPI y frontend servido por Django. |

**Conclusión:** el sistema ya tiene una base de datos real, protegida por restricciones y administrable, sobre la cual se construyó la API y se conectó el frontend sin rehacer el modelo.

### 1.6 Estado tras la Fase 2 (26/10/2026)

| Elemento | Estado |
|---|---|
| Frontend unificado | **Completado**: las cinco pantallas viven en `ticontrol/templates/` y los assets en `ticontrol/static/`; ya no existe `Interfax/`. |
| Autenticación real | **Completado**: login/logout por sesión de Django con cookie `HttpOnly`; el navegador no guarda usuarios ni datos en `localStorage`. |
| CSRF y permisos | **Completado**: escrituras protegidas por CSRF; `401` sin sesión y `403` para operaciones de administrador ejecutadas por un técnico. |
| API y reglas de negocio | **Completado**: DRF, serializers, validación de códigos duplicados, asignación activa única, devolución transaccional y mantenimiento que actualiza el estado del equipo. |
| Escáner y dashboard | **Completado**: `GET /api/escaner/<codigo>/` devuelve la ficha o `404`; `GET /api/estadisticas/` alimenta las métricas. |
| Documentación | **Completado**: OpenAPI 3.0.3 en `/api/schema/`, Swagger UI offline en `/api/docs/` y Redoc en `/api/redoc/`. |
| Pruebas | **Completado**: 39 pruebas en verde; E2E con dos contextos de navegador validado en Edge headless. |

**Conclusión:** la demo ya es un sistema integrado: dos navegadores ven los mismos datos de PostgreSQL, la autorización se aplica en Django y las reglas críticas están cubiertas por pruebas.

### 1.7 Estado tras la Fase 3 (26/10/2026)

| Elemento | Estado |
|---|---|
| Etiquetas Code128 | **Completado**: JsBarcode 3.11.6 local, etiqueta de 78 × 46 mm desde la tabla, la ficha y el escáner, con hoja de impresión aislada. |
| Escaneo extendido | **Completado**: `BarcodeDetector` y respaldo automático a ZXing 0.21.3, conservando cámara, lector USB e ingreso manual. |
| Legibilidad de etiquetas | **Completado**: el E2E decodifica con ZXing el SVG generado por JsBarcode. |
| Pruebas E2E | **Completado**: 3 pruebas Playwright en `tests/e2e/` con dos sesiones, permisos, flujo operativo, etiqueta y cámara sintética. |
| Integración continua | **Completado**: GitHub Actions ejecuta 39 pruebas Django con PostgreSQL y el E2E con Chromium. |
| Dependencias locales | **Completado**: Bootstrap, Icons, jQuery, DataTables, JsBarcode y ZXing se sirven desde `static/vendor/`. |

**Conclusión:** la Fase 3 cierra los pendientes de etiquetas, compatibilidad de escaneo y automatización; el sistema queda listo para la Fase 4 de despliegue y endurecimiento.

### 1.8 Estado tras la Fase 4 (26/10/2026)

| Elemento | Estado |
|---|---|
| Configuración de producción | **Completado localmente**: `render.yaml`, Gunicorn 26.2.0, WhiteNoise 6.12.0, `dj-database-url`, `PORT`, `WEB_CONCURRENCY` y usuario de contenedor sin privilegios. |
| HTTPS y cabeceras | **Completado localmente**: proxy TLS, redirección HTTPS con `/health/` exento, HSTS de un año, cookies `Secure`, CSRF de confianza, `nosniff`, `X-Frame-Options` y `Referrer-Policy`. |
| Seguridad de producción | **Completado**: `DEBUG=False` obligatorio, secreto validado, `check --deploy` sin avisos y `check_production` que bloquea `admin123`/`tec123`. |
| Estáticos | **Completado**: build con `collectstatic` (195 archivos, 182 post-procesados) y WhiteNoise sirviendo CSS comprimido. |
| Respaldo y restauración | **Completado**: `pg_dump` custom + SHA-256; restauración en base temporal con comparación de filas, 15 tablas, 46 restricciones y 51 índices. |
| Manual y capturas | **Completado**: 7 capturas reales, guion cronometrado, anexos de Render y respaldo. |
| Checklist | **Completado**: `DOCUMENTOS/CHECKLIST-PRODUCCION.md` con evidencia y pendientes externos. |
| Pruebas | **Completado**: 41 pruebas Django, 3 E2E, OpenAPI validado y verificación de producción en CI. |
| URL HTTPS pública | **Pendiente externa**: no hay remoto Git ni cuenta Render conectada; no se declara una URL sin verificar. |

**Conclusión:** el sistema está listo para publicarse con un Blueprint y cuenta Render. La aceptación local está cerrada; solo queda ejecutar la publicación y registrar la URL comprobada.

---

## 2. Base de datos: ¿SQL o Docker?

### 2.1 La pregunta mezcla dos conceptos

- **SQL** es el lenguaje para consultar y definir datos.
- **PostgreSQL** es el motor de base de datos que entiende SQL.
- **Docker** es una herramienta para ejecutar el motor en un contenedor.

No se elige “SQL o Docker”. Se elige **PostgreSQL** como motor y luego se decide **cómo ejecutarlo**: instalado en Windows, en Docker o en un servicio administrado en la nube.

### 2.2 Recomendación concreta

| Entorno | Qué usar | Por qué |
|---|---|---|
| Desarrollo local | **PostgreSQL 16 en Docker Compose** | Misma versión para todo el equipo, instalación limpia, volumen persistente y reinicio fácil |
| Producción / entrega | **PostgreSQL administrado en Render** | Respaldos, HTTPS, conexión interna y menos administración |
| Entrega académica | **`schema.sql`, `seed.sql`, `queries.sql` + migraciones Django** | El profesor ve el diseño SQL; Docker solo lo ejecuta |
| Alternativa sin Docker | PostgreSQL 16 instalado en Windows | Si el laboratorio no permite Docker o WSL2 |
| No recomendado | SQLite para la entrega final | No representa la concurrencia ni las restricciones de PostgreSQL; el documento ya define PostgreSQL |
| No recomendado | MySQL o SQL Server | Cambia lo documentado y no aporta ventajas para este proyecto |

**En una frase:** haz las dos cosas: **PostgreSQL (SQL)** como base de datos y **Docker** para levantarla localmente. En producción usa PostgreSQL administrado, no un contenedor con volumen efímero.

### 2.3 Por qué PostgreSQL

- Permite **índices únicos parciales**, ideales para “una sola asignación activa por equipo”.
- Tiene **CHECK constraints** para validar fechas y estados.
- Maneja bien **transacciones y bloqueo de filas** (`select_for_update`) para evitar dobles asignaciones.
- Es el motor que ya indica el documento del proyecto.
- Django lo soporta de forma nativa.
- Render, Railway, Neon y Supabase ofrecen PostgreSQL administrado.

### 2.4 Entregables de base de datos para la universidad

```text
database/
├── schema.sql      # DDL generado con pg_dump --schema-only
├── seed.sql        # datos de demostración
└── queries.sql     # consultas de ejemplo para el informe
```

No mantengas dos esquemas a mano. La fuente de verdad deben ser las **migraciones de Django**; luego exportas el DDL con:

```bash
pg_dump --schema-only --no-owner --no-privileges "$DATABASE_URL" > database/schema.sql
```

Si el profesor exige SQL escrito manualmente, puedes entregar el `schema.sql` igualmente: es SQL real y coincide con la base que corre en Docker.

### 2.5 Comandos de referencia

```bash
# 1. Iniciar Docker Desktop en Windows (si no está abierto)
# 2. Levantar PostgreSQL
docker compose up -d db

# 3. Verificar
docker compose ps
docker compose exec db psql -U ticontrol -d ticontrol -c "\dt"

# 4. Migrar y cargar datos
python manage.py migrate
python manage.py seed_demo

# 5. Ejecutar Django
python manage.py runserver
```

> En esta máquina Docker está instalado (Docker 29.9.1 y Compose v5.6.0), pero el daemon no está iniciado. Hay que abrir Docker Desktop antes de usar `docker compose`.

---

## 3. Arquitectura objetivo

```text
Navegador (HTML + CSS + JS + Bootstrap)
   │  HTTPS · fetch JSON · cookie de sesión HttpOnly · CSRF
   ▼
Django 5 + Django REST Framework
   │  validaciones, permisos, transacciones, ORM
   ▼
PostgreSQL 16
   (Docker local / Render administrado en producción)
```

### 3.1 Decisiones de arquitectura

- **Servir el frontend desde Django** para que sea el mismo origen. Así funcionan las cookies de sesión y el CSRF sin CORS.
- **Autenticación por sesión**, no JWT en `localStorage`. Es más segura para este caso y coincide con el documento de comunicaciones.
- **Django REST Framework** para la API JSON que ya espera el frontend.
- **Plantillas Django** servidas por vistas protegidas; las cinco pantallas mantienen el mismo layout visual y comparten los assets estáticos.
- **WhiteNoise** para estáticos en producción y **Gunicorn** como servidor WSGI.
- **PostgreSQL administrado** en Render; el contenedor local es solo para desarrollo/demo.

### 3.2 Estructura propuesta

```text
ticontrol/
├── manage.py
├── config/
│   ├── settings.py
│   ├── urls.py
│   └── wsgi.py
├── apps/
│   ├── core/
│   ├── usuarios/
│   ├── inventario/
│   ├── asignaciones/
│   └── mantenimiento/
├── scripts/
│   └── export_sql.py
├── templates/
│   ├── base.html
│   ├── login.html
│   ├── equipos.html
│   ├── asignaciones.html
│   ├── mantenimiento.html
│   └── escaner.html
├── static/
│   ├── css/styles.css
│   ├── js/api.js
│   ├── js/auth.js
│   ├── js/equipos.js
│   └── vendor/
├── database/
│   ├── schema.sql
│   ├── seed.sql
│   └── queries.sql
├── tests/
├── compose.yaml
├── Dockerfile
├── requirements.txt
├── .env.example
├── .gitignore
└── README.md
```

> La implementación final conserva los nombres de pantalla de la Fase 0
> (`index.html`, `equipos.html`, etc.) en `ticontrol/templates/`; no se creó un
> `base.html`. Las carpetas `templates/` y `static/` ya están integradas en la
> Fase 2.

---

## 4. Modelo de datos propuesto

### 4.1 Tablas principales

| Tabla | Campos clave | Reglas |
|---|---|---|
| `usuarios` | `id`, `username`, `email`, `password`, `rol`, `is_active`, timestamps | Usar `AbstractUser`; rol `ADMIN` o `TECNICO`; contraseñas hasheadas por Django |
| `areas` | `id`, `nombre`, `activo` | `nombre` único; normaliza el campo `area` que hoy es texto libre |
| `empleados` | `id`, `nombres`, `apellidos`, `documento`, `cargo`, `area_id`, `email`, `activo`, timestamps | `documento` único; `area_id` FK; no borrar si tiene asignaciones |
| `equipos` | `id`, `codigo_identificacion`, `tipo`, `marca`, `modelo`, `numero_serie`, `fecha_adquisicion`, `estado`, `ubicacion`, `observaciones`, timestamps | Código único y en mayúsculas; serie única cuando no esté vacía; estado con `choices` |
| `asignaciones` | `id`, `equipo_id`, `empleado_id`, `fecha_entrega`, `fecha_devolucion_prevista`, `fecha_devolucion`, `observaciones_entrega`, `observaciones_devolucion`, `registrado_por_id`, `devuelto_por_id`, timestamps | `fecha_devolucion` nula = activa; una sola activa por equipo; fechas coherentes; `devuelto_por_id` es opcional y registra quién recibió la devolución |
| `mantenimientos` | `id`, `equipo_id`, `tecnico_id`, `registrado_por_id`, `fecha`, `tipo`, `descripcion`, `observaciones`, `resultado`, `estado_anterior`, `estado_nuevo`, timestamps | Técnico debe ser usuario con rol técnico; actualiza estado en transacción |
| `auditoria` (opcional) | `id`, `usuario_id`, `accion`, `entidad`, `entidad_id`, `detalle`, `fecha`, `ip` | Registra cambios relevantes; no guarda contraseñas ni secretos |

> Las tablas de Django (`auth_user`, `django_session`, `django_admin_log`, etc.) existen, pero no se documentan como parte de las 5 entidades del proyecto.

### 4.2 Cambios respecto al ERD actual

1. **Agregar `fecha_devolucion_prevista`** a `ASIGNACIONES`. El frontend ya la pide y hoy se pierde.
2. **Separar observaciones** de entrega y devolución. Hoy se concatenan con `" | "` en el JS.
3. **Normalizar `EMPLEADOS.area`** en una tabla `AREAS`.
4. **Agregar `ubicacion` a `EQUIPOS`**, porque el documento habla de controlar la ubicación.
5. **Relacionar `MANTENIMIENTOS.id_usuario` con un usuario real**, no con un nombre de texto. El formulario debe poblar los técnicos desde usuarios con rol `TECNICO`.
6. **Agregar timestamps** (`creado_en`, `actualizado_en`) y campos de auditoría.
7. **Usar `PROTECT`** en las FK de equipos/empleados para no borrar historial.
8. **Definir los estados como códigos estables** (`OPERATIVO`, `EN_REPARACION`, `DADO_DE_BAJA`) y mostrar las etiquetas en la interfaz.

### 4.3 Restricciones SQL clave

```sql
-- Una sola asignación activa por equipo.
-- Un UniqueConstraint simple sobre equipo_id impediría el historial;
-- por eso se usa un índice único parcial.
CREATE UNIQUE INDEX uq_asignacion_activa_por_equipo
ON asignaciones (equipo_id)
WHERE fecha_devolucion IS NULL;

-- La devolución no puede ser anterior a la entrega.
ALTER TABLE asignaciones
ADD CONSTRAINT chk_asignacion_fechas
CHECK (
    fecha_devolucion IS NULL
    OR fecha_devolucion >= fecha_entrega
);

-- La devolución prevista no puede ser anterior a la entrega.
ALTER TABLE asignaciones
ADD CONSTRAINT chk_asignacion_prevista
CHECK (
    fecha_devolucion_prevista IS NULL
    OR fecha_devolucion_prevista >= fecha_entrega
);
```

En Django, la primera restricción se expresa con:

```python
models.UniqueConstraint(
    fields=["equipo"],
    condition=Q(fecha_devolucion__isnull=True),
    name="uq_asignacion_activa_por_equipo",
)
```

### 4.4 Reglas de negocio que deben vivir en el backend

1. Código de equipo único; normalizar a mayúsculas.
2. Solo se asigna un equipo en estado `OPERATIVO`.
3. Un equipo no puede tener dos asignaciones activas.
4. `fecha_devolucion >= fecha_entrega` y `fecha_devolucion_prevista >= fecha_entrega`.
5. Al devolver, el equipo vuelve a estar disponible **solo si su estado es `OPERATIVO`**.
6. Registrar mantenimiento y cambiar el estado del equipo debe ser **atómico**.
7. No se puede dar de baja un equipo con asignación activa; primero se registra la devolución.
8. El técnico puede consultar equipos y registrar mantenimientos; no puede crear/editar equipos ni asignar.
9. El administrador puede gestionar todo.
10. No se elimina historial: se usa `DADO_DE_BAJA` o `activo=False`.

> La regla 7 es una decisión de diseño. Si el equipo se da de baja mientras está asignado, hay que definir si se cierra la asignación automáticamente o se exige la devolución. Recomendación: exigir devolución y dejar el cierre automático para una fase posterior.

---

## 5. API propuesta

| Método | Endpoint | Permiso | Descripción |
|---|---|---|---|
| POST | `/api/auth/login/` | Público | Inicia sesión con usuario y contraseña |
| POST | `/api/auth/logout/` | Autenticado | Cierra la sesión |
| GET | `/api/auth/me/` | Autenticado | Devuelve usuario y rol |
| GET/POST | `/api/equipos/` | Admin / lectura técnica | Lista y crea equipos |
| GET/PATCH/PUT | `/api/equipos/{codigo}/` | Admin / lectura técnica | Ficha, edición |
| GET | `/api/equipos/?disponible=true&estado=...&search=...` | Autenticado | Filtros de inventario |
| GET | `/api/equipos/{codigo}/ficha/` | Autenticado | Equipo + responsable activo + historial |
| GET/POST | `/api/empleados/` | Admin / lectura técnica | Responsables |
| GET | `/api/areas/` | Autenticado | Catálogo de áreas |
| GET/POST | `/api/asignaciones/` | Admin / lectura técnica | Historial y nueva asignación |
| POST | `/api/asignaciones/{id}/devolver/` | Admin | Registrar devolución |
| GET/POST | `/api/mantenimientos/` | Admin y técnico | Historial y registro |
| GET | `/api/dashboard/stats/` | Autenticado | Métricas de las tarjetas |
| GET | `/api/docs/` | Autenticado | OpenAPI/Swagger con drf-spectacular |

### 5.1 Detalles de implementación

- `SessionAuthentication` + CSRF; no JWT en `localStorage`.
- Permisos con clases de DRF: `IsAdminOrReadOnly`, `IsAdmin`, `IsAuthenticated`.
- `select_related` y `prefetch_related` para evitar consultas N+1.
- Paginación simple (20–50 registros) y filtros con `django-filter`.
- Errores JSON consistentes: `{"detail": "...", "campo": ["..."]}`.
- Documentar la API con OpenAPI; sirve para el informe y para conectar el frontend.

### 5.2 Transacciones críticas

**Asignar:**

```python
with transaction.atomic():
    equipo = Equipo.objects.select_for_update().get(pk=equipo_id)
    if equipo.estado != Equipo.Estado.OPERATIVO:
        raise ValidationError("El equipo no está operativo.")
    if Asignacion.objects.filter(equipo=equipo, fecha_devolucion__isnull=True).exists():
        raise ValidationError("El equipo ya tiene una asignación activa.")
    Asignacion.objects.create(...)
```

**Registrar mantenimiento:**

```python
with transaction.atomic():
    equipo = Equipo.objects.select_for_update().get(pk=equipo_id)
    Mantenimiento.objects.create(equipo=equipo, ...)
    equipo.estado = resultado
    equipo.save(update_fields=["estado", "actualizado_en"])
```

El índice único parcial es la última barrera: si dos peticiones compiten, una falla con `IntegrityError` y se responde `409 Conflict`.

---

## 6. Plan de mejora por fases

### Fase 0 — Correcciones y orden del proyecto (1–2 días) — completada

- [x] `git init`, `.gitignore`, README con instrucciones.
- [x] Redirección del login y guardia de sesión en todas las pantallas.
- [x] Cerrar sesión limpiando `sessionStorage`, `localStorage` y opción *Recordarme*.
- [x] Corregir el feedback del login.
- [x] Helper de fecha local.
- [x] Escapar HTML en tablas y modales.
- [x] Centralizar datos en `TI.data` (repositorio demo sobre `localStorage`, interfaz asíncrona para la API).
- [x] Guardar `fechaPrevista` y corregir la lógica de equipos disponibles (estado + asignación).
- [x] Copiar Bootstrap, Icons, jQuery y DataTables a `assets/vendor/` para la demo sin internet.
- [x] Lectura real con `BarcodeDetector` cuando está disponible, con alternativas USB/manual explícitas.
- [x] Prueba Node del repositorio demo y smoke test E2E con Edge headless.

**Criterio de aceptación:** la demo se completa sin errores de consola: login → equipos → asignar → devolver → mantenimiento → escáner → cerrar sesión. **Validado el 26/10/2026** con la prueba Node del repositorio demo de la Fase 0 (retirado al integrar la API) y el smoke test E2E (escritorio, roles, persistencia, enlaces profundos y modo offline de dependencias).

### Fase 1 — PostgreSQL + Django base (3–5 días) — COMPLETADA

- [x] `compose.yaml` con PostgreSQL 16, volumen, healthcheck y `.env`.
- [x] Proyecto Django con `AUTH_USER_MODEL` personalizado.
- [x] Modelos, migraciones, admin y comando `seed_demo`.
- [x] Exportar `database/schema.sql` (además `seed.sql` y `queries.sql`).
- [x] Verificar persistencia tras reiniciar el contenedor.

**Resultado (26/10/2026):** backend en `ticontrol/` con Django 5.2.18, psycopg
3.3.6 y PostgreSQL 16.15. Se aplicaron las migraciones, se cargó la demo, se
verificó el login del admin y se reinició el contenedor `db` conservando los
conteos (4 usuarios, 5 áreas, 5 empleados, 8 equipos, 5 asignaciones y 6
mantenimientos). Las 20 pruebas de Django finalizaron en verde con
`docker compose run --rm web python manage.py test`.

**Criterio de aceptación:** `docker compose up -d db`, `migrate`, `seed_demo`,
`runserver`; el admin de Django muestra los datos y sobreviven a un reinicio.
**Validado el 26/10/2026.**

### Fase 2 — API + conexión del frontend (4–6 días) — COMPLETADA

- [x] DRF, autenticación por sesión, CSRF, permisos y serializers.
- [x] Endpoints de equipos, empleados, asignaciones, mantenimientos, escáner y estadísticas.
- [x] Reemplazar los mocks y `localStorage` por `fetch()` y sesión de Django en las cinco pantallas.
- [x] Estados de carga, errores de servidor y mensajes de validación en los modales y alertas.
- [x] OpenAPI en `/api/schema/` y Swagger UI offline en `/api/docs/`.
- [x] Mover las plantillas y los assets al proyecto Django; eliminar la aplicación `Interfax/`.

**Resultado (26/10/2026):** frontend servido por Django en las mismas URLs, API con
sesión y CSRF, permisos reales por rol, serializers con mensajes en español,
escáner con ficha completa, dashboard y documentación OpenAPI. La suite de
**39 pruebas** está en verde y el E2E con dos contextos de Edge headless
(administrador y técnico) validó alta de equipo, duplicado `400`, consistencia
entre navegadores, asignación, devolución, mantenimiento, escáner `404` y
logout.

**Criterio de aceptación:** dos navegadores ven los mismos datos; el técnico recibe 403 al intentar crear un equipo; un código duplicado devuelve 400; el escáner devuelve 404 para un código inexistente. **Validado el 26/10/2026.**

### Fase 3 — Etiquetas, escaneo extendido y calidad (3–4 días) — COMPLETADA

- [x] Asignación/devolución con transacción y bloqueo. *(Adelantado en Fase 2.)*
- [x] Índice único parcial y pruebas de doble asignación. *(Fases 1 y 2.)*
- [x] Mantenimiento + cambio de estado atómico. *(Adelantado en Fase 2.)*
- [x] Reglas de baja con asignación activa. *(Adelantado en Fase 2.)*
- [x] Endpoint de métricas para el dashboard. *(Adelantado en Fase 2.)*
- [x] Escaneo real con ZXing cuando `BarcodeDetector` no está disponible.
- [x] Generación e impresión de etiquetas Code128 con JsBarcode.
- [x] Pruebas E2E automatizadas dentro del repositorio y CI.

**Resultado (26/10/2026):** JsBarcode 3.11.6 y ZXing 0.21.3 se sirven localmente.
La tabla y la ficha de equipos, además del escáner, generan una etiqueta Code128
de 78 × 46 mm y la aíslan en la vista de impresión. El escáner usa
`BarcodeDetector` y cae automáticamente a ZXing sin perder el stream de cámara,
el lector USB ni el ingreso manual. Se añadieron **3 pruebas E2E de Playwright**
que validan dos sesiones, permisos, flujo operativo, decodificación real de la
etiqueta generada y respaldo ZXing con una cámara sintética. El workflow de
GitHub Actions ejecuta la suite Django con PostgreSQL de servicio y después el
E2E con Chromium.

**Criterio de aceptación:** la etiqueta impresa se puede leer; el escáner amplía
la compatibilidad de navegadores sin romper el ingreso manual; el flujo crítico
se ejecuta también en integración continua. **Validado el 26/10/2026.**

### Fase 4 — Calidad, despliegue y documentación (2–3 días) — IMPLEMENTADA LOCALMENTE

- [x] Tests de Django para reglas críticas. *(Adelantado en Fase 2; 41 al cierre.)*
- [x] GitHub Actions con PostgreSQL de servicio. *(Adelantado en Fase 3.)*
- [x] Configuración de despliegue en Render (`render.yaml`, Gunicorn, WhiteNoise, variables de entorno).
- [x] Respaldo y restauración de prueba con `pg_dump`/`pg_restore`.
- [x] Manual actualizado con capturas reales y guion de exposición.
- [x] Checklist de seguridad y de aceptación.
- [x] Bloqueo de credenciales demo y comprobación de producción.
- [ ] Publicar en Render y verificar la URL HTTPS pública (requiere repositorio remoto y cuenta externa).

**Resultado (26/10/2026):** `render.yaml` define el servicio web y PostgreSQL. El
build ejecuta `collectstatic`; el arranque ejecuta migraciones,
`check --deploy`, `check_production` y Gunicorn 26.2.0 con WhiteNoise 6.12.0.
La imagen Docker usa un usuario sin privilegios. Se verificaron localmente
HTTPS/HSTS, cookies `Secure`, health check, estáticos comprimidos y cabeceras de
seguridad. El respaldo restaurado conservó 4 usuarios, 5 áreas, 5 empleados,
8 equipos, 5 asignaciones y 6 mantenimientos, con 15 tablas, 46 restricciones y
51 índices. El manual incluye 7 capturas reales y el checklist registra la
evidencia. La suite quedó en **41 pruebas Django + 3 E2E**. La URL HTTPS pública
no se declara porque aún no se conectó el repositorio a Render.

**Criterio de aceptación:** tests en verde, configuración de producción
validada, respaldo restaurado en un entorno de prueba y manual actualizado.
**Cumplido localmente el 26/10/2026.** La URL HTTPS pública queda pendiente de
la publicación externa.

### 6.1 MVP vs. extras

**MVP para aprobar el curso:**

- Login con sesión real.
- CRUD de equipos.
- Asignar y devolver con reglas.
- Registrar mantenimiento y actualizar estado.
- Consultar por código (USB/manual; cámara si alcanza el tiempo).
- PostgreSQL + Docker local + Render.
- Tests de las reglas críticas.

**Extras (no bloquean la aprobación):**

- Escaneo real con cámara. *(Implementado en Fase 3.)*
- Etiquetas Code128 imprimibles. *(Implementado en Fase 3.)*
- Auditoría detallada.
- Gráficos del dashboard.
- Exportar CSV/PDF.
- Asignación directa a áreas.
- Notificaciones por correo.

---

## 7. Seguridad y calidad

- [x] Contraseñas con el hasher de Django y validadores de contraseña.
- [x] CSRF en el admin y en la API; el login también exige token.
- [x] Cookie de sesión `HttpOnly` y `SameSite=Lax`; `Secure`/HSTS se activan en producción.
- [x] HTTPS, `SECURE_PROXY_SSL_HEADER`, redirección HTTPS y HSTS configurados y verificados localmente. La URL pública queda pendiente de Render.
- [x] Permisos de la aplicación verificados en la API (Fase 2); el admin ya aplica permisos de Django.
- [x] Validación de datos en modelos, restricciones SQL y serializers.
- [x] ORM de Django; evitar SQL crudo.
- [x] Escapar HTML en el frontend.
- [x] Secretos en `.env` o variables de Render, nunca en Git; `DEBUG=False` exige secreto válido.
- [ ] Separar el rol de migración (DDL) del rol de ejecución (DML). Render entrega un usuario no superusuario limitado a la base, suficiente para la demo.
- [x] Respaldo y restauración de prueba verificados con comparación de filas y estructura.
- [ ] Programar el respaldo diario en el entorno publicado (Render free no incluye backups administrados).
- [x] No usar datos reales de estudiantes; solo datos sintéticos.
- [x] `check_production` bloquea las contraseñas demo en producción y el Blueprint no ejecuta `seed_demo`.

---

## 8. Pruebas mínimas

1. Login correcto, incorrecto e inactivo.
2. Admin crea equipo; técnico recibe 403.
3. Código de equipo duplicado devuelve 400.
4. Asignar equipo operativo devuelve 201.
5. Asignar dos veces el mismo equipo devuelve 400/409.
6. Devolución anterior a la entrega devuelve 400.
7. Devolución libera el equipo correctamente.
8. Mantenimiento actualiza el estado en la misma transacción.
9. Si falla el guardado del mantenimiento, no cambia el estado.
10. Escáner devuelve 200 para un código existente y 404 para uno inexistente.
11. El técnico no puede crear/editar equipos ni asignar.
12. La sesión vencida devuelve 401/403 y el frontend redirige al login.

---

## 9. Riesgos y decisiones pendientes

| Riesgo / decisión | Recomendación |
|---|---|
| Docker Desktop no arranca en el laboratorio | Tener PostgreSQL nativo o una base en la nube como respaldo; el código no cambia |
| Render free tier se suspende o la base expira | Verificar el plan antes de la exposición; tener demo local con Docker |
| ¿Asignar a empleado o a área? | MVP: empleado. Extra: `area` opcional en asignaciones para equipos compartidos |
| ¿Se puede registrar mantenimiento de un equipo asignado? | Sí, pero el equipo no queda disponible hasta que esté operativo y se devuelva |
| ¿Qué pasa si se da de baja un equipo asignado? | Exigir devolución primero; documentar la regla |
| El escaneo con cámara consume tiempo | Priorizar lector USB + ingreso manual; cámara como extra |
| Plazo corto | Priorizar Fases 0, 1 y 2; dejar cámara/etiquetas para el final |

---

## 10. Próximos pasos recomendados

1. [x] Crear el repositorio Git y commitear la maqueta actual.
2. [x] Implementar la Fase 0 (frontend estable con datos compartidos).
3. [x] Crear el esqueleto Django + `compose.yaml` + PostgreSQL.
4. [x] Implementar la Fase 2: DRF, autenticación por sesión, serializers, permisos y endpoints.
5. [x] Conectar Equipos, Login, Asignaciones, Mantenimiento y Escáner a la API real.
6. [x] Agregar pruebas de API y E2E; validar OpenAPI y los criterios de aceptación.
7. [x] Fase 3: etiquetas Code128, escaneo extendido y CI.
8. [x] Fase 4: configuración de producción, respaldo restaurado, manual con
   capturas y checklist.
9. [ ] Publicar en Render y registrar la URL HTTPS pública.

**Siguiente decisión:** conectar el repositorio a GitHub y aplicar
`render.yaml` en Render. Después de crear el administrador único por Render
Shell, verificar `/health/`, login, `/api/docs/` y las cabeceras HTTPS, y
registrar la URL en la documentación.

---

## Fase 5 (16/11/2026): Separación completa de roles + pantalla única

**Problema:** administrador y técnico se percibían como roles con las mismas
funcionalidades: el técnico veía asignaciones, catálogos y todo el historial
de mantenimientos, y no existía gestión de usuarios ni de catálogos desde la
aplicación.

**Solución aplicada:**

- **Pantalla única `panel.html`:** todas las secciones (Panel, Equipos,
  Asignaciones, Mantenimiento, Escáner, Usuarios) viven en una sola pantalla;
  el menú y las acciones se derivan del rol. `panel.js` enruta por
  `?seccion=` y bloquea las secciones ajenas al rol aunque se fuerce la URL.
- **Admin:** todo lo anterior + nueva sección *Usuarios* (alta, edición de
  rol/estado, cambio de contraseña) y alta de áreas/empleados por API.
  Protecciones: no desactivarse ni cambiarse el rol a uno mismo; el sistema
  nunca queda sin administradores activos.
- **Técnico:** solo consulta equipos, escáner y sus propios mantenimientos
  («Mis mantenimientos»). Recibe `403` en asignaciones, catálogos y usuarios,
  `404` en mantenimientos ajenos y estadísticas reducidas.
- **Compatibilidad:** las URLs legacy (`equipos.html`, `asignaciones.html`,
  `mantenimiento.html`, `escaner.html`) redirigen a la sección correspondiente
  del panel.
- **Pruebas:** suite Django ampliada a 58 pruebas; E2E actualizado a la
  pantalla única con verificación de visibilidad por rol y flujo de gestión
  de usuarios. Sin migraciones (el modelo ya tenía `rol`).

**Ver detalle:** el plan completo está en
`C:\Users\Milton\.opencode\plan\separacion-roles-pantalla-unica.md`.

---

## Fase 6 (16/11/2026): Rediseño visual — tema oscuro total

**Primera iteración:** se aplicó el sistema de diseño del archivo
`rediseno-admin.figcraft` (paleta Iris/Violeta, login dividido, sidebar
tinta). Tras la revisión del usuario, se descartó por estructura y colores.

**Versión final aplicada a Control TI:**

- **Tema oscuro total** (`data-bs-theme="dark"` + tokens propios): fondo
  `#0D1017`, tarjetas `#161C29`, texto `#E8ECF4`, acentos turquesa
  `#2DD4BF`/esmeralda `#10B981`, pills de estado translúcidos.
- **Estructura:** sidebar oscuro con las secciones (activa con gradiente
  turquesa) + barra superior delgada con título, búsqueda global (filtra la
  tabla activa) y user-chip con avatar de iniciales. En móvil, menú
  offcanvas.
- **Login:** tarjeta centrada sobre fondo oscuro con resplandores y
  credenciales demo en recuadro punteado.
- Tablas, modales, formularios y DataTables oscurecidos; KPI cards y banner
  de equipos en reparación con acentos neón; escáner con láser turquesa.
- Todo sin dependencias externas (fuentes del sistema, sin internet).

**Verificación:** 58 pruebas Django OK, 3 E2E OK y 10 capturas del manual
regeneradas con el tema oscuro.


