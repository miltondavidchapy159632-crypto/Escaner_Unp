# Sistema de Control de Equipos Informáticos (TI)

Proyecto de la asignatura **Ingeniería de Software**. Las fases 0 y 1 están
completadas: el frontend funcional con datos de demostración y el backend
Django + PostgreSQL con modelos, migraciones, admin y datos semilla.

> **Estado:** Fase 0 y Fase 1 completadas. La Fase 2 conecta el frontend con
> la API real. Ver [`PLAN-MEJORAS.md`](PLAN-MEJORAS.md).
>
> El frontend de `Interfax/` y el backend de `ticontrol/` todavía usan
> almacenes distintos: `localStorage` y PostgreSQL. La integración se hará en
> la Fase 2; mientras tanto, ambos se pueden demostrar por separado.

---

## 1. Qué incluye el proyecto

### Fase 0 — frontend funcional

- Login con redirección real a `equipos.html`, opción **Recordarme**, cierre
  de sesión y guardia de sesión en las pantallas protegidas.
- Inventario con alta, edición, ficha técnica, búsqueda, filtro por estado y
  persistencia local.
- Asignaciones con **fecha de devolución prevista**, validación de
  disponibilidad, devolución e historial.
- Mantenimiento que **actualiza el estado del equipo** al registrar la
  intervención.
- Escáner que consulta la ficha real del equipo, usa `BarcodeDetector` cuando
  el navegador lo permite y deja como alternativas el lector USB y el ingreso
  manual.
- Datos compartidos entre pantallas mediante `TI.data` (repositorio demo sobre
  `localStorage`).
- Fechas calculadas en horario local y escape de HTML para evitar XSS.
- Bootstrap 5, Bootstrap Icons, jQuery y DataTables servidos localmente desde
  `Interfax/assets/vendor/` (funciona sin internet).

### Fase 1 — backend Django + PostgreSQL

- PostgreSQL 16 en Docker Compose con volumen persistente y healthcheck.
- Usuario personalizado `Usuario` con roles `ADMIN` y `TECNICO`.
- Modelos `Area`, `Empleado`, `Equipo`, `Asignacion` y `Mantenimiento`.
- Migraciones de Django como fuente de verdad del esquema.
- Admin de Django con búsqueda, filtros y autocompletado.
- Comando `seed_demo` idempotente y opción `--reset`.
- Restricciones SQL: código de equipo único y en mayúsculas, serie única
  cuando no está vacía y **una sola asignación activa por equipo** mediante
  índice único parcial.
- Exportación reproducible de `database/schema.sql`, `database/seed.sql` y
  consultas de ejemplo en `database/queries.sql`.
- 20 pruebas de backend y verificación de persistencia tras reiniciar el
  contenedor de PostgreSQL.

---

## 2. Ejecutar el frontend demo

No abrir los HTML con doble clic (`file://`): el almacenamiento y la cámara se
comportan de forma inconsistente. Usar un servidor local.

```powershell
cd Interfax
python -m http.server 8000
```

Abrir: **http://localhost:8000**

También sirve la extensión **Live Server** de VS Code o cualquier servidor
estático. La cámara requiere `localhost` o HTTPS.

### Credenciales de la demo frontend

| Usuario | Contraseña | Rol |
|---|---|---|
| `admin` | `admin123` | Administrador |
| `tecnico` | `tec123` | Técnico |
| `psanchez` | `tec123` | Técnico |
| `rdiaz` | `tec123` | Técnico |

> Si el backend está usando el puerto 8000, ejecutar el frontend en otro
> puerto, por ejemplo `python -m http.server 8001`, y abrir
> **http://localhost:8001**.

---

## 3. Ejecutar el backend Django + PostgreSQL

Requisitos: Docker Desktop con Docker Compose. El backend está en `ticontrol/`;
el detalle completo está en [`ticontrol/README.md`](ticontrol/README.md).

```powershell
cd ticontrol
Copy-Item .env.example .env
# Editar .env y cambiar DJANGO_SECRET_KEY
docker compose up -d db
docker compose run --rm web python manage.py migrate
docker compose run --rm web python manage.py seed_demo
docker compose up -d web
```

Abrir:

- Admin: **http://localhost:8000/admin/**
- Health check: **http://localhost:8000/health/**

### Credenciales del backend

| Usuario | Contraseña | Rol | Acceso al admin |
|---|---|---|---|
| `admin` | `admin123` | Administrador | Sí, superusuario |
| `tecnico` | `tec123` | Técnico | No |
| `psanchez` | `tec123` | Técnico | No |
| `rdiaz` | `tec123` | Técnico | No |

Las credenciales son sintéticas y solo para la demostración académica.

### Si se ejecutan frontend y backend a la vez

Ambos usan el puerto 8000 por defecto. Cambiar en `ticontrol/.env`:

```env
DJANGO_PORT=8001
```

y usar **http://localhost:8001/admin/**. PostgreSQL usa 5432; se puede cambiar
con `POSTGRES_PORT` si hay otra instancia local.

### Comandos frecuentes

```powershell
cd ticontrol

# Cargar o actualizar datos demo
docker compose run --rm web python manage.py seed_demo

# Reiniciar la demo (borra datos de las apps y usuarios demo)
docker compose run --rm web python manage.py seed_demo --reset

# Pruebas del backend
docker compose run --rm web python manage.py test

# Consola SQL
docker compose exec db psql -U ticontrol -d ticontrol

# Regenerar schema.sql y seed.sql
python scripts/export_sql.py
```

`seed_demo` es idempotente; `--reset` elimina todos los datos de las tablas de
la aplicación. `docker compose down -v` también borra el volumen de
PostgreSQL y es una operación destructiva.

---

## 4. Datos de demostración del frontend

Los datos del frontend se guardan en el navegador con la clave
`ticontrol_demo_v1`. Esto permite que un equipo registrado en Inventario
aparezca en Asignaciones y que una intervención cambie el estado del equipo.

Para **reiniciar la demo frontend** antes de una exposición:

1. Abrir la consola del navegador (F12 → Console).
2. Ejecutar:

```js
TI.data.reset();
location.reload();
```

También se puede borrar el almacenamiento desde DevTools → Application →
Local Storage. Los datos no se comparten entre navegadores, dispositivos o
personas. El backend usa PostgreSQL y se reinicia con `seed_demo --reset`.

---

## 5. Pruebas

### Frontend

La lógica del repositorio demo se puede verificar sin navegador (requiere
Node.js 18 o superior; no instala dependencias):

```powershell
node Interfax/tests/demo-store.test.cjs
```

La prueba valida, entre otras cosas:

- equipos disponibles y asignación activa;
- bloqueo de doble asignación;
- fechas de devolución coherentes;
- actualización del estado por mantenimiento;
- bloqueo de baja con asignación activa;
- código de equipo duplicado;
- escape de HTML y formato local de fechas;
- reinicio de los datos demo.

El checklist manual para la exposición está en
[`Interfax/MANUAL-Frontend-TI.md`](Interfax/MANUAL-Frontend-TI.md).

### Backend

```powershell
cd ticontrol
docker compose run --rm web python manage.py test
```

Las 20 pruebas cubren modelos, restricciones SQL, seed idempotente, health
check y las pantallas principales del admin. La verificación de persistencia
se hace reiniciando solo la base:

```powershell
docker compose restart db
docker compose exec db psql -U ticontrol -d ticontrol -c "SELECT COUNT(*) FROM equipos;"
```

---

## 6. Estructura

```text
EScam-UNP/
├── PLAN-MEJORAS.md              # Diagnóstico, arquitectura objetivo y hoja de ruta
├── README.md                    # Este archivo
├── DOCUMENTOS/                  # Requisitos, diagramas y documentos de la asignatura
├── Interfax/                    # Frontend demo de la Fase 0
│   ├── index.html               # Login
│   ├── equipos.html             # Inventario
│   ├── asignaciones.html        # Asignaciones y devoluciones
│   ├── mantenimiento.html       # Intervenciones técnicas
│   ├── escaner.html             # Escáner mobile-first
│   ├── MANUAL-Frontend-TI.md    # Manual de uso, decisiones y checklist
│   ├── assets/
│   │   ├── css/styles.css
│   │   ├── js/
│   │   │   ├── core/            # Guardia, sesión, utilidades
│   │   │   ├── data/            # mock-data.js y demo-store.js
│   │   │   ├── login.js
│   │   │   ├── equipos.js
│   │   │   ├── asignaciones.js
│   │   │   ├── mantenimiento.js
│   │   │   └── escaner.js
│   │   └── vendor/              # Bootstrap, Icons, jQuery y DataTables locales
│   └── tests/
│       └── demo-store.test.cjs
└── ticontrol/                   # Backend de la Fase 1
    ├── manage.py
    ├── config/                  # settings, urls, health, WSGI/ASGI
    ├── apps/
    │   ├── core/                # Timestamps, seed_demo y tests de integración
    │   ├── usuarios/            # Usuario personalizado y admin
    │   ├── inventario/          # Area, Empleado, Equipo
    │   ├── asignaciones/        # Asignacion y restricciones
    │   └── mantenimiento/       # Mantenimiento y validaciones
    ├── database/
    │   ├── schema.sql           # DDL PostgreSQL exportado
    │   ├── seed.sql             # Datos demo exportados
    │   ├── queries.sql          # Consultas de reporte
    │   └── README.md
    ├── scripts/export_sql.py    # Regenera los SQL desde Docker
    ├── compose.yaml             # PostgreSQL + Django
    ├── Dockerfile
    ├── requirements.txt
    ├── .env.example
    └── README.md
```

---

## 7. Siguiente fase

La Fase 2 agrega Django REST Framework, autenticación por sesión, CSRF,
serializers, permisos, endpoints y la sustitución progresiva de `TI.data` por
llamadas `fetch()` al backend. La interfaz `TI.data` ya es asíncrona para
facilitar esa migración sin reescribir las pantallas.

Ver [`PLAN-MEJORAS.md`](PLAN-MEJORAS.md) para el alcance, las reglas SQL y la
hoja de ruta completa.
