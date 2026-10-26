# Sistema de Control de Equipos Informáticos (TI)

Proyecto de la asignatura **Ingeniería de Software**. Esta primera etapa implementa el **frontend funcional** con datos de demostración persistentes, reglas de negocio básicas, sesión por roles y dependencias locales para que la exposición no dependa de internet.

> **Estado:** Fase 0 completada. El backend real (Django + PostgreSQL) corresponde a la Fase 1 del plan [`PLAN-MEJORAS.md`](PLAN-MEJORAS.md).

---

## 1. Qué incluye la Fase 0

- Login con redirección real a `equipos.html`, opción **Recordarme**, cierre de sesión y guardia de sesión en las pantallas protegidas.
- Inventario con alta, edición, ficha técnica, búsqueda, filtro por estado y persistencia local.
- Asignaciones con **fecha de devolución prevista**, validación de disponibilidad, devolución e historial.
- Mantenimiento que **actualiza el estado del equipo** al registrar la intervención.
- Escáner que consulta la ficha real del equipo, usa `BarcodeDetector` cuando el navegador lo permite y deja como alternativas el lector USB y el ingreso manual.
- Datos compartidos entre pantallas mediante `TI.data` (repositorio demo sobre `localStorage`).
- Fechas calculadas en horario local y escape de HTML para evitar XSS.
- Bootstrap 5, Bootstrap Icons, jQuery y DataTables servidos desde `Interfax/assets/vendor/` (funciona sin internet).

---

## 2. Cómo ejecutar la demo

No abrir los HTML con doble clic (`file://`): el almacenamiento y la cámara se comportan de forma inconsistente. Usar un servidor local.

```powershell
cd Interfax
python -m http.server 8000
```

Abrir: **http://localhost:8000**

También sirve la extensión **Live Server** de VS Code o cualquier servidor estático. La cámara requiere `localhost` o HTTPS.

### Credenciales de demostración

| Usuario | Contraseña | Rol |
|---|---|---|
| `admin` | `admin123` | Administrador |
| `tecnico` | `tec123` | Técnico |
| `psanchez` | `tec123` | Técnico |
| `rdiaz` | `tec123` | Técnico |

> Estas credenciales son solo para la maqueta. En la Fase 1 la autenticación y la autorización se implementan en Django.

---

## 3. Datos de demostración

Los datos se guardan en el navegador con la clave `ticontrol_demo_v1`. Esto permite que un equipo registrado en Inventario aparezca en Asignaciones y que una intervención cambie el estado del equipo.

Para **reiniciar la demo** antes de una exposición:

1. Abrir la consola del navegador (F12 → Console).
2. Ejecutar:

```js
TI.data.reset();
location.reload();
```

También se puede borrar el almacenamiento desde DevTools → Application → Local Storage. Los datos no se comparten entre navegadores, dispositivos o personas.

---

## 4. Pruebas

La lógica del repositorio demo se puede verificar sin navegador (requiere Node.js 18 o superior; no instala dependencias):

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

El checklist manual para la exposición está en [`Interfax/MANUAL-Frontend-TI.md`](Interfax/MANUAL-Frontend-TI.md).

---

## 5. Estructura

```text
EScam-UNP/
├── PLAN-MEJORAS.md              # Diagnóstico, arquitectura objetivo y hoja de ruta
├── README.md                    # Este archivo
├── DOCUMENTOS/                  # Requisitos, diagramas y documentos de la asignatura
└── Interfax/
    ├── index.html               # Login
    ├── equipos.html             # Inventario
    ├── asignaciones.html        # Asignaciones y devoluciones
    ├── mantenimiento.html       # Intervenciones técnicas
    ├── escaner.html             # Escáner mobile-first
    ├── MANUAL-Frontend-TI.md    # Manual de uso, decisiones y checklist
    ├── assets/
    │   ├── css/styles.css
    │   ├── js/
    │   │   ├── core/
    │   │   │   ├── guard.js     # Redirección temprana si no hay sesión
    │   │   │   ├── session.js   # Login demo, roles, logout, barra superior
    │   │   │   └── utils.js     # Fechas locales, escape HTML, alertas, badges
    │   │   ├── data/
    │   │   │   ├── mock-data.js # Datos iniciales de la demo
    │   │   │   └── demo-store.js # Repositorio demo + reglas de negocio
    │   │   ├── login.js
    │   │   ├── equipos.js
    │   │   ├── asignaciones.js
    │   │   ├── mantenimiento.js
    │   │   └── escaner.js
    │   └── vendor/              # Bootstrap, Icons, jQuery y DataTables locales
    └── tests/
        └── demo-store.test.cjs
```

---

## 6. Siguiente fase

La Fase 1 del plan crea el proyecto Django, el modelo de datos PostgreSQL, migraciones, admin, `seed_demo` y Docker Compose. La interfaz `TI.data` ya es asíncrona para sustituir el repositorio demo por llamadas `fetch()` a la API sin reescribir las pantallas.

Ver [`PLAN-MEJORAS.md`](PLAN-MEJORAS.md) para el alcance, las reglas SQL y la hoja de ruta completa.
