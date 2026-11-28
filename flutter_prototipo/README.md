# Control TI — Prototipo Flutter

Adelanto móvil/escritorio del Sistema de Control TI con el mismo tema oscuro
turquesa de la versión web (fondo `#0D1017`, acentos `#2DD4BF`/`#10B981`,
sidebar lateral, pills de estado).

## Pantallas incluidas

- **Login** — tarjeta centrada con resplandores, credenciales demo (chips
  `admin` / `tecnico` que rellenan el formulario).
- **Panel** — saludo, banner de equipos en reparación y tarjetas KPI
  (el técnico solo ve sus indicadores).
- **Equipos** — búsqueda, filtros por estado y ficha con historial +
  etiqueta Code128 simulada.
- **Asignaciones** (solo admin) — historial activa/devuelta.
- **Mantenimiento** — el admin ve todo; el técnico "Mis mantenimientos".
- **Escáner** — visor simulado con esquinas y láser animado, lectura
  simulada e ingreso manual.
- **Usuarios** (solo admin) — cuentas, roles y estados.

## Datos

Todo es **mock en memoria** (`lib/data/mock_data.dart`), espejo del
`seed_demo` web. No requiere internet ni backend; más adelante se conecta a
`/api/` con el paquete `http`.

## Requisitos

1. Flutter 3.50.1 o compatible con `material_ui` (SDK oficial; en Windows no
   usar `winget`). Agrega `flutter\bin` al `PATH`.
2. Las carpetas `android/`, `windows/` y `web/` ya están generadas y
   versionadas. No hace falta ejecutar `flutter create`.
3. Verificar y ejecutar:
   ```powershell
   cd flutter_prototipo
   flutter pub get
   flutter analyze
   flutter test
   flutter run -d windows    # requiere Visual Studio Desktop C++
   # Alternativa sin Visual Studio:
   flutter run -d edge
   ```
   O usa el acceso directo `iniciar-prototipo.bat`.

El bundle ID Android es `pe.edu.unp.ticontrol`; la app visible se llama
**Control TI**. El prototipo usa `material_ui`, el paquete oficial de widgets
Material de Flutter 3.47+.

> **Escáner:** el prototipo usa un visor simulado. En Android se puede usar
> `mobile_scanner`; en Windows ese paquete no soporta cámara, así que el plan
> contempla lector USB o ingreso manual. iOS no se genera desde Windows.

## Credenciales demo

| Usuario | Contraseña | Rol |
|---|---|---|
| admin | admin123 | Administrador |
| tecnico | tec123 | Técnico |
| psanchez | tec123 | Técnico |
| rdiaz | tec123 | Técnico |

## Estructura

```text
android/                  # applicationId pe.edu.unp.ticontrol
windows/                  # runner nativo, Control TI
web/                      # build web/PWA
lib/
├── main.dart                 # arranque de la app
├── theme.dart                # paleta y tema oscuro
├── models/models.dart        # Equipo, Mantenimiento, Asignacion, Usuario
├── data/mock_data.dart       # datos demo en memoria
├── widgets/widgets.dart      # pills, KPI, botón gradiente, avatar
└── screens/
    ├── login_screen.dart
    ├── home_shell.dart       # sidebar + barra superior
    ├── dashboard_screen.dart
    ├── equipos_screen.dart
    ├── equipo_detalle_screen.dart
    ├── asignaciones_screen.dart
    ├── mantenimiento_screen.dart
    ├── escaner_screen.dart
    └── usuarios_screen.dart
```
