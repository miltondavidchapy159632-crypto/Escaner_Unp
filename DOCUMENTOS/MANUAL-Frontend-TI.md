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
| **Versión del manual** | 6.0 — 28/11/2026 (roles, responsables directos y alcance por facultad) |

---

## 1. Resumen ejecutivo

El presente manual documenta el funcionamiento del sistema integrado. La
interfaz es una **pantalla única** (`panel.html`) con secciones —Panel, Equipos,
Facultades, Asignaciones, Mantenimiento, Mis equipos, Solicitudes, Escáner,
Usuarios y Auditoría— cuya visibilidad depende del rol del usuario. El login y
el panel son plantillas servidas por Django y consumen la misma API JSON. La
sesión, los permisos, las validaciones y la persistencia viven en el servidor;
el navegador no guarda usuarios ni registros de negocio en `localStorage`.

**Alcance de facultades:** cada equipo tiene una facultad; el administrador la
registra y gestiona sin eliminarla; el técnico cubre una o varias facultades; el
solicitante tiene una facultad directa en su cuenta y consulta en lectura ese
inventario. Una asignación nueva vincula el equipo con un usuario activo de rol
`SOLICITANTE` de la misma facultad. “Mis equipos” filtra por
`responsable=request.user`. El solicitante puede solicitar soporte sobre equipos
operativos o en reparación de su facultad sin necesidad de tenerlos asignados.
Las asignaciones antiguas cuya ficha de empleado no tenía usuario conservan
`responsable=NULL` y el nombre histórico. El estado interno `EN_REPARACION` se
presenta como **En mantenimiento**.

**Verificación histórica:** la fase de facultades registró 154 pruebas Django,
10 pruebas E2E y OpenAPI válido el 28/11/2026. Esos totales son previos al
refactor de responsables y no certifican el estado actual. En ese corte, la
clasificación de la base real, las capturas nuevas, staging y el despliegue
seguían pendientes. Se conservan autenticación por sesión, CSRF, etiquetas
Code128, escáner ZXing, respaldos y configuración de producción documentada en
versiones anteriores.

**Corte actual (02/12/2026):** 171 pruebas Django, 52 pruebas Flutter, 10 E2E
web y 11 E2E de Flutter Web aprobadas; OpenAPI válido y 37 métodos/rutas de
Flutter verificados. Las capturas de aceptación están en
`DOCUMENTOS/capturas/flutter/` y el respaldo/restauración del esquema actual se
validó en bases temporales. Staging, publicación HTTPS, pruebas físicas y
aprobación formal siguen pendientes.

**Estado de la publicación:** el repositorio está preparado para Render y la
configuración se validó localmente con Gunicorn/WhiteNoise. La URL HTTPS pública
queda pendiente de conectar el repositorio a una cuenta de Render y ejecutar el
Blueprint; no se declara una URL que no haya sido verificada.

**Fuera de alcance:** alta disponibilidad, notificaciones por correo, auditoría
avanzada, exportación PDF y separación de roles de base de datos para
migración/ejecución. La demo usa datos sintéticos y credenciales académicas.

---

## 2. Arquitectura y decisiones de diseño

### 2.1 Stack utilizado

- **Django 5.2:** sirve las plantillas, protege las páginas con
  `login_required`, administra la sesión y ejecuta las reglas de negocio.
- **Django REST Framework 3.18:** serializers, permisos, respuestas JSON y
  validación de escrituras.
- **PostgreSQL 16:** fuente de verdad de facultades, usuarios, equipos,
  asignaciones, mantenimientos, solicitudes, sesiones e intentos de login. Corre
  en Docker Compose.
- **Gunicorn 26 + WhiteNoise 6:** servidor WSGI y entrega comprimida de los
  estáticos en producción, sin un servidor web adicional. `dj-database-url`
  interpreta `DATABASE_URL` en Render y `python-dotenv` conserva el flujo local.

### 2.2 Sistema de diseño (Fase 6: tema oscuro)

La interfaz usa un **tema oscuro total** con **sidebar lateral** y barra
superior delgada:

- **Superficies:** fondo `#0D1017`, tarjetas `#161C29`, bordes `#232B3B`;
  texto claro `#E8ECF4` con niveles de énfasis.
- **Acentos neón:** turquesa `#2DD4BF` (primario), esmeralda `#10B981`,
  éxitos `#34D399`, avisos `#FBBF24`, peligros `#F87171` e info `#38BDF8`.
- **Botones primarios** con gradiente turquesa→esmeralda y texto oscuro;
  radios 9–10 (botones y campos), 14–16 (tarjetas) y 18 (modales).
- **Jerarquía del panel:** encabezados con contexto, una acción principal por
  sección, indicadores compactos y bloques de detalle plegables cuando aportan
  información secundaria.
- **Pills de estado** translúcidos (Operativo/verde, En mantenimiento/ámbar,
  Dado de baja/gris, Activa/turquesa…).
- **Login:** composición split-screen clara. La columna izquierda muestra el
  collage del laboratorio, tarjetas flotantes y el título con palabras clave en
  azul institucional; la derecha concentra el acceso con botones tipo píldora.
  En móvil el collage se oculta y el formulario ocupa todo el ancho.
- **Navegación:** sidebar oscuro con las secciones (la activa se resalta con
  gradiente turquesa) y barra superior delgada con título, búsqueda global
  (filtra la tabla de la sección activa) y avatar con iniciales; en móvil la
  navegación pasa a un menú offcanvas.
- Todo sin dependencias externas (fuentes del sistema, sin internet).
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

### 2.3 Flujo de datos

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
- Una asignación nueva exige un equipo operativo y un responsable activo con rol
  `SOLICITANTE`; ambos deben pertenecer a la misma facultad activa.
- El técnico necesita cobertura de la facultad para consultar equipos y registrar
  mantenimientos; un solicitante solo lee los equipos de su facultad.
- Permisos por rol en cada operación de escritura.

Ocultar un botón en la interfaz no sustituye la autorización: si un técnico
intenta `POST /api/equipos/` directamente, Django responde `403`; una ficha o
un escaneo fuera del alcance responde `404` sin revelar el registro.

### 2.4 Diseño adaptativo

- **Escritorio (≥992 px):** sidebar lateral fijo de 250 px y barra superior con
  nombre y rol del usuario.
- **Tablet/móvil (<992 px):** el sidebar se convierte en un menú Offcanvas y los
  modales ocupan el ancho disponible. En Inventario, las columnas secundarias se
  ocultan para priorizar equipo, estado y acciones; el detalle completo sigue en
  la ficha. La página no debe generar desplazamiento horizontal.
- **Login:** en escritorio, dos columnas (60 % collage / 40 % acceso); por
  debajo de 992 px el collage se oculta y el acceso pasa a una sola columna.
- **Escáner:** contenedor mobile-first de máximo 640 px, con cámara, lector USB
  e ingreso manual.

---

## 3. Detalle de la pantalla única y sus secciones

### 3.1 Inicio de sesión — `/` o `/index.html`

**Objetivo.** Autenticar al usuario contra Django y abrir el panel único en la
sección solicitada o, por defecto, en Equipos.

**Componentes clave.**

- Vista rápida cuando existe un perfil recordado: avatar con iniciales, nombre,
  rol, botón primario *Continuar* y acción *Usar otro perfil*.
- Formulario tradicional con campos *Correo electrónico* y *Contraseña*, botón
  para mostrar/ocultar la contraseña, casilla *Recordarme* y alerta `#loginAlert`.
- Modales informativos para *Crear una cuenta* y *¿Olvidó su contraseña?*.
- Validación nativa con `checkValidity()` y clase `was-validated`.
- Spinner y botón deshabilitado mientras se envía el formulario.

**Lógica real.**

- `TI.auth.login()` hace `POST /api/auth/login/` con `credentials:
  same-origin` y el token CSRF.
- Si la respuesta es correcta, Django crea la sesión y devuelve el usuario. La
  opción *Recordarme* extiende la sesión a 30 días; sin ella es una cookie de
  sesión del navegador.
- La redirección conserva un parámetro `next` seguro; si no existe, va a
  `panel.html`.
- *Recordarme* guarda en `localStorage` solo el correo, el nombre y el rol para
  la vista rápida; nunca la contraseña ni el token de sesión. El botón
  *Continuar* usa la Credential Management API del navegador solo cuando la
  credencial pertenece al mismo correo mostrado; si no está disponible,
  precarga el correo y pide la contraseña en el formulario.
- Un `401` muestra «Usuario o contraseña incorrectos.» sin redirigir.
- El panel no incluye un guardia JavaScript: Django redirige al login si no
  hay sesión, y `panel.js` solo muestra las secciones permitidas al rol.

![Pantalla de inicio de sesión](capturas/01-login.png)

*Figura 3.1 — Login split-screen: collage del laboratorio, título con palabras
clave y formulario de acceso con botones tipo píldora.*

---

### 3.2 Panel único y secciones — `/panel.html`

**Objetivo.** Reunir toda la operación en una sola pantalla: el menú lateral
muestra las secciones según el rol y la URL `?seccion=` mantiene el historial
del navegador sin recargar.

**Componentes clave.**

- Secciones: **Panel** (dashboard), **Equipos**, **Facultades**, **Asignaciones**,
  **Mantenimiento**, **Mis equipos**, **Solicitudes**, **Escáner**, **Usuarios**
  y **Auditoría**.
- El administrador accede a la gestión completa; el técnico a Panel, Equipos,
  Mantenimiento, Solicitudes y Escáner dentro de sus coberturas; el solicitante
  a Panel, Equipos (solo lectura), Mis equipos, Solicitudes y Escáner dentro de
  su facultad. Las secciones restringidas no aparecen ni forzando la URL.
- El dashboard comienza con un bloque de prioridad según el rol y luego muestra
  una sola fila de indicadores, evitando repetir los mismos totales.
- La barra superior muestra el título de la sección activa, el nombre y el rol
  del usuario; el buscador global adapta su texto al alcance de la sección.
- El sidebar pasa a Offcanvas en pantallas menores de 992 px.

**Lógica real.**

- `panel.js` interpreta `?seccion=`, valida el rol y publica el refresco de la
  sección; cada módulo (`equipos.js`, `asignaciones.js`, …) se registra con
  `TI.panel.registrar()`.
- Al salir del escáner se apaga la cámara automáticamente.
- Las URLs legacy (`/equipos.html`, `/asignaciones.html`, …) redirigen a la
  sección correspondiente del panel.

### 3.3 Inventario — `panel.html?seccion=equipos`

**Objetivo.** Consultar el parque informático autorizado y, como administrador,
registrar o editar equipos.

**Componentes clave.**

- Cuatro métricas: Total, Operativos, En mantenimiento y Dados de baja.
- Tabla DataTables con Equipo (código y tipo), Facultad, Marca/modelo,
  Adquisición, Estado y Acciones. En móvil se ocultan las columnas secundarias.
- Filtros por facultad y estado, búsqueda, ordenamiento y paginación local. El
  administrador puede combinar ambos filtros; técnico y solicitante nunca
  amplían su alcance.
- Estado vacío diferenciado entre inventario sin registros, falta de alcance y
  búsqueda sin resultados, con acción para limpiar los filtros.
- Modal de alta/edición con código, tipo, facultad obligatoria, marca, modelo,
  serie, fecha, estado, ubicación y observaciones. En edición se conserva una
  facultad inactiva existente.
- Ficha con facultad, datos del equipo, asignación activa e historial.
- Botón de impresora en cada fila y en la ficha para generar una etiqueta
  Code128; el administrador y el técnico pueden imprimir, el solicitante no.
- El solicitante solo tiene la acción de consulta; técnico y solicitante no
  pueden crear ni editar equipos.

**Lógica real.**

- `GET /api/equipos/` carga la tabla para los tres roles, aplicando el queryset
  de facultad antes de cualquier filtro. El administrador ve todo; el técnico
  sus coberturas; el solicitante la facultad directa de su cuenta.
- `POST /api/equipos/` crea el equipo con facultad activa; el código se
  normaliza a mayúsculas y un duplicado devuelve `400` dentro del modal.
- `PATCH /api/equipos/<codigo>/` guarda la edición (solo admin).
- El botón queda deshabilitado hasta que la sección termina de cargar y
  conectar sus eventos, evitando formularios abiertos con catálogos vacíos.
- `TI.labels.print()` construye la etiqueta con JsBarcode y abre el diálogo de
  impresión del navegador. La hoja de estilos oculta la interfaz y deja visible
  solo la etiqueta de 78 × 46 mm.
- Todos los datos insertados en la tabla se escapan antes de renderizarse.

![Inventario de equipos](capturas/02-equipos.png)

*Figura 3.3a — Inventario con métricas, tabla, filtros y acciones de etiqueta.*

![Modal de registro de equipo](capturas/03-modal-equipo.png)

*Figura 3.3b — Modal de alta de equipo; los campos y el servidor validan el
código duplicado.*

---

### 3.3.1 Facultades — `panel.html?seccion=facultades` (solo admin)

**Objetivo.** Mantener el catálogo de facultades sin borrar información
histórica.

- Tabla con código, nombre, estado (Activa/Inactiva), búsqueda y acciones de
  editar o cambiar estado.
- El modal permite registrar una facultad o cambiar su nombre. Los nombres
  duplicados se rechazan sin distinguir mayúsculas, espacios repetidos ni acentos.
- El código es de solo lectura y se genera con `F` más las iniciales
  significativas: `Facultad de Ciencias` → `FC`; `Facultad de Ciencias
  Administrativas` → `FCA`. Las colisiones reciben sufijo numérico (`FC2`) y
  cambiar el nombre conserva el código.
- `POST /api/facultades/` crea el registro; `PATCH /api/facultades/<id>/`
  actualiza nombre o estado. No existe `DELETE`: se usa `activo=False`.
- El administrador ve facultades activas e inactivas; técnico y solicitante
  solo pueden consultar las facultades de su alcance para filtros y formularios.
- Desactivar una facultad conserva equipos, cuentas e historial. Las facultades
  inactivas no se ofrecen para nuevas altas, pero siguen visibles en registros
  existentes y coberturas ya guardadas.
- Antes de desactivar una facultad con trabajo abierto, el administrador debe
  revisar solicitudes y coberturas.

---

### 3.5 Asignaciones — `panel.html?seccion=asignaciones` (solo admin)

**Objetivo.** Vincular un equipo operativo con un usuario responsable de rol
`SOLICITANTE` y registrar su devolución, conservando el historial. La sección
solo existe para el administrador.

**Componentes clave.**

- Métricas: Disponibles, Asignados, Activas y Devueltas.
- Tabla con equipo, facultad, responsable, fecha de entrega, devolución prevista,
  devolución real, estado y acciones.
- Modal de nueva asignación con equipo disponible, solicitante responsable,
  fechas y observaciones. Los selectores muestran la facultad para evitar
  combinaciones inválidas.
- Modal de devolución con fecha y observaciones.
- Modal de detalle con la trazabilidad completa.

**Lógica real.**

- `GET /api/equipos/disponibles/` ofrece solo equipos operativos sin asignación
  activa; `TI.data.listSolicitantes()` consulta `/api/usuarios/?rol=SOLICITANTE`
  para cargar responsables activos (ambos recursos son solo para admin).
- `POST /api/asignaciones/` exige `responsableId`, valida fechas,
  disponibilidad, usuario activo con rol `SOLICITANTE`, facultades iguales y
  activas, y bloquea el equipo dentro de una transacción.
- El nombre del responsable se copia a `responsableNombre` al crear la
  asignación. Una asignación migrada sin cuenta muestra `responsableId: null`,
  su nombre histórico y “Sin cuenta”; no se ofrece como responsable nueva.
- `POST /api/asignaciones/<id>/devolver/` registra la devolución y libera el
  equipo si sigue operativo.
- Un equipo asignado no se puede asignar por segunda vez; la regla se aplica en
  el serializer y en la restricción de PostgreSQL.
- La devolución no puede ser anterior a la entrega.

![Asignaciones](capturas/04-asignaciones.png)

*Figura 3.4 — Asignaciones activas y devueltas, con la fecha prevista y las
acciones de detalle y devolución.*

---

### 3.5 Mantenimiento — `panel.html?seccion=mantenimiento`

**Objetivo.** Registrar revisiones, reparaciones y otras intervenciones, y
mantener actualizado el estado del equipo.

**Componentes clave.**

- Métricas: Total de intervenciones, Revisiones, Reparaciones y Resultado
  operativo.
- Tabla con fecha, equipo, facultad, técnico, tipo, descripción, resultado y
  detalle.
- Filtros por tipo, resultado y facultad cuando el backend los expone; la
  interfaz usa los nombres de columna para la búsqueda de DataTables.
- Modal de registro con equipo, fecha, tipo, técnico, descripción,
  observaciones y resultado final.
- El administrador ve todo el historial y puede elegir un técnico que cubra la
  facultad del equipo.
- El técnico ve la sección como **«Mis mantenimientos»**: intervenciones
  propias o registradas por él, queda preseleccionado y no puede elegir otro
  técnico. Solo puede registrar intervenciones en equipos de sus facultades.

**Lógica real.**

- `GET /api/mantenimientos/` filtra por `tecnico=request.user` **o**
  `registrado_por=request.user` cuando el usuario es técnico; el detalle de una
  intervención ajena devuelve `404`.
- `GET /api/tecnicos/` solo existe para el administrador.
- `POST /api/mantenimientos/` exige sesión. El técnico solo se registra a sí
  mismo; el administrador puede elegir.
- El servidor guarda la intervención y actualiza el estado del equipo en una
  transacción. Si la validación falla, no se cambia el estado.
- Dar de baja un equipo con asignación activa devuelve `400`.

![Mantenimiento](capturas/05-mantenimiento.png)

*Figura 3.5 — Historial de intervenciones y filtros por tipo y resultado
(vista del administrador).*

---

### 3.6 Escáner — `panel.html?seccion=escaner`

**Objetivo.** Consultar rápidamente la ficha de un equipo desde el celular o
con un lector USB.

**Componentes clave.**

- Visor de cámara con `getUserMedia` y animación de láser.
- Botón *Activar cámara* y alternativa *Simular lectura* para la demo.
- Campo de ingreso manual que también acepta un lector USB (Enter).
- Ficha con código, facultad, tipo, marca/modelo, serie, adquisición, estado,
  ubicación, responsable activo e historial de mantenimiento.
- Botón *Imprimir etiqueta* para generar el Code128 del equipo encontrado.
- Enlaces a Inventario y a Mantenimiento con el código preseleccionado
  (navegan a la sección correspondiente del panel).

**Lógica real.**

- `GET /api/escaner/<codigo>/` devuelve la ficha completa para un código
  existente dentro del alcance. Un código inexistente o ajeno devuelve `404`
  con un mensaje en español que permanece visible hasta el siguiente intento.
- La cámara se procesa en el dispositivo con `BarcodeDetector` cuando el
  navegador lo soporta. Si la API no existe o no se puede construir, el mismo
  flujo usa ZXing con un lienzo local y mantiene el stream de la cámara.
- El lector USB y el ingreso manual siguen funcionando con o sin cámara. Todos
  los códigos se normalizan antes de consultar la API.
- La etiqueta reutiliza el módulo `core/labels.js`, por lo que el código
  impreso y el código escaneado son exactamente el mismo.
- Al cambiar de sección, el panel apaga la cámara y detiene la detección.
- Códigos demo: `TI-LAP-001` (operativo y asignado), `TI-LAP-002` (en
  reparación) y `TI-IMP-005` (dado de baja).

![Escáner con ficha del equipo](capturas/06-escaner-ficha.png)

*Figura 3.6 — Escáner después de consultar `TI-LAP-001` por ingreso manual o
lector USB, con ficha, responsable e historial.*

---

### 3.7 Usuarios — `panel.html?seccion=usuarios` (solo admin)

**Objetivo.** Administrar las cuentas del sistema: altas, roles, estado y
contraseñas, sin salir de la aplicación.

**Componentes clave.**

- Tabla con usuario, nombre, correo, facultad/coberturas, rol y estado.
- Modal de alta con usuario, rol, nombres, apellidos, correo, contraseña,
  facultad/coberturas según el rol y casilla *Cuenta activa*.
- El técnico debe seleccionar al menos una facultad activa; el selector múltiple
  conserva sus coberturas al editar, incluso si alguna fue desactivada.
- El solicitante debe seleccionar una facultad activa en su cuenta. Una facultad
  inactiva ya asignada se conserva al editar otros datos. No hay selector de
  empleado ni vínculo laboral.
- Modal de edición: el usuario no se puede modificar y la contraseña es
  opcional (en blanco se conserva la actual).

**Lógica real.**

- `GET/POST /api/usuarios/` y `GET/PATCH /api/usuarios/<username>/` son
  exclusivos del administrador (`403` para el técnico).
- El rol acepta el código interno o la etiqueta visible («Técnico»). Las
  respuestas de usuario no incluyen `empleadoId`.
- Protecciones del servidor: nadie puede desactivarse ni cambiarse el rol a sí
  mismo, el username no se modifica y el sistema no puede quedarse sin
  administradores activos.
- No existen endpoints de áreas o empleados. Los catálogos vigentes son
  Facultades, Técnicos y Usuarios.

![Gestión de usuarios](capturas/08-usuarios.png)

*Figura 3.7 — Sección Usuarios del administrador con roles y estados.*

![Etiqueta Code128 generada](capturas/07-etiqueta-code128.png)

*Figura 3.8 — Etiqueta Code128 de 78 × 46 mm generada localmente por JsBarcode;
la etiqueta fue decodificada por ZXing en la prueba E2E.*

![Panel del técnico](capturas/09-panel-tecnico.png)

*Figura 3.9 — Misma pantalla única con sesión de técnico: el menú no muestra
Asignaciones ni Usuarios y el inventario es de solo lectura.*

![Mis mantenimientos](capturas/10-mis-mantenimientos.png)

*Figura 3.10 — La sección Mantenimiento del técnico muestra intervenciones
propias o registradas por él.*

### 3.8 Mis equipos y solicitudes

**Objetivo.** Separar la custodia patrimonial del reporte de fallas por
facultad.

- **Inventario** muestra los equipos de la facultad de la cuenta en modo
  lectura. **Mis equipos** muestra solamente las asignaciones activas con
  `responsable=request.user`; puede estar vacío aunque existan equipos en su
  facultad.
- En **Solicitudes**, el botón *Nueva solicitud* abre un selector con los equipos
  operativos o en reparación de la facultad visible. Los equipos dados de baja
  no aparecen. El acceso directo *Reportar falla* de Mis equipos preselecciona el
  código y lleva a la misma solicitud.
- El solicitante completa equipo, prioridad y descripción. La API crea la
  solicitud `PENDIENTE`, sin técnico y sin mantenimiento, y no cambia el estado
  del equipo.
- El solicitante ve y puede cancelar sus solicitudes pendientes. El técnico ve
  las solicitudes asignadas y las pendientes de las facultades que cubre; puede
  tomar una pendiente. El administrador ve todas y asigna técnicos con cobertura
  de la facultad del equipo.
- La API también exige facultad directa y rechaza equipos ajenos o dados de baja,
  aunque se manipule el formulario. No se envían notificaciones automáticas en
  esta fase.

---

## 4. Guía de prueba y guion de exposición

Tiempo estimado: 15 minutos. La demo debe ejecutarse desde
`http://localhost:8000/`, no con `file://`.

### 4.0 Guion cronometrado

| Tramo | Acción frente al jurado | Evidencia que debe quedar visible |
|---|---|---|
| 0:00–1:00 | Presentar el problema: inventario disperso, préstamos sin trazabilidad y mantenimiento desconectado del estado. Mostrar la arquitectura de tres capas. | La pantalla única con sus secciones y el esquema navegador → Django → PostgreSQL. |
| 1:00–3:00 | Iniciar sesión como administrador y, en una ventana privada, como técnico. Mostrar que es la misma pantalla con accesos y facultades distintos. | Dos sesiones independientes; el menú del técnico no muestra Asignaciones, Usuarios ni Facultades, ni el botón *Nuevo equipo*. |
| 3:00–5:00 | Registrar una facultad, crear un equipo con esa facultad y repetir el mismo código. Recargar la ventana del técnico. | Alta de facultad y equipo, error de duplicado `400` y dato compartido en PostgreSQL. |
| 5:00–7:00 | Asignar el equipo a un solicitante activo de su misma facultad, intentar una segunda asignación y registrar la devolución. | Estado *Activa* → *Devuelta*; el equipo vuelve a disponibles. |
| 7:00–8:30 | Registrar una reparación como técnico y volver al inventario. | Estado *En mantenimiento*; el técnico ve intervenciones propias o registradas por él. |
| 8:30–10:30 | Consultar `TI-LAP-001` con el ingreso manual, buscar un código inexistente y abrir la etiqueta Code128. | Ficha completa, `404` controlado y etiqueta imprimible que se puede volver a escanear. |
| 10:30–11:30 | Crear un usuario como admin, cambiarle el rol y desactivarlo. Mostrar que el técnico no tiene la sección Usuarios. | Alta en la tabla, cambio de rol y estado *Inactiva*; `403` si el técnico llama la API. |
| 11:30–12:00 | Abrir Swagger en `/api/docs/`, el registro por facultad y mostrar la suite Django, el E2E y el workflow de CI. | Contrato OpenAPI y totales por facultad y estado; registrar los resultados de la ejecución actual, sin reutilizar totales históricos. |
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
- [ ] La base tiene los datos de `seed_demo`: 2 facultades, 9 usuarios, 8 equipos,
      5 asignaciones, 6 mantenimientos y 1 solicitud.
- [ ] La base real, si es la que se expondrá, tiene respaldo y clasificación de
      facultades; el `seed_demo` solo se usa en entornos académicos aislados.

### 4.2 Login, sesión y roles

- [ ] Enviar el formulario vacío: aparecen los mensajes de validación.
- [ ] Probar el ojo de la contraseña.
- [ ] Ingresar con una contraseña incorrecta: alerta sin redirigir.
- [ ] Entrar con `admin@ticontrol.local / admin123`: redirección a
      `panel.html` y rol *Administrador*, con todas las secciones del menú.
- [ ] En otra ventana o navegador entrar con
      `luis.garcia@ticontrol.local / tec123`: la sesión es
      independiente, el rol muestra *Técnico* y el menú no muestra
      *Asignaciones*, *Usuarios* ni *Facultades*.
- [ ] Abrir Facultades: registrar, editar, desactivar y reactivar una facultad;
      comprobar que no aparece la opción de eliminar.
- [ ] Como técnico, abrir `/panel.html?seccion=asignaciones` directamente: el
      panel muestra el dashboard, no la sección restringida.
- [ ] Cerrar sesión y abrir `/panel.html`: Django redirige al login.

### 4.3 Equipos y consistencia

- [ ] Como admin, verificar Total 8, Operativos 5, En mantenimiento 2 y Baja 1.
- [ ] Revisar “Equipos por facultad”: totales por estado y enlaces al listado
      filtrable de cada facultad.
- [ ] Registrar un equipo con código nuevo y facultad obligatoria; sube el total.
- [ ] Intentar el mismo código: aparece el error dentro del modal y no se
      crea un duplicado.
- [ ] Recargar la pantalla en el otro navegador: el equipo nuevo aparece.
- [ ] Abrir la ficha de `TI-LAP-001`: muestra responsable e historial.
- [ ] Pulsar el ícono de impresora de una fila: se abre la vista previa de la
      etiqueta Code128 sin el resto de la interfaz.
- [ ] Como técnico, confirmar que no aparecen *Nuevo equipo* ni editar, y que el
      filtro solo ofrece sus facultades.
- [ ] Como solicitante, consultar su inventario en lectura; verificar que una
      petición de escritura devuelve `403` y una ficha de otra facultad `404`.

### 4.4 Asignaciones

- [ ] Abrir *Nueva asignación*: solo aparecen equipos operativos libres.
- [ ] Asignar el equipo nuevo a un solicitante activo de su misma facultad y
      comprobar que pasa a *Activa*; una combinación de facultades distintas o
      un responsable inactivo se rechaza.
- [ ] Intentar asignarlo otra vez: ya no está en el select.
- [ ] Registrar la devolución con una fecha válida: pasa a *Devuelta* y el
      equipo vuelve a estar disponible.
- [ ] Probar una fecha anterior a la entrega: el servidor la rechaza.

### 4.5 Mantenimiento

- [ ] Como técnico, la sección se titula *Mis mantenimientos* y aparecen las
      intervenciones propias o registradas por él.
- [ ] Como técnico, abrir *Registrar intervención*: el técnico queda
      preseleccionado.
- [ ] Registrar una reparación con resultado *En reparación*.
- [ ] Volver a Inventario: el equipo muestra el nuevo estado y deja de estar
      disponible para asignación.
- [ ] Como admin, la sección muestra el historial completo y el formulario
      permite elegir el técnico.
- [ ] Intentar dar de baja un equipo con asignación activa: se rechaza.

### 4.6 Usuarios (solo admin)

- [ ] Crear un usuario con rol Técnico y al menos una facultad: aparece con
      estado Activa y sus coberturas; sin facultad el servidor lo rechaza.
- [ ] Crear un Solicitante con facultad directa: puede entrar, ver su perfil e
      inventario y crear una solicitud sobre un equipo de su facultad; “Mis
      equipos” aparece vacío si no tiene asignaciones como responsable.
- [ ] Crear un Solicitante sin facultad: el servidor lo rechaza; seleccionar una
      facultad inactiva nueva también se rechaza.
- [ ] Editar sus coberturas y comprobar que se conservan al cambiar otros datos.
- [ ] Editar su rol a Administrador y guardar sin contraseña: el cambio se
      refleja sin alterar la clave y desaparecen las coberturas de técnico.
- [ ] Desactivar la cuenta: pasa a *Inactiva*.
- [ ] Intentar editar al propio `admin` y desactivarlo o quitarle el rol: el
      servidor lo rechaza.
- [ ] Confirmar que el técnico no ve la sección y que `GET /api/usuarios/`
      con su sesión devuelve `403`.

### 4.7 Escáner

- [ ] Buscar `TI-LAP-001` manualmente o con el lector USB: aparece la ficha.
- [ ] Buscar `NO-EXISTE`: alerta de equipo no encontrado (`404`).
- [ ] Usar *Ver en inventario*: navega a la sección Equipos con la ficha
      correspondiente.
- [ ] Usar *Registrar mantenimiento*: abre el modal con el equipo
      preseleccionado.
- [ ] Pulsar *Imprimir etiqueta*: se abre el diálogo con el Code128 y los datos
      del equipo; el código se puede volver a escanear.
- [ ] Si hay cámara y permisos, activar la vista previa; en Edge/Chrome se
      intenta decodificar con `BarcodeDetector` y, si no está disponible, con
      ZXing.
- [ ] Cambiar de sección con la cámara encendida: el panel la apaga
      automáticamente.

### 4.8 Responsive y dependencias locales

- [ ] Reducir el ancho: el sidebar pasa a Offcanvas, Inventario muestra tres
      columnas esenciales y la página no presenta desplazamiento horizontal.
- [ ] Desconectar internet después de cargar: estilos, iconos, DataTables,
      JsBarcode, ZXing, sesión y API local siguen funcionando.
- [ ] Confirmar que `/api/docs/` conserva Swagger UI: sus assets son locales.

### 4.9 Persistencia real

- [ ] Los cambios de un navegador se ven en el otro al recargar.
- [ ] Reiniciar solo el contenedor `db` conserva los registros.
- [ ] Para restaurar la demo:

```powershell
cd ticontrol
docker compose run --rm web python manage.py seed_demo --reset
```

- [ ] Confirmar que no hay usuarios ni datos de negocio en `localStorage` o
      `sessionStorage`.

### 4.10 Pruebas automatizadas

- [ ] Ejecutar la suite Django: `docker compose run --rm web python manage.py test apps`.
      Deben pasar todas las pruebas actuales, incluidas las de roles, facultades,
      responsables, JWT, paginación y filtros opt-in. Registrar el total medido.
- [ ] Validar el esquema: `python manage.py spectacular --validate`.
- [ ] Ejecutar `npm ci` y `npm run test:e2e` desde la raíz del repositorio y
      registrar el total actual; no asumir los diez casos históricos.
- [ ] Verificar que GitHub Actions ejecuta la suite Django, la validación de
      producción/estáticos y el E2E en cada push o pull request.
- [ ] Restaurar la demo con `seed_demo --reset` después de una ejecución local.

### 4.11 Despliegue, respaldo y aceptación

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
│   ├── e2e/ticontrol.spec.cjs    # suite E2E actual
│   └── screenshots/capture.cjs   # capturas reales del manual
├── DOCUMENTOS/
│   ├── MANUAL-Frontend-TI.md
│   ├── CHECKLIST-PRODUCCION.md
│   └── capturas/                 # capturas del manual; requieren regeneración
└── ticontrol/
    ├── templates/
    │   ├── index.html            # Login
    │   └── panel.html            # Pantalla única (todas las secciones)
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
    │       ├── panel.js          # enrutador de secciones según el rol
    │       ├── dashboard.js      # tarjetas del panel (por rol)
    │       ├── facultades.js     # alta, edición y desactivación (solo admin)
    │       ├── auditoria.js      # historial administrativo y exportación CSV
    │       ├── equipos.js        # sección Inventario
    │       ├── asignaciones.js   # sección Asignaciones (solo admin)
    │       ├── mantenimiento.js  # sección Mantenimiento (propio si es técnico)
    │       ├── escaner.js        # sección Escáner
    │       └── usuarios.js       # sección Usuarios (solo admin)
    ├── apps/
    │   ├── api/
    │   │   ├── scopes.py         # alcance por facultad y rol
    │   │   └── ...               # serializers, permisos, vistas y tests
    │   ├── inventario/migrations/
    │   │   ├── 0002_facultad_empleado_facultad_equipo_facultad.py  # histórica
    │   │   ├── 0003_facultad_codigo.py
    │   │   └── 0004_remove_empleado_area_remove_empleado_facultad_and_more.py
    │   ├── usuarios/migrations/
    │   │   ├── 0004_usuario_facultades.py
    │   │   ├── 0005_usuario_facultad.py
    │   │   └── 0006_remove_usuario_empleado.py
    │   ├── asignaciones/migrations/
    │   │   └── 0003_remove_asignacion_empleado_asignacion_responsable_and_more.py
    │   ├── core/management/commands/
    │   │   ├── seed_demo.py      # datos sintéticos locales
    │   │   └── check_production.py
    │   └── ...
    ├── config/
    │   ├── settings.py           # entorno, seguridad, estáticos y PostgreSQL
    │   ├── urls.py
    │   └── views.py              # páginas protegidas, login y health
    ├── database/
    │   ├── README.md            # migraciones, advertencias y exportación
    │   ├── schema.sql           # histórico anterior al refactor; no restaurar
    │   ├── seed.sql             # histórico anterior al refactor; no restaurar
    │   └── queries.sql          # consultas del esquema actual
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
| Login | POST | `/api/auth/login/` | 200 sesión + usuario · 401 credenciales · 403 CSRF; sin `empleadoId` |
| JWT | POST | `/api/auth/token/` | 200 access + refresh · 401 credenciales |
| Sesión | GET | `/api/auth/me/` | 200 usuario · 401 sin sesión |
| Logout | POST | `/api/auth/logout/` | 204 · 401 sin sesión |
| Perfil | GET/PATCH | `/api/perfil/` | 200 perfil · 400 campos no editables |
| Usuarios | GET/POST | `/api/usuarios/` | Solo admin; filtros `search`, `rol`, `facultad` |
| Usuario | GET/PATCH | `/api/usuarios/<username>/` | Solo admin; `username` inmutable |
| Técnicos | GET | `/api/tecnicos/` | Solo admin; técnicos activos y cobertura |
| Equipos | GET/POST | `/api/equipos/` | 200 lista acotada · 201 creado · 400 inválido · 403 escritura no admin |
| Equipos | GET/PATCH | `/api/equipos/<codigo>/` | 200 ficha · 400 inválido · 404 · 403 escritura técnica |
| Disponibles | GET | `/api/equipos/disponibles/` | 200 lista |
| Asignaciones | GET/POST | `/api/asignaciones/` | 200 lista · 201 creada · 400 regla · 403 técnico |
| Asignación | GET | `/api/asignaciones/<id>/` | 200 detalle; solo admin |
| Devolución | POST | `/api/asignaciones/<id>/devolver/` | 200 devuelta · 400 inválida · 403 técnico |
| Mis equipos | GET | `/api/mis-equipos/` | Asignaciones activas con `responsable=request.user` |
| Solicitudes | GET/POST | `/api/solicitudes/` | Alcance por rol y facultad; creación por facultad |
| Solicitud | GET/PATCH | `/api/solicitudes/<id>/` | Transiciones según rol y alcance |
| Mantenimiento | GET/POST | `/api/mantenimientos/` | 200 lista · 201 creado · 400 regla |
| Escáner | GET | `/api/escaner/<codigo>/` | 200 ficha · 404 no encontrado o fuera de alcance |
| Dashboard | GET | `/api/estadisticas/` | 200 métricas; filtro opcional `facultad` |
| Facultades | GET/POST | `/api/facultades/` | 200 lista acotada · 201 creada · 403 escritura no admin |
| Facultades | GET/PATCH/PUT | `/api/facultades/<id>/` | 200 detalle · 200 actualizada · 403 escritura no admin |
| Por facultad | GET | `/api/estadisticas/facultades/` | 200 totales por estado; solo admin |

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
| `listSolicitantes(params)` | Responsables para asignaciones | `GET /api/usuarios/?rol=SOLICITANTE` |
| `listTecnicos(params)` | Técnicos administrativos | `GET /api/tecnicos/` |
| `listFacultades(params)` | Catálogo dentro del alcance | `GET /api/facultades/` |
| `createFacultad(payload)` / `updateFacultad(id, payload)` | Alta, edición y desactivación | `POST /api/facultades/` · `PATCH /api/facultades/<id>/` |
| `equiposDisponibles()` | Equipos libres | `GET /api/equipos/disponibles/` |
| `listAsignaciones()` / `getAsignacion(id)` | Historial y detalle | `GET /api/asignaciones/` · `/api/asignaciones/<id>/` |
| `createAsignacion(payload)` / `devolverAsignacion(id, payload)` | Préstamo y devolución | `POST /api/asignaciones/` · `/api/asignaciones/<id>/devolver/` |
| `listMantenimientos()` / `getMantenimiento(id)` | Historial y detalle | `GET /api/mantenimientos/` · `/api/mantenimientos/<id>/` |
| `createMantenimiento(payload)` | Intervención + estado | `POST /api/mantenimientos/` |
| `getFichaEquipo(codigo)` | Equipo + historial | `GET /api/escaner/<codigo>/` |
| `stats({ facultad })` | Métricas acotadas; `facultad` es opcional | `GET /api/estadisticas/?facultad=<id>` |
| `statsFacultades()` | Totales administrativos por facultad y estado | `GET /api/estadisticas/facultades/` |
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
4. Compara filas de las tablas actuales de la aplicación (`facultades`,
   `usuarios`, `usuarios_facultades`, `intentos_login`, `equipos`,
   `asignaciones`, `mantenimientos` y `solicitudes_mantenimiento`), migraciones,
   cantidad de tablas, restricciones e índices.
5. Elimina la base temporal incluso si hay errores.

Evidencia histórica de la prueba local del **26/10/2026**, anterior a la
eliminación de áreas/empleados y al refactor de responsables. No describe el
esquema ni el verificador actuales:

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
