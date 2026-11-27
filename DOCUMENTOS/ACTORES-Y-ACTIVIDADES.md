# Documentación de Actores y Actividades — Control TI (UNP)

> **Propósito:** Documentar los actores actuales del sistema, sus actividades y permisos reales implementados en el código, identificar los huecos operativos entre actividades e incorporar el nuevo actor recomendado para cerrar el ciclo de vida de los equipos informáticos.
>
> **Fuentes verificadas en el repositorio:**
> - `ticontrol/apps/usuarios/models.py` (`Usuario`, `Usuario.Rol`)
> - `ticontrol/apps/api/permissions.py` (`EsAdministrador`, `AdminParaEscritura`)
> - `ticontrol/apps/api/views.py` y `ticontrol/apps/api/serializers.py`
> - `ticontrol/apps/inventario/models.py` (`Area`, `Empleado`, `Equipo`)
> - `ticontrol/apps/asignaciones/models.py` (`Asignacion`)
> - `ticontrol/apps/mantenimiento/models.py` (`Mantenimiento`)
> - `DOCUMENTOS/CONTRATO-API.md` y `DOCUMENTOS/PLAN-ARQUITECTURA-WEB-FLUTTER.md`

---

## 1. Resumen de Actores del Sistema

Actualmente, el sistema autentica **2 actores activos** mediante el modelo `Usuario` (`ticontrol/apps/usuarios/models.py`) y contempla **1 entidad pasiva** (`Empleado` en `ticontrol/apps/inventario/models.py`) que participa en el dominio sin cuenta de acceso. Tras la revisión de actividades, se añade **1 nuevo actor** (**Solicitante / Empleado**) para eliminar el hueco operativo entre la asignación de un equipo y su mantenimiento.

| Actor | Tipo en el sistema | Estado | Rol / Modelo | Propósito principal |
|---|---|---|---|---|
| **Administrador** | Actor autenticado | Implementado | `Usuario.Rol.ADMIN` (o `is_superuser`) | Gobierno completo del inventario, asignaciones, catálogos, usuarios y supervisión de mantenimientos. |
| **Técnico** | Actor autenticado | Implementado | `Usuario.Rol.TECNICO` | Consulta de equipos, escaneo en campo y ejecución/registro de sus propios mantenimientos. |
| **Empleado** *(entidad actual)* | Actor pasivo (sin login) | Implementado solo como dato | `inventario.Empleado` | Receptor físico de equipos asignados; no inicia sesión ni interactúa con el sistema. |
| **Solicitante / Empleado** *(nuevo)* | Actor autenticado | **Añadido (Propuesta)** | `Usuario.Rol.SOLICITANTE` *(vinculado a `Empleado`)* | Consultar sus equipos asignados, reportar fallas/incidencias y solicitar soporte o devolución. |

---

## 2. Detalle de Actores Actuales y sus Actividades

### 2.1 Administrador (`ADMIN`)

Es el responsable de la gestión integral del parque informático y del control administrativo del sistema. Sus permisos están respaldados en el servidor por `EsAdministrador` y `AdminParaEscritura` (`ticontrol/apps/api/permissions.py`).

#### Actividades que realiza:
1. **Autenticación y sesión:**
   - Iniciar sesión (`POST /api/auth/login/`), consultar su perfil (`GET /api/auth/me/`) y cerrar sesión (`POST /api/auth/logout/`).
2. **Gestión de catálogos organizacionales:**
   - Listar y crear áreas académicas/administrativas (`GET/POST /api/areas/`).
   - Listar y crear empleados receptores (`GET/POST /api/empleados/`).
   - Listar técnicos activos para asignarlos a intervenciones (`GET /api/tecnicos/`).
3. **Gestión completa de equipos (`Equipo`):**
   - Listar inventario y ver ficha técnica (`GET /api/equipos/`, `GET /api/equipos/<codigo>/`).
   - Registrar nuevos equipos y editar existentes (`POST /api/equipos/`, `PATCH/PUT /api/equipos/<codigo>/`), incluyendo cambio de estado (`OPERATIVO`, `EN_REPARACION`, `DADO_DE_BAJA`).
   - Consultar equipos disponibles (`GET /api/equipos/disponibles/`: operativos sin asignación activa).
   - Imprimir etiquetas Code128 desde la interfaz web.
4. **Gestión de asignaciones y devoluciones (`Asignacion`):**
   - Consultar historial completo de asignaciones (`GET /api/asignaciones/`, `GET /api/asignaciones/<id>/`).
   - Asignar equipos operativos disponibles a empleados (`POST /api/asignaciones/`), registrando fecha de entrega y fecha de devolución prevista.
   - Registrar devoluciones (`POST /api/asignaciones/<id>/devolver/`).
5. **Supervisión y registro de mantenimientos (`Mantenimiento`):**
   - Ver todas las intervenciones del sistema (`GET /api/mantenimientos/`, `GET /api/mantenimientos/<id>/`).
   - Registrar mantenimientos asignando a cualquier técnico activo (`POST /api/mantenimientos/`), actualizando el estado del equipo de forma atómica.
6. **Escáner y consulta rápida:**
   - Escanear o ingresar códigos para ver la ficha completa del equipo, su asignación activa e historial (`GET /api/escaner/<codigo>/`).
7. **Tablero completo (Dashboard):**
   - Consultar indicadores globales (`GET /api/estadisticas/` con `alcance: "administrador"`): estado del inventario, asignaciones activas/vencidas/por vencer, tasa de devolución, top áreas, top técnicos, resumen de usuarios y actividad reciente combinada.
8. **Gestión de usuarios:**
   - Listar, crear y editar cuentas (`GET/POST /api/usuarios/`, `GET/PATCH /api/usuarios/<username>/`), asignar rol, activar/desactivar cuentas y restablecer contraseñas (el sistema impide desactivar la cuenta propia o dejar el sistema sin administradores activos).

---

### 2.2 Técnico (`TECNICO`)

Es el personal operativo encargado del soporte técnico y mantenimiento de los equipos. Su acceso está acotado por `AdminParaEscritura` (solo lectura en equipos), `EsAdministrador` (bloqueo `403` en asignaciones, catálogos y usuarios) y filtros por usuario en `views.py`.

#### Actividades que realiza:
1. **Autenticación y sesión:**
   - Iniciar sesión, consultar perfil y cerrar sesión.
2. **Consulta de equipos (solo lectura):**
   - Listar equipos (`GET /api/equipos/`) y consultar su detalle (`GET /api/equipos/<codigo>/`).
   - Imprimir etiquetas Code128.
   - *Restricción:* No puede crear, modificar ni dar de baja equipos directamente (`403`).
3. **Escáner en campo:**
   - Escanear códigos de barras con cámara, lector USB o ingreso manual para consultar la ficha del equipo (`GET /api/escaner/<codigo>/`), incluyendo su asignación activa e historial de mantenimientos.
4. **Registro y consulta de mantenimientos propios:**
   - Registrar intervenciones (`REVISION`, `REPARACION`, `LIMPIEZA`, `ACTUALIZACION`, `OTRO`) mediante `POST /api/mantenimientos/`. El backend fuerza automáticamente que `tecnico` sea el usuario autenticado.
   - La intervención actualiza de forma transaccional el estado del equipo (`OPERATIVO`, `EN_REPARACION`, `DADO_DE_BAJA`).
   - Consultar únicamente sus intervenciones (`GET /api/mantenimientos/`, `GET /api/mantenimientos/<id>/`).
5. **Tablero reducido:**
   - Consultar métricas generales de equipos y únicamente sus propios indicadores de mantenimiento (`GET /api/estadisticas/` con `alcance: "tecnico"`).

---

### 2.3 Matriz de Permisos Actual (Implementada)

| Actividad / Recurso | Administrador | Técnico |
|---|---|---|
| Autenticación (`/api/auth/*`) | ✅ | ✅ |
| Tablero de control (`/api/estadisticas/`) | Completo | Reducido (solo sus mantenimientos) |
| Equipos — Consultar e imprimir etiqueta | ✅ | ✅ |
| Equipos — Crear y editar | ✅ | ❌ (`403`) |
| Escáner (`/api/escaner/<codigo>/`) | ✅ | ✅ |
| Asignaciones y devoluciones | ✅ | ❌ (`403`, sección oculta) |
| Mantenimientos — Ver historial | Todos | Solo `registrado_por == usuario` |
| Mantenimientos — Registrar | Para cualquier técnico | Solo para sí mismo |
| Catálogos (`areas`, `empleados`, `tecnicos`) | ✅ | ❌ (`403`) |
| Usuarios (`/api/usuarios/`) | ✅ | ❌ (`403`) |

---

## 3. Análisis Crítico: ¿Están bien los actores y quedan huecos entre actividades?

La separación actual **Administrador vs. Técnico** es sólida para una primera versión operativa (controla quién modifica inventario/asignaciones y evita que un técnico altere registros ajenos). Sin embargo, al revisar el flujo completo de actividades en el código, **sí existen huecos importantes** entre actividades:

### Hueco 1: Desconexión entre el uso del equipo (Empleado) y el Mantenimiento (Técnico)
- **Qué ocurre hoy:** El `Empleado` recibe un equipo mediante `Asignacion`, pero no tiene acceso al sistema. Cuando un equipo falla, no existe ninguna actividad dentro del sistema para **reportar la incidencia o solicitar mantenimiento**. El reporte ocurre por fuera (llamada, correo, presencial).
- **Impacto:** No queda trazabilidad de quién reportó la falla, cuándo ocurrió ni cuánto tiempo tardó TI en atenderla.

### Hueco 2: Mantenimientos asignados por el Administrador invisibles para el Técnico
- **Qué ocurre hoy:** En `ticontrol/apps/api/views.py` (`mantenimientos_api`, `mantenimiento_detalle_api` y `estadisticas_api`), el filtro para el técnico es `registrado_por=request.user` en lugar de `Q(tecnico=request.user) | Q(registrado_por=request.user)`.
- **Impacto:** Si el Administrador registra una orden o intervención asignándola a un Técnico, ese Técnico **no la ve** en su lista ni en su tablero. *(Ya identificado como pendiente en `DOCUMENTOS/CONTRATO-API.md`).*

### Hueco 3: Baja de equipos ejecutada indirectamente por el Técnico sin aprobación
- **Qué ocurre hoy:** Un Técnico tiene bloqueada la edición de equipos (`403` en `PATCH /api/equipos/<codigo>/`), pero en `MantenimientoSerializer` puede registrar un mantenimiento con `resultado = DADO_DE_BAJA`, lo cual cambia `equipo.estado = DADO_DE_BAJA` y bloquea futuras intervenciones sobre ese equipo.
- **Impacto:** Un rol operativo puede dar de baja un activo patrimonial sin confirmación ni visto bueno del Administrador.

### Hueco 4: Ausencia de un rol de consulta global / auditoría (Control Patrimonial)
- **Qué ocurre hoy:** Solo el Administrador puede ver asignaciones, áreas, empleados y estadísticas globales. Si un jefe de área, decano o auditor necesita revisar qué equipos tiene su área o verificar devoluciones vencidas, habría que darle permisos de `Administrador` (riesgo de seguridad por exceso de privilegios).

### Hueco 5: Gestión incompleta de catálogos desde la API
- **Qué ocurre hoy:** En `areas_api` y `empleados_api` solo existen métodos `GET` y `POST`. No hay endpoints `PATCH`/`PUT` para editar o desactivar áreas y empleados desde la interfaz web/móvil (solo desde el Admin de Django).

---

## 4. Nuevo Actor Añadido: `Solicitante / Empleado`

### 4.1 ¿Por qué se debe añadir este actor?

El modelo `Empleado` ya existe en la base de datos (`ticontrol/apps/inventario/models.py`) y es parte obligatoria de toda `Asignacion`, pero hoy es un **actor mudo**. Al añadir al **Solicitante / Empleado** como actor autenticado:

1. **Cierra el hueco principal del ciclo de vida del equipo:** Conecta la etapa de *Asignación/Uso* con la etapa de *Mantenimiento*. El usuario final puede reportar una falla directamente desde el sistema (o escaneando la etiqueta de su equipo) sin depender de canales informales.
2. **Aumenta la transparencia y control patrimonial:** Cada empleado puede consultar en todo momento qué equipos tiene bajo su responsabilidad y su fecha de devolución prevista, reduciendo pérdidas y retrasos en devoluciones.
3. **Genera métricas reales de demanda y SLA:** Permite medir cuántas solicitudes llegan por área, qué equipos fallan más y el tiempo entre el reporte del empleado y la intervención del técnico.
4. **Respeta el principio de mínimo privilegio:** No ve el inventario completo de la universidad ni los mantenimientos de otros empleados; únicamente interactúa con **sus propios equipos asignados** y **sus propias solicitudes**.

> **Nota complementaria sobre Auditoría:** Si además la universidad requiere que Control Patrimonial o Jefaturas de Área revisen reportes globales sin permisos de escritura, se recomienda considerar en una fase posterior un perfil adicional de solo lectura (`AUDITOR`), manteniendo al **Solicitante / Empleado** como prioridad operativa porque cierra un hueco funcional directo entre actividades.

---

### 4.2 Actividades del nuevo actor (`Solicitante / Empleado`)

| Categoría | Actividad | Alcance / Regla de negocio |
|---|---|---|
| **Autenticación** | Iniciar y cerrar sesión | Acceso a su vista simplificada (web o móvil). |
| **Mis Equipos** | Consultar equipos asignados actualmente | Solo lectura de las asignaciones activas donde `asignacion.empleado == usuario.empleado`, mostrando código, serie, fecha de entrega y fecha de devolución prevista. |
| **Escáner** | Escanear etiqueta de su equipo | Puede escanear el código Code128 para abrir rápidamente el formulario de reporte de falla sobre ese equipo. |
| **Incidencias / Soporte** | Reportar falla o solicitar mantenimiento | Crea una solicitud de soporte vinculada a un equipo que tenga asignado (o de su área), indicando descripción del problema y prioridad. |
| **Seguimiento** | Consultar estado de sus solicitudes | Ve si su solicitud está *Pendiente*, *En atención (técnico asignado)* o *Resuelta*. |
| **Devoluciones** | Solicitar devolución anticipada / renovación | Notifica al Administrador que desea devolver un equipo o extender la fecha prevista. |

---

### 4.3 Flujo integrado de actividades (con el nuevo actor)

```mermaid
flowchart LR
    ADM["Administrador"] -->|"1. Registra Equipo, Área y Empleado"| INV["Inventario / Catálogos"]
    ADM -->|"2. Asigna Equipo Operativo"| ASG["Asignación Activa"]
    ASG -->|"Equipo bajo custodia"| EMP["Solicitante / Empleado (NUEVO)"]
    EMP -->|"3. Reporta falla / Solicita soporte"| SOL["Solicitud de Mantenimiento"]
    SOL -->|"4. Administrador asigna o Técnico atiende"| TEC["Técnico"]
    TEC -->|"5. Registra Mantenimiento y actualiza estado"| EST["Estado del Equipo"]
    EST -->|"Operativo / En reparación"| ADM
    EMP -->|"6. Entrega equipo para devolución"| ADM
    ADM -->|"7. Registra devolución o Baja definitiva"| HIST["Historial y Auditoría"]
```

---

## 5. Matriz de Actores y Actividades Actualizada (Objetivo)

| Actividad | Administrador | Técnico | Solicitante / Empleado *(Nuevo)* |
|---|---|---|---|
| Gestionar usuarios y roles | ✅ | ❌ | ❌ |
| Gestionar áreas y empleados | ✅ | ❌ | ❌ |
| Crear / editar / dar de baja equipos | ✅ | ❌ | ❌ *(requiere aprobación de Admin en bajas)* |
| Consultar inventario completo | ✅ | ✅ | ❌ (solo sus equipos asignados) |
| Imprimir etiquetas Code128 | ✅ | ✅ | ❌ |
| Escanear código de equipo | ✅ | ✅ | ✅ (para reportar falla en su equipo) |
| Crear asignaciones y registrar devoluciones | ✅ | ❌ | ❌ (puede solicitar devolución) |
| Reportar falla / crear solicitud de soporte | ✅ | ❌ | ✅ (sobre sus equipos asignados) |
| Ver mantenimientos | Todos | Propios y asignados (`tecnico == usuario` o `registrado_por == usuario`) | Solo estado de sus solicitudes |
| Registrar mantenimiento técnico | ✅ (asigna técnico) | ✅ (para sí mismo) | ❌ |
| Ver tablero de estadísticas | Global completo | Propio (sus mantenimientos) | Resumen personal (equipos a cargo y solicitudes) |

---

## 6. Impacto técnico recomendado para implementar las mejoras

Si se decide llevar este diseño a código en una siguiente fase:

1. **Corregir el hueco de visibilidad del Técnico (prioridad alta, cambio mínimo):**
   - En `ticontrol/apps/api/views.py` (`mantenimientos_api`, `mantenimiento_detalle_api`, `estadisticas_api`), cambiar el filtro de `registrado_por=request.user` a `Q(tecnico=request.user) | Q(registrado_por=request.user)`.
2. **Restringir baja directa desde mantenimiento (recomendado):**
   - Evaluar que solo el `Administrador` pueda confirmar el resultado `DADO_DE_BAJA` (o que el `Técnico` proponga baja dejando el equipo en `EN_REPARACION` hasta aprobación).
3. **Incorporar el actor `Solicitante / Empleado`:**
   - Añadir `SOLICITANTE = "SOLICITANTE", "Solicitante"` en `Usuario.Rol` (`ticontrol/apps/usuarios/models.py`).
   - Vincular `Usuario` con `Empleado` mediante un `OneToOneField` opcional (`empleado`, `null=True, blank=True`).
   - Crear el modelo `SolicitudMantenimiento` (equipo, solicitante/empleado, descripción, estado: `PENDIENTE`, `EN_PROCESO`, `RESUELTA`, `CANCELADA`, técnico asignado opcional y vínculo al `Mantenimiento` resultante).
   - Añadir permisos específicos (`EsSolicitante` / filtro por `empleado`) y vistas dedicadas en `panel.html` y `flutter_prototipo/`.
