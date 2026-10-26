# Manual de Funcionamiento y Guía de Interfaz Visual (Frontend)
## Sistema de Control de Equipos Informáticos TI

| Campo | Detalle |
|---|---|
| **Proyecto** | Sistema de Control de Equipos Informáticos (TI) |
| **Asignatura** | Ingeniería de Software |
| **Módulo** | Diseño de Interfaz de Usuario (Frontend) |
| **Stack frontend** | HTML5 semántico · CSS3 · JavaScript (Vanilla JS) · Bootstrap 5.3.3 · Bootstrap Icons 1.11.3 · jQuery 3.7.1 · DataTables 2.1.8 (copias locales) |
| **Backend previsto** | Python + Django (API REST/sesiones) · PostgreSQL · Despliegue en Render (PaaS) |
| **Archivos entregados** | `index.html`, `equipos.html`, `asignaciones.html`, `mantenimiento.html`, `escaner.html`, `assets/css/styles.css`, `assets/js/{login, equipos, asignaciones, mantenimiento, escaner}.js`, `assets/js/core/*`, `assets/js/data/*`, `assets/vendor/*`, `tests/demo-store.test.cjs` |
| **Versión del manual** | 1.1 — Octubre 2026 (actualización Fase 0) |

---

## 1. Resumen Ejecutivo

El presente manual documenta el **frontend funcional** del Sistema de Control de Equipos Informáticos (TI): cinco pantallas que comparten una capa de datos de demostración (`TI.data`) persistida en `localStorage`, una sesión por roles (`TI.auth`) y utilidades comunes (`TI.utils`). La interfaz es asíncrona para que, al conectar Django, solo se sustituya la implementación de `TI.data` por peticiones `fetch()` a la API, sin rediseñar las pantallas.

**Alcance cubierto en la Fase 0:** login con redirección, *Recordarme*, guardia de sesión y cierre de sesión; inventario con CRUD y ficha; asignaciones con devolución prevista, validación de disponibilidad y devolución; mantenimiento que actualiza el estado del equipo; escáner con consulta real a la ficha, `BarcodeDetector` cuando está disponible y alternativas por lector USB/ingreso manual; dependencias locales para funcionar sin internet.

**Fuera de alcance (Fase 1 en adelante):** autenticación y autorización reales en Django, persistencia en PostgreSQL, auditoría completa, despliegue y pruebas de integración/end-to-end. La sesión y los datos de esta etapa son de demostración y no constituyen seguridad de producción.

---

## 2. Arquitectura Visual y Decisiones de Diseño

### 2.1 Stack utilizado

- **HTML5 estructurado y semántico:** etiquetas `header`, `main`, `section`, `nav`, `aside`; formularios con `label` asociados y validación nativa (`required`, `minlength`, `type="date"`).
- **CSS3 personalizado (`assets/css/styles.css`):** variables `:root` (`--ti-sidebar-width`, `--ti-primary`), estilos del login, layout con sidebar, tarjetas de métricas, visor del escáner y animación del láser. Bootstrap resuelve el responsive; el CSS propio solo personaliza.
- **Bootstrap 5.3.3 (local):** sistema de rejilla, cards, modales, offcanvas, alertas, badges y utilidades responsive. Las copias están en `assets/vendor/bootstrap/`; la demo no necesita internet.
- **Bootstrap Icons 1.11.3 (local):** iconografía en navegación, botones y tarjetas, con sus fuentes en `assets/vendor/bootstrap-icons/fonts/`.
- **jQuery 3.7.1 (local):** dependencia requerida por DataTables, cargada antes de sus scripts en las tres pantallas con tabla.
- **DataTables 2.1.8 (local) + integración Bootstrap 5:** búsqueda instantánea, ordenamiento por columna, paginación e información de registros en español en las tablas de Equipos, Asignaciones y Mantenimiento.
- **JavaScript Vanilla (sin frameworks):** módulos compartidos `core/utils.js`, `core/session.js`, `core/guard.js`, `data/mock-data.js` y `data/demo-store.js`; validación de formularios, render seguro de tablas, reglas de negocio demo y control de cámara con `getUserMedia` + `BarcodeDetector`.

### 2.2 Flujo de datos (arquitectura cliente-servidor)

```text
Navegador (HTML/CSS/JS + Bootstrap)
   │  HTTPS · fetch() JSON · cookie de sesión
   ▼
Django (valida sesión, permisos y reglas de negocio)
   │  ORM / SQL parametrizado
   ▼
PostgreSQL (usuarios, equipos, empleados, asignaciones, mantenimientos)
```

Reglas que el frontend **anticipa** pero el backend **debe hacer cumplir**: código de equipo único, prohibición de doble asignación (transacción + bloqueo de fila), guardado atómico de intervención + cambio de estado, y verificación de permisos en cada operación (ocultar un botón jamás sustituye la autorización en el servidor).

### 2.3 Diseño adaptativo

- **PC / escritorio (≥992 px):** sidebar lateral fijo de 250 px (`aside.app-sidebar`) + barra superior con ficha de usuario y rol. Patrón clásico *Admin Dashboard*.
- **Tablet / móvil (<992 px):** el sidebar se oculta y se abre como **menú Offcanvas** con botón hamburguesa en la barra superior; las tablas viajan dentro de `.table-responsive` (desplazamiento horizontal); el Login y el Escáner usan contenedores centrados de ancho máximo (430 px y 640 px).
- **Login (`index.html`)** no lleva sidebar: es la convención estándar antes de autenticarse.

---

## 3. Detalle Pantalla por Pantalla

### 3.1 Inicio de Sesión — `index.html` / `assets/js/login.js`

**Objetivo.** Puerta de acceso al sistema: autentica al usuario, aplica validación inmediata y deriva el rol (`administrador` / `tecnico`), que el resto de pantallas usa para mostrar u ocultar acciones.

**Componentes clave.**

- Card centrada con logo, campos *Usuario* y *Contraseña* (con iconos), botón mostrar/ocultar contraseña (`#togglePassword`), casilla *Recordarme* funcional, texto informativo de recuperación (no disponible en la demo) y alerta de error/éxito (`#loginAlert`). Los mensajes de validación están dentro del `input-group` con `has-validation`, por lo que se muestran correctamente.
- Botón con *spinner* durante la verificación simulada (~550 ms). Al autenticar, guarda la sesión y redirige a `equipos.html`; el botón permanece deshabilitado durante la transición.

**Lógica JavaScript y API preparada.**

- Validación con `form.checkValidity()` + clase Bootstrap `was-validated` (usuario ≥3 caracteres, clave ≥4).
- `TI.auth.login()` compara contra los usuarios demo de `mock-data.js` (`admin/admin123`, `tecnico/tec123`, `psanchez/tec123`, `rdiaz/tec123`). `TI.auth.save(user, remember)` guarda en `sessionStorage` o, si se marca *Recordarme*, en `localStorage`. Al conectar Django se reemplaza por:

```js
fetch('/api/auth/login/', {
  method: 'POST',
  headers: { 'Content-Type': 'application/json', 'X-CSRFToken': getCookie('csrftoken') },
  credentials: 'same-origin', // reenvía la cookie de sesión HttpOnly + Secure
  body: JSON.stringify({ username, password })
});
// 200 → sesión de Django y redirección a equipos.html
// 401 → credenciales inválidas · 403 → sin permiso · fallo de red → aviso sin redirigir
```

- Las pantallas protegidas cargan `assets/js/core/guard.js` en el `<head>`: si no hay sesión válida, redirigen a `index.html` antes de pintar el contenido. El enlace *Cerrar sesión* (`data-logout`) limpia ambos almacenamientos y vuelve al login.

> **[INSERTAR CAPTURA DE PANTALLA AQUÍ — 3.1]**
> *Vista del Login centrado sobre fondo degradado, con los campos de usuario y contraseña, el botón “Ingresar” y el recuadro de credenciales demo (`admin / admin123`).*

---

### 3.2 Gestión de Inventario — `equipos.html` / `assets/js/equipos.js`

**Objetivo.** Dashboard del parque informático: consultar el inventario, registrar equipos nuevos, editarlos y ver su ficha técnica.

**Componentes clave.**

- **4 tarjetas de métricas** calculadas en vivo: Total, Operativos, En reparación y Dados de baja.
- **Tabla DataTables** (`#tablaEquipos`): columnas Código, Tipo, Marca, Modelo, Serie, Adquisición, Estado (badge de color) y Acciones (ver ficha / editar). Incluye buscador, ordenamiento, paginación en español y **filtro por estado**.
- **Modal de registro/edición** con los campos exigidos: código, tipo (Laptop, Desktop, Monitor, Impresora, Proyector, Otro), marca, modelo, serie, fecha de adquisición, estado, **ubicación** y **observaciones**. En edición, el código se bloquea por ser único.
- **Modal de ficha detalle** con los datos del equipo, la asignación activa (responsable, entrega y devolución prevista) y el historial de mantenimiento.

**Lógica JavaScript y API preparada.**

- 8 equipos de demostración (`TI-LAP-001`…); validación de **código único** antes de guardar; restricción por rol: el técnico no ve *Nuevo equipo* ni el botón editar.
- Los cambios se guardan en `TI.data` (localStorage) y se reflejan en las demás pantallas. Los errores de negocio se muestran dentro del modal.
- Endpoints previstos: `GET /api/equipos/` (listar), `POST /api/equipos/` (crear, 201/400/403), `PUT /api/equipos/<codigo>/` (editar), `GET /api/equipos/<codigo>/` (ficha con responsable e historial).

> **[INSERTAR CAPTURA DE PANTALLA AQUÍ — 3.2a]**
> *Vista general del inventario: tarjetas de métricas, filtro por estado y tabla DataTables con badges de estado y botones de acción.*
>
> **[INSERTAR CAPTURA DE PANTALLA AQUÍ — 3.2b]**
> *Modal “Registrar nuevo equipo” con los campos código, tipo, marca, modelo, serie, fecha y estado.*

---

### 3.3 Asignaciones y Devoluciones — `asignaciones.html` / `assets/js/asignaciones.js`

**Objetivo.** Vincular cada equipo disponible con un empleado/docente responsable y registrar su devolución, conservando el historial completo (quién tuvo qué y cuándo).

**Componentes clave.**

- **4 tarjetas**: Disponibles, Asignados, Asignaciones activas y Devueltas (historial).
- **Tabla DataTables** con Equipo, Responsable, Entrega, **Devolución prevista**, Devolución, Estado (badge *Activa*/*Devuelta*) y Acciones (ver detalle / registrar devolución).
- **Modal de nueva asignación:** equipo (solo operativos sin asignación activa), responsable (5 empleados demo con cargo y área), fecha de entrega, devolución prevista y observaciones de entrega.
- **Modal de devolución:** fecha (validada ≥ fecha de entrega y ≤ hoy) y observaciones de devolución; al confirmar, el equipo vuelve a estar disponible si sigue operativo.
- **Modal de detalle** con la trazabilidad completa del préstamo, incluida la devolución prevista y las observaciones separadas de entrega y devolución.

**Lógica JavaScript y API preparada.**

- **Regla de negocio con doble barrera:** el select excluye equipos ocupados o no operativos y, al guardar, `TI.data.createAsignacion()` re-verifica estado, disponibilidad y fechas. También se impide devolver dos veces y devolver antes de la entrega.
- Endpoints previstos: `GET /api/asignaciones/`, `GET /api/empleados/`, `GET /api/equipos/?disponible=true`, `POST /api/asignaciones/`, `POST /api/asignaciones/<id>/devolver/`, con nota de transacción + bloqueo de fila en Django contra asignaciones simultáneas.

> **[INSERTAR CAPTURA DE PANTALLA AQUÍ — 3.3a]**
> *Tabla de asignaciones con badges Activa/Devuelta, filtro por estado y botón “Nueva asignación”.*
>
> **[INSERTAR CAPTURA DE PANTALLA AQUÍ — 3.3b]**
> *Modal “Nueva asignación” con los selects de equipo disponible y responsable más las fechas.*

---

### 3.4 Mantenimiento Técnico — `mantenimiento.html` / `assets/js/mantenimiento.js`

**Objetivo.** Registrar revisiones y reparaciones (fecha, técnico, descripción, resultado) y mantener el historial técnico de cada equipo.

**Componentes clave.**

- **4 tarjetas**: Intervenciones, Revisiones, Reparaciones y Resultado operativo.
- **Tabla DataTables** del historial: Fecha, Equipo, Técnico, Tipo, Descripción (truncada a 60 caracteres), Resultado (badge) y Acciones (ver detalle). **Doble filtro:** por tipo y por resultado.
- **Modal de registro** con equipo, fecha, tipo (Revisión, Reparación, Limpieza, Actualización, Otro), técnico responsable, descripción, observaciones y **resultado/estado final** (Operativo, En reparación, Dado de baja), con aviso de que actualiza el estado del equipo en el inventario.

**Lógica JavaScript y API preparada.**

- A diferencia de Equipos/Asignaciones, el **rol técnico sí puede registrar** (conforme al documento del proyecto).
- `TI.data.createMantenimiento()` guarda la intervención y cambia `EQUIPOS.estado` en la misma operación. Si se intenta dar de baja un equipo con asignación activa, la operación se rechaza. Los equipos dados de baja no aparecen para nuevas intervenciones.
- Endpoints previstos: `GET /api/mantenimientos/`, `GET /api/mantenimientos/?equipo=<codigo>`, `POST /api/mantenimientos/`; Django debe guardar la intervención y actualizar el estado del equipo **en la misma transacción** (caso de ejemplo `TI-LAP-001` del documento de comunicaciones).

> **[INSERTAR CAPTURA DE PANTALLA AQUÍ — 3.4]**
> *Modal “Registrar intervención técnica” y, al fondo, la tabla del historial con filtros por tipo y resultado.*

---

### 3.5 Módulo de Escáner Mobile-First — `escaner.html` / `assets/js/escaner.js`

**Objetivo.** Consulta rápida de un equipo desde el celular: apuntar al código de barras y obtener su ficha técnica al instante.

**Componentes clave.**

- Contenedor mobile-first (máx. 640 px) con el mismo sidebar/topbar en escritorio.
- **Visor de cámara**: recuadro negro con esquinas de enfoque, **línea láser animada** (CSS `@keyframes scan-sweep`), botones *Activar cámara* (usa `getUserMedia` con cámara trasera) y *Simular lectura* (demo de 1,2 s).
- **Ingreso manual** del código como alternativa cuando no hay lector USB ni cámara (exigencia del documento de comunicaciones; el lector USB funciona como teclado y cierra con *Enter*). El campo muestra una ayuda explícita para el lector USB.
- **Ficha técnica oculta** (`#fichaEquipo`, con `d-none` y `aria-live`): aparece solo tras un escaneo exitoso con código, tipo, marca/modelo, serie, adquisición, estado, ubicación, responsable activo e **historial de mantenimiento**; incluye accesos a *Ver en inventario*, *Registrar mantenimiento* y *Nuevo escaneo*. Los dos primeros enlaces llevan el código en la URL (`equipos.html?codigo=...`, `mantenimiento.html?equipo=...`) y la pantalla destino abre la ficha o el formulario correspondiente. Código inexistente → alerta “equipo no encontrado”.

**Lógica JavaScript y API preparada.**

- `getUserMedia({ video: { facingMode: 'environment' } })` con manejo de errores (sin HTTPS o sin permiso → aviso + alternativas); liberación de pistas con `beforeunload`.
- Decodificación real con `BarcodeDetector` cuando el navegador la soporta (Chrome/Edge compatibles); si no está disponible, la cámara se mantiene como vista previa y se informa que debe usarse el lector USB o el ingreso manual. La imagen se procesa en el dispositivo y **solo el código viaja al servidor** en la Fase 2 vía `GET /api/equipos/<codigo>/` (200 ficha / 404 no encontrado / 403 sin permiso).
- Códigos demo: `TI-LAP-001` (operativa y asignada), `TI-LAP-002` (en reparación), `TI-IMP-005` (dada de baja).

> **[INSERTAR CAPTURA DE PANTALLA AQUÍ — 3.5a]**
> *Visor de cámara con marco de enfoque y láser rojo barriendo (vista de celular).*
>
> **[INSERTAR CAPTURA DE PANTALLA AQUÍ — 3.5b]**
> *Ficha técnica desplegada tras el escaneo: datos del equipo, badge de estado, responsable e historial.*

---

## 4. Guía de Pruebas y Validación para la Exposición (Checklist en vivo)

Marcar cada punto frente al profesor. Tiempo estimado total: 10–12 minutos.

### 4.1 Login y sesión (2 min)

- [ ] Abrir **http://localhost:8000** (no `file://`): formulario centrado, responsive y sin errores de consola.
- [ ] Enviar vacío → aparecen mensajes de validación en ambos campos.
- [ ] Clic en el ojo → la contraseña se muestra/oculta.
- [ ] Ingresar `admin / admin123` → mensaje de bienvenida, redirección automática a `equipos.html` y ficha de usuario con rol *Administrador*.
- [ ] Ingresar credencial errónea → alerta “Usuario o contraseña incorrectos” sin redirigir.
- [ ] Cerrar sesión → vuelve al login. Intentar abrir `equipos.html` directamente → redirige al login.
- [ ] Probar *Recordarme*, cerrar la pestaña y reabrir el sistema → la sesión se conserva; sin *Recordarme*, no.

### 4.2 Equipos (2 min)

- [ ] Entrar como administrador: sidebar activo en *Equipos*, 4 métricas con valores coherentes (Total 8, Operativos 5, En reparación 2, Dados de baja 1).
- [ ] Escribir en el buscador DataTables y ordenar por una columna.
- [ ] Filtrar por estado “En reparación” → solo esos registros.
- [ ] Registrar un equipo nuevo con ubicación y observaciones → aparece en la tabla y sube el *Total*.
- [ ] Intentar repetir un código existente → el mensaje aparece **dentro del modal** y no se duplica.
- [ ] Abrir la ficha (ojo) de `TI-LAP-001` → muestra responsable, devolución prevista e historial.
- [ ] Entrar como técnico → no aparecen *Nuevo equipo* ni el botón editar.

### 4.3 Asignaciones (2 min)

- [ ] Abrir `asignaciones.html`: métricas (disponibles/asignados/activas/devueltas).
- [ ] Abrir *Nueva asignación* → el select solo ofrece equipos operativos sin asignación activa.
- [ ] Crear asignación con devolución prevista → la tabla la muestra como *Activa*, con la fecha prevista, y baja *Disponibles*.
- [ ] Intentar asignar el mismo equipo otra vez → ya no aparece en el select y el repositorio también lo bloquea.
- [ ] Registrar su devolución con fecha válida → pasa a *Devuelta* y el equipo se libera.
- [ ] Probar fecha de devolución anterior a la entrega o futura → el formulario/repositorio la rechaza.

### 4.4 Mantenimiento (2 min)

- [ ] Abrir `mantenimiento.html` e ingresar como `tecnico / tec123` → el botón *Registrar intervención* sigue visible (permiso del rol técnico).
- [ ] Filtrar por tipo *Reparación* y por resultado *Operativo*.
- [ ] Registrar intervención con resultado “En reparación” → alerta que confirma la actualización del estado.
- [ ] Volver a Inventario → el equipo muestra el nuevo estado “En reparación”; en el filtro de asignaciones ya no aparece como disponible.
- [ ] Abrir el detalle de una intervención → muestra estado anterior, estado final y usuario que registró.
- [ ] Intentar dar de baja un equipo con asignación activa → el sistema lo rechaza.

### 4.5 Escáner (2 min)

- [ ] Abrir `escaner.html` en vista móvil (DevTools o celular real).
- [ ] Pulsar *Simular lectura* → animación láser y aparece la **ficha técnica** de `TI-LAP-001` con responsable e historial.
- [ ] Buscar un código inexistente (ej. `TI-XXX-999`) → alerta de equipo no encontrado.
- [ ] Pulsar *Nuevo escaneo* → la ficha se oculta y el formulario se limpia.
- [ ] Escribir `TI-LAP-002` y pulsar *Enter* (simula lector USB) → ficha del equipo en reparación.
- [ ] (Si hay HTTPS/localhost y cámara) pulsar *Activar cámara* → vista previa real; si el navegador soporta `BarcodeDetector`, decodifica el código.
- [ ] Pulsar *Ver en inventario* → abre la ficha del equipo en Inventario; *Registrar mantenimiento* → abre el modal con el equipo preseleccionado.

### 4.6 Responsive y modo offline (1 min)

- [ ] Reducir a ancho de celular: el sidebar se convierte en menú hamburguesa/Offcanvas.
- [ ] Las tablas permiten desplazamiento horizontal sin romper el layout.
- [ ] Los modales ocupan casi todo el viewport móvil y son operables con el pulgar.
- [ ] Desconectar internet y recargar: estilos, iconos, tablas y datos demo siguen funcionando (librerías locales).

### 4.7 Persistencia de la demo (1 min)

- [ ] Registrar un equipo y navegar a Asignaciones/Mantenimiento → el dato se conserva.
- [ ] Recargar el navegador → los cambios siguen ahí (localStorage).
- [ ] En consola ejecutar `TI.data.reset()` y recargar → vuelven los 8 equipos y las 5 asignaciones iniciales.
- [ ] Confirmar que los datos no se comparten entre navegadores/dispositivos (es una demo local, no el backend).

---

## 5. Anexos

### Anexo A — Mapa de archivos

```text
Interfax/
├── index.html            # 3.1 Login
├── equipos.html          # 3.2 Inventario
├── asignaciones.html     # 3.3 Asignaciones
├── mantenimiento.html    # 3.4 Mantenimiento
├── escaner.html          # 3.5 Escáner
├── tests/
│   └── demo-store.test.cjs   # Pruebas del repositorio demo (Node, sin dependencias)
└── assets/
    ├── css/styles.css    # Variables, login, sidebar/offcanvas, stats, escáner
    ├── vendor/           # Bootstrap 5.3.3, Icons 1.11.3, jQuery 3.7.1, DataTables 2.1.8
    └── js/
        ├── core/
        │   ├── guard.js      # Redirección si no hay sesión
        │   ├── session.js    # Login demo, roles, logout, barra superior
        │   └── utils.js      # Fechas locales, escape HTML, alertas, badges
        ├── data/
        │   ├── mock-data.js  # Datos iniciales de la demo
        │   └── demo-store.js # Repositorio localStorage + reglas de negocio
        ├── login.js          # Validación y autenticación demo
        ├── equipos.js        # DataTable, CRUD, ficha, integración con TI.data
        ├── asignaciones.js   # Disponibilidad, devolución prevista, devolución
        ├── mantenimiento.js  # Historial y actualización de estado
        └── escaner.js        # Cámara/BarcodeDetector, lector USB, ficha
```

### Anexo B — Tabla de endpoints preparados para Django

| Pantalla | Método | Endpoint | Respuestas |
|---|---|---|---|
| Login | POST | `/api/auth/login/` | 200 sesión+rol · 401 inválidas · 403 sin permiso |
| Equipos | GET/POST | `/api/equipos/` | 200 lista · 201 creado · 400 duplicado/inválido |
| Equipos | GET/PUT | `/api/equipos/<codigo>/` | 200 ficha · 404 no existe |
| Asignaciones | GET | `/api/asignaciones/` · `/api/empleados/` · `/api/equipos/?disponible=true` | 200 listas |
| Asignaciones | POST | `/api/asignaciones/` · `/api/asignaciones/<id>/devolver/` | 201 · 400 ya asignado |
| Mantenimiento | GET/POST | `/api/mantenimientos/` (+ `?equipo=<codigo>`) | 200 · 201 (transacción con cambio de estado) |
| Escáner | GET | `/api/equipos/<codigo>/` | 200 ficha · 404 no encontrado |

### Anexo C — Cómo exportar este manual a PDF

1. **VS Code:** abrir este `.md` → vista previa (`Ctrl+Shift+V`) → clic derecho / “*Print*” → guardar como PDF.
2. **Con Pandoc:** `pandoc MANUAL-Frontend-TI.md -o MANUAL-Frontend-TI.pdf --pdf-engine=xelatex -V lang=es`.
3. **Online:** pegar el Markdown en HackMD/StackEdit/Notion y exportar a PDF.
4. Sustituir cada `[INSERTAR CAPTURA DE PANTALLA AQUÍ]` por la imagen correspondiente antes de la entrega final.

### Anexo D — Cómo servir y reiniciar la demo

```powershell
# Desde la raíz del proyecto
cd Interfax
python -m http.server 8000
# Abrir http://localhost:8000
```

- No usar `file://`: la sesión, localStorage y la cámara pueden fallar.
- Reiniciar los datos demo en la consola del navegador:

```js
TI.data.reset();
location.reload();
```

- La clave de almacenamiento es `ticontrol_demo_v1`.
- Las credenciales son de maqueta; la seguridad real se implementa en Django.

### Anexo E — Contrato de la capa de datos (`TI.data`)

La interfaz es asíncrona para sustituir el repositorio demo por `fetch()` sin reescribir las pantallas.

| Método | Uso |
|---|---|
| `listEquipos()` / `getEquipo(codigo)` | Inventario y ficha |
| `createEquipo(payload)` / `updateEquipo(codigo, payload)` | Alta y edición |
| `listEmpleados()` / `listTecnicos()` | Selects de responsables y técnicos |
| `equiposDisponibles()` | Equipos operativos sin asignación activa |
| `listAsignaciones()` / `getAsignacion(id)` | Historial y detalle |
| `createAsignacion(payload)` / `devolverAsignacion(id, payload)` | Préstamo y devolución |
| `listMantenimientos()` / `getMantenimiento(id)` | Historial y detalle |
| `createMantenimiento(payload)` | Intervención + cambio de estado |
| `getFichaEquipo(codigo)` | Equipo + asignación activa + historial |
| `stats()` | Métricas de las tres pantallas |
| `reset()` | Restaurar los datos iniciales de la demo |

Al implementar Django, cada método debe mapear a un endpoint y mantener las mismas reglas de negocio, pero validadas en el servidor.

---

*Fin del manual — Sistema de Control de Equipos Informáticos (TI), módulo Frontend.*
