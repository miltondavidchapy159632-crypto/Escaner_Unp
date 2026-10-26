# Manual de Funcionamiento y Guía de Interfaz Visual

## Sistema de Control de Equipos Informáticos TI

| Campo | Detalle |
|---|---|
| **Proyecto** | Sistema de Control de Equipos Informáticos (TI) |
| **Asignatura** | Ingeniería de Software |
| **Módulo** | Diseño de Interfaz de Usuario e integración con la API |
| **Stack frontend** | HTML5 semántico · CSS3 · JavaScript (Vanilla JS) · Bootstrap 5.3.3 · Bootstrap Icons 1.11.3 · jQuery 3.7.1 · DataTables 2.1.8 · JsBarcode 3.11.6 · ZXing 0.21.3 (copias locales) |
| **Backend** | Python + Django 5.2 · Django REST Framework 3.18 · PostgreSQL 16 · Gunicorn 26 · WhiteNoise 6 |
| **Despliegue** | Render Blueprint (`render.yaml`) · HTTPS/HSTS · cookies `Secure` · health check `/health/` |
| **Documentación API** | OpenAPI 3.0.3 con drf-spectacular en `/api/docs/` |
| **Archivos entregados** | `ticontrol/templates/*.html`, `ticontrol/static/`, `ticontrol/apps/api/`, `render.yaml`, `ticontrol/gunicorn.conf.py`, `ticontrol/scripts/backup_restore.py` y este manual |
| **Versión del manual** | 4.0 — Octubre 2026 (actualización Fase 4) |

---

## 1. Resumen ejecutivo

El presente manual documenta el funcionamiento del sistema integrado. Las cinco
pantallas —login, equipos, asignaciones, mantenimiento y escáner— son
plantillas servidas por Django y consumen la misma API JSON. La sesión, los
permisos, las validaciones y la persistencia viven en el servidor; el navegador
no guarda usuarios ni registros en `localStorage`.

**Alcance cubierto en la Fase 4:** autenticación con sesión de Django y cookie
`HttpOnly`, CSRF en todas las escrituras, autorización por roles, inventario con
alta y edición, asignaciones con devolución, mantenimiento que actualiza el
estado del equipo, escáner con ficha completa y respaldo ZXing, etiquetas
Code128 imprimibles, dashboard, estados de carga y errores, documentación
OpenAPI, pruebas de aceptación y E2E automatizado en GitHub Actions. La entrega
incluye configuración reproducible de producción con Gunicorn, WhiteNoise,
HTTPS/HSTS y health check, un script de respaldo/restauración comprobado,
capturas reales y un checklist de aceptación.

**Estado de la publicación:** el repositorio está preparado para Render y la
configuración se validó localmente con Gunicorn/WhiteNoise. La URL HTTPS pública
queda pendiente de conectar el repositorio a una cuenta de Render y ejecutar el
Blueprint; no se declara una URL que no haya sido verificada.

**Fuera de alcance:** alta disponibilidad, notificaciones por correo, auditoría
detallada, exportación CSV/PDF y separación de roles de base de datos para
migración/ejecución. La demo usa datos sintéticos y credenciales académicas.

---

## 2. Arquitectura y decisiones de diseño

### 2.1 Stack utilizado

- **Django 5.2:** sirve las plantillas, protege las páginas con
  `login_required`, administra la sesión y ejecuta las reglas de negocio.
- **Django REST Framework 3.18:** serializers, permisos, respuestas JSON y
  validación de escrituras.
- **PostgreSQL 16:** fuente de verdad de usuarios, áreas, empleados, equipos,
  asignaciones y mantenimientos. Corre en Docker Compose.
- **Gunicorn 26 + WhiteNoise 6:** servidor WSGI y entrega comprimida de los
  estáticos en producción, sin un servidor web adicional. `dj-database-url`
  interpreta `DATABASE_URL` en Render y `python-dotenv` conserva el flujo local.
- **Bootstrap 5.3.3 (local):** rejilla, cards, modales, offcanvas, alertas y
  badges. No depende de un CDN.
- **Bootstrap Icons 1.11.3 (local):** iconografía con fuentes incluidas.
- **jQuery 3.7.1 + DataTables 2.1.8 (locales):** búsqueda, ordenamiento,
  paginación e información de registros en español.
- **JsBarcode 3.11.6 (local):** genera el símbolo Code128 de las etiquetas en
  SVG, sin enviar el código a un servicio externo.
- **ZXing 0.21.3 (local):** decodifica la cámara cuando `BarcodeDetector` no
  está disponible y también se usa en el E2E para comprobar que la etiqueta
  impresa se puede leer.
- **JavaScript Vanilla:** `core/api.js` centraliza `fetch`, CSRF, errores y
  loader; `core/session.js` lee el usuario renderizado por Django;
  `core/labels.js` genera e imprime la etiqueta; `data/api-store.js` conserva
  la interfaz asíncrona `TI.data` sobre la API.

### 2.2 Flujo de datos

```text
Navegador (HTML/CSS/JS + Bootstrap)
   │  fetch() JSON + cookie de sesión + X-CSRFToken
   ▼
Django + DRF (autenticación, permisos, serializers, reglas)
   │  ORM / transacciones
   ▼
PostgreSQL (fuente de verdad)
```

Reglas aplicadas en el servidor:

- Código de equipo único y en mayúsculas; serie única cuando no está vacía.
- Una sola asignación activa por equipo mediante índice único parcial.
- Creación y devolución de asignaciones en transacción, con bloqueo de fila.
- Mantenimiento y cambio de estado del equipo en la misma transacción.
- Baja prohibida si el equipo tiene una asignación activa.
- Permisos por rol en cada operación de escritura.

Ocultar un botón en la interfaz no sustituye la autorización: si un técnico
intenta `POST /api/equipos/` directamente, Django responde `403`.

### 2.3 Diseño adaptativo

- **Escritorio (≥992 px):** sidebar lateral fijo de 250 px y barra superior con
  nombre y rol del usuario.
- **Tablet/móvil (<992 px):** el sidebar se convierte en un menú Offcanvas; las
  tablas se desplazan horizontalmente y los modales ocupan el ancho disponible.
- **Login:** tarjeta centrada sin sidebar.
- **Escáner:** contenedor mobile-first de máximo 640 px, con cámara, lector USB
  e ingreso manual.

---

## 3. Detalle pantalla por pantalla

### 3.1 Inicio de sesión — `/` o `/index.html`

**Objetivo.** Autenticar al usuario contra Django y abrir la pantalla solicitada
o, por defecto, el inventario.

**Componentes clave.**

- Campos *Usuario* y *Contraseña*, botón para mostrar/ocultar la contraseña,
  casilla *Recordarme*, enlace de recuperación no disponible en la demo y
  alerta `#loginAlert`.
- Validación nativa con `checkValidity()` y clase `was-validated`.
- Spinner y botón deshabilitado mientras se envía el formulario.
- Credenciales demo visibles en la propia tarjeta de acceso.

**Lógica real.**

- `TI.auth.login()` hace `POST /api/auth/login/` con `credentials:
  same-origin` y el token CSRF.
- Si la respuesta es correcta, Django crea la sesión y devuelve el usuario. La
  opción *Recordarme* extiende la sesión a 30 días; sin ella es una cookie de
  sesión del navegador.
- La redirección conserva un parámetro `next` seguro; si no existe, va a
  `equipos.html`.
- Un `401` muestra «Usuario o contraseña incorrectos.» sin redirigir.
- Las páginas internas no incluyen un guardia JavaScript: Django redirige al
  login si no hay sesión.

![Pantalla de inicio de sesión](capturas/01-login.png)

*Figura 3.1 — Login centrado, credenciales demo y mensaje de conexión con
Django + PostgreSQL.*

---

### 3.2 Inventario — `/equipos.html`

**Objetivo.** Consultar el parque informático y, como administrador, registrar
o editar equipos.

**Componentes clave.**

- Cuatro métricas: Total, Operativos, En reparación y Dados de baja.
- Tabla DataTables con Código, Tipo, Marca, Modelo, Serie, Adquisición, Estado
  y Acciones.
- Filtro por estado, búsqueda, ordenamiento y paginación local.
- Modal de alta/edición con código, tipo, marca, modelo, serie, fecha,
  estado, ubicación y observaciones.
- Ficha con datos del equipo, asignación activa e historial de mantenimiento.
- Botón de impresora en cada fila y en la ficha para generar una etiqueta
  Code128 con el código de inventario.
- El botón *Nuevo equipo* y la edición están ocultos para el técnico.

**Lógica real.**

- `GET /api/equipos/` carga la tabla y
  `GET /api/estadisticas/` alimenta las tarjetas.
- `POST /api/equipos/` crea el equipo; el código se normaliza a mayúsculas y
  un duplicado devuelve `400`, mostrado dentro del modal.
- `PATCH /api/equipos/<codigo>/` guarda la edición.
- El botón queda deshabilitado hasta que la pantalla termina de cargar y
  conectar sus eventos, evitando formularios abiertos con catálogos vacíos.
- `TI.labels.print()` construye la etiqueta con JsBarcode y abre el diálogo de
  impresión del navegador. La hoja de estilos oculta la interfaz y deja visible
  solo la etiqueta de 78 × 46 mm.
- Todos los datos insertados en la tabla se escapan antes de renderizarse.

![Inventario de equipos](capturas/02-equipos.png)

*Figura 3.2a — Inventario con métricas, tabla, filtros y acciones de etiqueta.*

![Modal de registro de equipo](capturas/03-modal-equipo.png)

*Figura 3.2b — Modal de alta de equipo; los campos y el servidor validan el
código duplicado.*

---

### 3.3 Asignaciones — `/asignaciones.html`

**Objetivo.** Vincular un equipo operativo con un empleado responsable y
registrar su devolución, conservando el historial.

**Componentes clave.**

- Métricas: Disponibles, Asignados, Activas y Devueltas.
- Tabla con equipo, responsable, fecha de entrega, devolución prevista,
  devolución real, estado y acciones.
- Modal de nueva asignación con equipo disponible, empleado, fechas y
  observaciones.
- Modal de devolución con fecha y observaciones.
- Modal de detalle con la trazabilidad completa.

**Lógica real.**

- `GET /api/equipos/disponibles/` ofrece solo equipos operativos sin asignación
  activa; `GET /api/empleados/` carga los responsables.
- `POST /api/asignaciones/` valida fechas, disponibilidad y bloquea el equipo
  dentro de una transacción.
- `POST /api/asignaciones/<id>/devolver/` registra la devolución y libera el
  equipo si sigue operativo.
- Un equipo asignado no se puede asignar por segunda vez; la regla se aplica en
  el serializer y en la restricción de PostgreSQL.
- La devolución no puede ser anterior a la entrega.

![Asignaciones](capturas/04-asignaciones.png)

*Figura 3.3 — Asignaciones activas y devueltas, con la fecha prevista y las
acciones de detalle y devolución.*

---

### 3.4 Mantenimiento — `/mantenimiento.html`

**Objetivo.** Registrar revisiones, reparaciones y otras intervenciones, y
mantener actualizado el estado del equipo.

**Componentes clave.**

- Métricas: Total de intervenciones, Revisiones, Reparaciones y Resultado
  operativo.
- Tabla con fecha, equipo, técnico, tipo, descripción, resultado y detalle.
- Filtros por tipo y resultado.
- Modal de registro con equipo, fecha, tipo, técnico, descripción,
  observaciones y resultado final.
- El técnico autenticado queda preseleccionado y no puede elegir otro técnico;
  el administrador sí puede elegir.

**Lógica real.**

- `GET /api/mantenimientos/` y `GET /api/tecnicos/` cargan la pantalla.
- `POST /api/mantenimientos/` exige sesión. El técnico solo se registra a sí
  mismo; el administrador puede elegir.
- El servidor guarda la intervención y actualiza el estado del equipo en una
  transacción. Si la validación falla, no se cambia el estado.
- Dar de baja un equipo con asignación activa devuelve `400`.

![Mantenimiento](capturas/05-mantenimiento.png)

*Figura 3.4 — Historial de intervenciones y filtros por tipo y resultado.*

---

### 3.5 Escáner — `/escaner.html`

**Objetivo.** Consultar rápidamente la ficha de un equipo desde el celular o
con un lector USB.

**Componentes clave.**

- Visor de cámara con `getUserMedia` y animación de láser.
- Botón *Activar cámara* y alternativa *Simular lectura* para la demo.
- Campo de ingreso manual que también acepta un lector USB (Enter).
- Ficha con código, tipo, marca/modelo, serie, adquisición, estado, ubicación,
  responsable activo e historial de mantenimiento.
- Botón *Imprimir etiqueta* para generar el Code128 del equipo encontrado.
- Enlaces a Inventario y a Mantenimiento con el código preseleccionado.

**Lógica real.**

- `GET /api/escaner/<codigo>/` devuelve la ficha completa para un código
  existente y `404` si no existe.
- La cámara se procesa en el dispositivo con `BarcodeDetector` cuando el
  navegador lo soporta. Si la API no existe o no se puede construir, el mismo
  flujo usa ZXing con un lienzo local y mantiene el stream de la cámara.
- El lector USB y el ingreso manual siguen funcionando con o sin cámara. Todos
  los códigos se normalizan antes de consultar la API.
- La etiqueta reutiliza el módulo `core/labels.js`, por lo que el código
  impreso y el código escaneado son exactamente el mismo.
- Códigos demo: `TI-LAP-001` (operativo y asignado), `TI-LAP-002` (en
  reparación) y `TI-IMP-005` (dado de baja).

![Escáner con ficha del equipo](capturas/06-escaner-ficha.png)

*Figura 3.5 — Escáner después de consultar `TI-LAP-001` por ingreso manual o
lector USB, con ficha, responsable e historial.*

![Etiqueta Code128 generada](capturas/07-etiqueta-code128.png)

*Figura 3.6 — Etiqueta Code128 de 78 × 46 mm generada localmente por JsBarcode;
la etiqueta fue decodificada por ZXing en la prueba E2E.*

---

## 4. Guía de prueba y guion de exposición

Tiempo estimado: 15 minutos. La demo debe ejecutarse desde
`http://localhost:8000/`, no con `file://`.

### 4.0 Guion cronometrado

| Tramo | Acción frente al jurado | Evidencia que debe quedar visible |
|---|---|---|
| 0:00–1:00 | Presentar el problema: inventario disperso, préstamos sin trazabilidad y mantenimiento desconectado del estado. Mostrar la arquitectura de tres capas. | Las cinco pantallas y el esquema navegador → Django → PostgreSQL. |
| 1:00–3:00 | Iniciar sesión como administrador y, en una ventana privada, como técnico. Mostrar roles y cerrar sesión. | Dos sesiones independientes; el técnico no ve *Nuevo equipo* ni editar. |
| 3:00–5:00 | Crear un equipo con código nuevo y repetir el mismo código. Recargar la ventana del técnico. | Alta exitosa, error de duplicado `400` y dato compartido en PostgreSQL. |
| 5:00–7:00 | Asignar el equipo a un empleado, intentar una segunda asignación y registrar la devolución. | Estado *Activa* → *Devuelta*; el equipo vuelve a disponibles. |
| 7:00–8:30 | Registrar una reparación como técnico y volver al inventario. | Estado *En reparación*; la operación y el cambio son atómicos. |
| 8:30–10:30 | Consultar `TI-LAP-001` con el ingreso manual, buscar un código inexistente y abrir la etiqueta Code128. | Ficha completa, `404` controlado y etiqueta imprimible que se puede volver a escanear. |
| 10:30–12:00 | Abrir Swagger en `/api/docs/` y mostrar la suite Django, las 3 pruebas E2E y el workflow de CI. | Contrato OpenAPI, 41 pruebas backend y 3 E2E. |
| 12:00–14:00 | Explicar producción: Render, Gunicorn/WhiteNoise, HTTPS/HSTS, health check y respaldo restaurado. | `render.yaml`, checklist y evidencia de restauración. |
| 14:00–15:00 | Cerrar con límites y trabajo futuro: notificaciones, auditoría detallada y separación de roles de base de datos. | Conclusiones y preguntas. |

**Frases de enlace sugeridas:**

- «La interfaz oculta acciones según el rol, pero la decisión real la toma
  Django; por eso el `403` también se comprueba llamando la API directamente».
- «La restricción de una sola asignación activa no depende del navegador:
  PostgreSQL la garantiza con un índice único parcial».
- «La cámara no envía imágenes a internet; BarcodeDetector o ZXing procesan el
  fotograma localmente».
- «El respaldo no se considera válido hasta que se restaura en otra base y se
  comparan filas, restricciones e índices».

**Preguntas previsibles:**

| Pregunta | Respuesta breve |
|---|---|
| ¿Por qué Django y no solo JavaScript? | La sesión, el CSRF, los permisos y las reglas viven en el servidor; el navegador no es la autoridad. |
| ¿Qué pasa si dos personas asignan el mismo equipo? | La transacción bloquea el equipo y el índice único parcial impide dos asignaciones activas. |
| ¿Cómo se protege producción? | `DEBUG=False`, secreto generado, HTTPS/HSTS, cookies `Secure`, CSRF de confianza y sin contraseñas demo. |
| ¿La demo funciona sin internet? | Sí, todas las librerías están vendorizadas; solo el despliegue público usa la red del proveedor. |
| ¿Qué falta para producción real? | Roles separados de base de datos, backups programados/administrados y monitoreo/alertas. |

### 4.1 Preparación

- [ ] `docker compose ps` muestra `db` y `web` activos.
- [ ] `/health/` responde `{"status": "ok", "database": "ok"}`.
- [ ] `/api/docs/` abre Swagger UI con estilos locales.
- [ ] La base tiene los datos de `seed_demo`: 8 equipos, 5 asignaciones y 6
      mantenimientos.

### 4.2 Login, sesión y roles

- [ ] Enviar el formulario vacío: aparecen los mensajes de validación.
- [ ] Probar el ojo de la contraseña.
- [ ] Ingresar con una contraseña incorrecta: alerta sin redirigir.
- [ ] Entrar con `admin / admin123`: redirección a Equipos y rol
      *Administrador*.
- [ ] En otra ventana o navegador entrar con `tecnico / tec123`: la sesión es
      independiente y el rol muestra *Técnico*.
- [ ] Cerrar sesión y abrir `/equipos.html`: Django redirige al login.

### 4.3 Equipos y consistencia

- [ ] Como admin, verificar Total 8, Operativos 5, En reparación 2 y Baja 1.
- [ ] Registrar un equipo con código nuevo; sube el total.
- [ ] Intentar el mismo código: aparece el error dentro del modal y no se
      crea un duplicado.
- [ ] Recargar la pantalla en el otro navegador: el equipo nuevo aparece.
- [ ] Abrir la ficha de `TI-LAP-001`: muestra responsable e historial.
- [ ] Pulsar el ícono de impresora de una fila: se abre la vista previa de la
      etiqueta Code128 sin el resto de la interfaz.
- [ ] Como técnico, confirmar que no aparecen *Nuevo equipo* ni editar.

### 4.4 Asignaciones

- [ ] Abrir *Nueva asignación*: solo aparecen equipos operativos libres.
- [ ] Asignar el equipo nuevo a un empleado y comprobar que pasa a *Activa*.
- [ ] Intentar asignarlo otra vez: ya no está en el select.
- [ ] Registrar la devolución con una fecha válida: pasa a *Devuelta* y el
      equipo vuelve a estar disponible.
- [ ] Probar una fecha anterior a la entrega: el servidor la rechaza.

### 4.5 Mantenimiento

- [ ] Como técnico, abrir *Registrar intervención*: el técnico queda
      preseleccionado.
- [ ] Registrar una reparación con resultado *En reparación*.
- [ ] Volver a Inventario: el equipo muestra el nuevo estado y deja de estar
      disponible para asignación.
- [ ] Como admin, abrir el formulario de mantenimiento y comprobar que puede
      elegir el técnico.
- [ ] Intentar dar de baja un equipo con asignación activa: se rechaza.

### 4.6 Escáner

- [ ] Buscar `TI-LAP-001` manualmente o con el lector USB: aparece la ficha.
- [ ] Buscar `NO-EXISTE`: alerta de equipo no encontrado (`404`).
- [ ] Usar *Ver en inventario*: abre la ficha correspondiente.
- [ ] Usar *Registrar mantenimiento*: abre el modal con el equipo
      preseleccionado.
- [ ] Pulsar *Imprimir etiqueta*: se abre el diálogo con el Code128 y los datos
      del equipo; el código se puede volver a escanear.
- [ ] Si hay cámara y permisos, activar la vista previa; en Edge/Chrome se
      intenta decodificar con `BarcodeDetector` y, si no está disponible, con
      ZXing.

### 4.7 Responsive y dependencias locales

- [ ] Reducir el ancho: el sidebar pasa a Offcanvas y las tablas se desplazan.
- [ ] Desconectar internet después de cargar: estilos, iconos, DataTables,
      JsBarcode, ZXing, sesión y API local siguen funcionando.
- [ ] Confirmar que `/api/docs/` conserva Swagger UI: sus assets son locales.

### 4.8 Persistencia real

- [ ] Los cambios de un navegador se ven en el otro al recargar.
- [ ] Reiniciar solo el contenedor `db` conserva los registros.
- [ ] Para restaurar la demo:

```powershell
cd ticontrol
docker compose run --rm web python manage.py seed_demo --reset
```

- [ ] Confirmar que no hay usuarios ni datos de negocio en `localStorage` o
      `sessionStorage`.

### 4.9 Pruebas automatizadas

- [ ] Ejecutar la suite Django: `docker compose run --rm web python manage.py test`.
      Deben pasar **41 pruebas**.
- [ ] Ejecutar `npm ci` y `npm run test:e2e` desde la raíz del repositorio.
- [ ] Confirmar las tres pruebas E2E: flujo integral con dos sesiones, etiqueta
      Code128 decodificada y respaldo ZXing sin `BarcodeDetector`.
- [ ] Verificar que GitHub Actions ejecuta la suite Django, la validación de
      producción/estáticos y el E2E en cada push o pull request.
- [ ] Restaurar la demo con `seed_demo --reset` después de una ejecución local.

### 4.10 Despliegue, respaldo y aceptación

- [ ] Construir la imagen de producción y comprobar que el usuario no es root:
      `docker compose build web`.
- [ ] Validar la configuración con `DEBUG=False`:
      `python manage.py check --deploy --fail-level WARNING`.
- [ ] Ejecutar Gunicorn + WhiteNoise y comprobar `/health/`, `/`, un CSS
      estático, HSTS, `X-Frame-Options` y cookies `Secure`.
- [ ] Crear un respaldo y restaurarlo en una base temporal:

```powershell
cd ticontrol
python scripts/backup_restore.py backup
python scripts/backup_restore.py verify
```

- [ ] Confirmar que el verificador reporta las mismas filas, restricciones e
      índices y elimina la base temporal.
- [ ] Publicar con el Blueprint `render.yaml`, crear un superusuario único
      desde Render Shell y comprobar la URL HTTPS y `/health/`. No ejecutar
      `seed_demo` en producción.
- [ ] Completar [`CHECKLIST-PRODUCCION.md`](CHECKLIST-PRODUCCION.md).

Las capturas de este manual se regeneran con la demo activa:

```powershell
npm run capture:manual
```

---

## 5. Anexos

### Anexo A — Mapa de archivos

```text
EScam-UNP/
├── render.yaml                   # Blueprint de Render (web + PostgreSQL)
├── package.json                  # Scripts E2E y capturas
├── playwright.config.cjs
├── .github/workflows/ci.yml      # Django, producción y Playwright
├── tests/
│   ├── e2e/ticontrol.spec.cjs    # 3 pruebas E2E
│   └── screenshots/capture.cjs   # capturas reales del manual
├── DOCUMENTOS/
│   ├── MANUAL-Frontend-TI.md
│   ├── CHECKLIST-PRODUCCION.md
│   └── capturas/                 # 7 PNG de este manual
└── ticontrol/
    ├── templates/
    │   ├── index.html            # Login
    │   ├── equipos.html          # Inventario
    │   ├── asignaciones.html     # Asignaciones
    │   ├── mantenimiento.html    # Mantenimiento
    │   └── escaner.html          # Escáner
    ├── static/
    │   ├── css/styles.css        # Variables, login, sidebar, escáner y etiqueta
    │   ├── vendor/               # Bootstrap, Icons, jQuery, DataTables, JsBarcode y ZXing
    │   └── js/
    │       ├── core/
    │       │   ├── api.js        # fetch, CSRF, errores, loading y 401
    │       │   ├── labels.js     # etiqueta Code128 y vista de impresión
    │       │   ├── session.js    # usuario del servidor, roles y logout
    │       │   └── utils.js      # fechas, escape HTML y helpers de UI
    │       ├── data/api-store.js # interfaz TI.data sobre la API
    │       └── ...
    ├── apps/
    │   ├── api/                  # serializers, permisos, vistas y tests
    │   ├── core/management/commands/
    │   │   ├── seed_demo.py      # datos sintéticos locales
    │   │   └── check_production.py
    │   └── ...
    ├── config/
    │   ├── settings.py           # entorno, seguridad, estáticos y PostgreSQL
    │   ├── urls.py
    │   └── views.py              # páginas protegidas, login y health
    ├── database/
    │   ├── schema.sql
    │   ├── seed.sql
    │   └── queries.sql
    ├── scripts/
    │   ├── export_sql.py
    │   └── backup_restore.py     # pg_dump + restauración temporal
    ├── Dockerfile                # usuario sin privilegios + Gunicorn
    ├── compose.yaml
    ├── gunicorn.conf.py
    ├── requirements.txt
    └── .env.example
```

La automatización E2E vive en `tests/e2e/`; las capturas se generan desde
`tests/screenshots/` y el CI se define en `.github/workflows/ci.yml`.

### Anexo B — Endpoints reales

| Pantalla | Método | Endpoint | Respuestas |
|---|---|---|---|
| Login | POST | `/api/auth/login/` | 200 sesión + usuario · 401 credenciales · 403 CSRF |
| Sesión | GET | `/api/auth/me/` | 200 usuario · 401 sin sesión |
| Logout | POST | `/api/auth/logout/` | 204 · 401 sin sesión |
| Equipos | GET/POST | `/api/equipos/` | 200 lista · 201 creado · 400 inválido · 403 técnico |
| Equipos | GET/PATCH | `/api/equipos/<codigo>/` | 200 ficha · 400 inválido · 404 · 403 escritura técnica |
| Disponibles | GET | `/api/equipos/disponibles/` | 200 lista |
| Asignaciones | GET/POST | `/api/asignaciones/` | 200 lista · 201 creada · 400 regla · 403 técnico |
| Devolución | POST | `/api/asignaciones/<id>/devolver/` | 200 devuelta · 400 inválida · 403 técnico |
| Mantenimiento | GET/POST | `/api/mantenimientos/` | 200 lista · 201 creado · 400 regla |
| Escáner | GET | `/api/escaner/<codigo>/` | 200 ficha · 404 no encontrado |
| Dashboard | GET | `/api/estadisticas/` | 200 métricas |

La referencia completa y los esquemas de request/response están en
`/api/docs/` y `/api/schema/`.

### Anexo C — Exportar este manual a PDF

1. **VS Code:** abrir el `.md`, usar `Ctrl+Shift+V` y luego *Print* para guardar
   como PDF. Las imágenes se resuelven desde `DOCUMENTOS/capturas/`.
2. **Pandoc:** desde `DOCUMENTOS/`:

```powershell
pandoc MANUAL-Frontend-TI.md -o MANUAL-Frontend-TI.pdf `
  --pdf-engine=xelatex -V lang=es --resource-path=.
```

3. Para regenerar las capturas, con la demo activa en `http://127.0.0.1:8000`:

```powershell
npm run capture:manual
```

### Anexo D — Ejecutar y reiniciar

```powershell
cd ticontrol
Copy-Item .env.example .env
docker compose up -d db
docker compose run --rm web python manage.py migrate
docker compose run --rm web python manage.py seed_demo
docker compose up -d web
# Abrir http://localhost:8000/
```

Reiniciar los datos:

```powershell
docker compose run --rm web python manage.py seed_demo --reset
```

La clave `ticontrol_demo_v1` y los módulos `mock-data.js`, `demo-store.js` y
`guard.js` ya no existen. La persistencia y la sesión son responsabilidad de
Django/PostgreSQL.

### Anexo E — Contrato de `TI.data` sobre la API

| Método | Uso | Endpoint |
|---|---|---|
| `listEquipos()` / `getEquipo(codigo)` | Inventario y ficha | `GET /api/equipos/` · `GET /api/equipos/<codigo>/` |
| `createEquipo(payload)` / `updateEquipo(codigo, payload)` | Alta y edición | `POST /api/equipos/` · `PATCH /api/equipos/<codigo>/` |
| `listEmpleados()` / `listTecnicos()` / `listAreas()` | Selects | `GET /api/empleados/` · `/api/tecnicos/` · `/api/areas/` |
| `equiposDisponibles()` | Equipos libres | `GET /api/equipos/disponibles/` |
| `listAsignaciones()` / `getAsignacion(id)` | Historial y detalle | `GET /api/asignaciones/` · `/api/asignaciones/<id>/` |
| `createAsignacion(payload)` / `devolverAsignacion(id, payload)` | Préstamo y devolución | `POST /api/asignaciones/` · `/api/asignaciones/<id>/devolver/` |
| `listMantenimientos()` / `getMantenimiento(id)` | Historial y detalle | `GET /api/mantenimientos/` · `/api/mantenimientos/<id>/` |
| `createMantenimiento(payload)` | Intervención + estado | `POST /api/mantenimientos/` |
| `getFichaEquipo(codigo)` | Equipo + historial | `GET /api/escaner/<codigo>/` |
| `stats()` | Métricas de dashboards | `GET /api/estadisticas/` |
| `reset()` | Ya no se usa | Responde error; usar `seed_demo --reset` |

Todos los errores de la API se normalizan en `core/api.js` para mostrarse en
las alertas o modales correspondientes.

### Anexo F — Despliegue en Render

Requisitos: repositorio en GitHub y una cuenta gratuita de Render. El archivo
[`render.yaml`](../render.yaml) define el servicio web y la base PostgreSQL.

1. Subir el repositorio a GitHub.
2. En Render, elegir **New → Blueprint**, conectar el repositorio y aplicar el
   blueprint. Render crea `ticontrol-db`, genera `DJANGO_SECRET_KEY`, conecta
   `DATABASE_URL` y publica el servicio.
3. El comando de inicio ejecuta las migraciones, `check --deploy`,
   `check_production` (bloquea contraseñas demo) y Gunicorn. El build ejecuta
   `collectstatic`.
4. Abrir **Shell** del servicio y crear el administrador:

```bash
python manage.py createsuperuser
python manage.py shell -c "from apps.usuarios.models import Usuario; Usuario.objects.filter(is_superuser=True).update(rol='ADMIN')"
```

5. Verificar `https://<servicio>.onrender.com/health/`, el certificado HTTPS,
   `/api/docs/` y el login con el administrador recién creado.

**No ejecutar `seed_demo` en producción:** las credenciales académicas están
bloqueadas por `check_production`. El plan gratuito de Render puede suspender
el servicio por inactividad y la base gratuita tiene vigencia limitada; revisar
el estado antes de la exposición. La URL pública solo debe registrarse después
de comprobarla.

### Anexo G — Respaldo y restauración verificable

Con la demo local activa:

```powershell
cd ticontrol
python scripts/backup_restore.py backup
python scripts/backup_restore.py verify
```

El primer comando crea un `pg_dump` en formato custom dentro de `backups/`
(ignorado por Git) y un archivo `.sha256`. El segundo:

1. Verifica el hash del respaldo.
2. Crea una base temporal `ticontrol_restore_<fecha>`.
3. Ejecuta `pg_restore` con `--exit-on-error`.
4. Compara filas de las tablas de la aplicación, migraciones, cantidad de
   tablas, restricciones e índices.
5. Elimina la base temporal incluso si hay errores.

Evidencia de la prueba local del **26/10/2026**:

```text
Respaldo: backups/ticontrol-20261026T165306Z.dump (54,2 KiB)
SHA-256: 2d015f2646712e6af69c9005768719c2b3ad2ed93b34734bb35e209c0af09e47
Restauración verificada: usuarios=4, areas=5, empleados=5, equipos=8,
asignaciones=5, mantenimientos=6
Estructura verificada: tablas=15, restricciones=46, índices=51
```

Para una operación real se debe programar `backup` a diario y ejecutar
`verify` al menos una vez por semana. En Windows puede usarse el Programador de
tareas; en Linux/macOS, `cron`. En Render, el plan gratuito no ofrece respaldos
administrados: usar una base con respaldo del proveedor o ejecutar un
`pg_dump` externo programado con la cadena de conexión segura.

---

*Fin del manual — Sistema de Control de Equipos Informáticos (TI).*
