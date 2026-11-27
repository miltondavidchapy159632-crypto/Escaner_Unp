# Plan de Arquitectura e Implementación: Web + App Flutter (Control TI — UNP)

> **Propósito:** Servir como especificación técnica ejecutable para humanos y agentes de IA. Define la arquitectura objetivo, las invariantes que no deben romperse y las fases para conectar la app Flutter (`flutter_prototipo/`) con el backend Django (`ticontrol/`), manteniendo intacta la aplicación web actual.
>
> **Estado (revisado 26/11/2026):** Fase 0 parcial y Fase 1 backend completada. El contrato de API está congelado en [`CONTRATO-API.md`](CONTRATO-API.md). Flutter SDK aún no está instalado en este entorno; la generación de carpetas de plataforma y `flutter analyze` siguen pendientes. El backend incorporó el perfil personal, el cambio de contraseña, JWT con rotación/blacklist y la regla de mantenimientos propios/asignados.

---

## 1. Estado actual del repositorio

| Componente | Ubicación | Stack / estado actual |
|---|---|---|
| **Backend + API** | `ticontrol/` | Django `5.2.18`, DRF `3.18.3`, PostgreSQL `16`, `drf-spectacular`, WhiteNoise, Gunicorn. |
| **Web Frontend** | `ticontrol/templates/` + `ticontrol/static/` | Django + Bootstrap + jQuery + DataTables 2.1.8 + JsBarcode + ZXing, 100 % local. |
| **Autenticación Web** | `ticontrol/apps/api/authentication.py` | `SessionAuthentication401` (cookie `HttpOnly` + CSRF). |
| **App Flutter** | `flutter_prototipo/` | Prototipo UI en `lib/`, datos simulados en `lib/data/mock_data.dart` y prueba inicial en `test/`. **No hay** carpetas `android/`, `windows/` ni `web/`; se generan con `flutter create`. |
| **Despliegue** | `render.yaml`, `ticontrol/compose.yaml` | Render en plan **free** (demo) y Docker Compose local. |
| **Pruebas** | `ticontrol/apps/api/tests.py`, `tests/e2e/`, `flutter_prototipo/test/` | **114 pruebas Django** + **8 E2E Playwright** + prueba inicial Flutter (26/11/2026). CI backend/E2E/Flutter; falta `flutter analyze` y la ejecución local de Flutter. |

### 1.1 Plataformas objetivo (decisión de Fase 0)

| Plataforma | Estado | Escáner | Notas |
|---|---|---|---|
| **Android** | Objetivo principal | Cámara con `mobile_scanner` | APK/AAB; permisos de cámara. |
| **Windows** | Objetivo de escritorio | Lector USB como teclado o entrada manual | `mobile_scanner` **no soporta Windows**; no prometer cámara nativa. |
| **Web / Chrome** | Secundario | Cámara opcional | Requiere HTTPS/localhost y puede necesitar CDN para ZXing; no es offline puro. |
| **iOS** | Futuro | Cámara | Requiere macOS/Xcode; no se genera en Windows. |

### 1.2 Decisiones de Fase 0

- **“Mis mantenimientos”:** incluye las intervenciones donde `tecnico == usuario` **o** `registrado_por == usuario`. **Implementado y probado:** listado, detalle y estadísticas usan el filtro combinado; un admin puede registrar para un técnico y un técnico no ve intervenciones ajenas.
- **Offline:** fuera de alcance de las fases 1–3. Si se requiere, será una fase aparte con base local, cola de sincronización y resolución de conflictos.
- **Render free:** solo demo. Producción requiere plan pago, base administrada, backups y almacenamiento de medios.
- **Bundle ID:** provisional; confirmar dominio institucional antes de publicar.
- **Escáner:** abstraer el servicio por plataforma; no acoplar la app a `mobile_scanner` en Windows.

---

## 2. Decisión de arquitectura: backend API-First + clientes desacoplados

Se adopta un **monolito modular API-First en Django + DRF** como única fuente de verdad, consumido por dos clientes independientes:

```text
+-------------------------------+       +-----------------------------------+
|      Cliente Web (actual)     |       |     Cliente App (Flutter)         |
|  panel.html + JS + DataTables |       |  Android / Windows / Web          |
|  Auth: Cookie Sesión + CSRF   |       |  Auth: JWT (Authorization Bearer) |
+---------------+---------------+       +-----------------+-----------------+
                |                                         |
                +--------------------+--------------------+
                                     | HTTPS / JSON
                                     v
                +-----------------------------------------+
                |       Django 5.2 + DRF (ticontrol/)     |
                |  - Permisos: EsAdministrador /          |
                |    AdminParaEscritura                   |
                |  - Reglas de negocio en serializers     |
                |  - Contrato OpenAPI (/api/schema/)      |
                +--------------------+--------------------+
                                     |
                                     v
                +-----------------------------------------+
                |             PostgreSQL 16               |
                +-----------------------------------------+
```

### Por qué NO reemplazar la web actual por Flutter Web

1. `panel.html` ya está terminado, probado con Playwright y funciona en intranet sin CDN externos.
2. La web maneja tablas densas (DataTables) e impresión directa de etiquetas Code128 vía CSS (`JsBarcode` + `@media print`), casos donde HTML/CSS es superior a Flutter Web.
3. Flutter aporta su mayor valor en **dispositivos móviles** para técnicos en campo (escaneo nativo, agilidad táctil y futura caché offline).

---

## 3. Invariantes y restricciones

1. **No romper la Web ni la autenticación por sesión:** `SessionAuthentication401` y CSRF deben seguir funcionando para `index.html` y `panel.html`.
2. **Autorización siempre en servidor:** nunca delegar seguridad solo a Flutter. Los permisos deben devolver `401` sin credenciales y `403` por rol insuficiente.
3. **Almacenamiento seguro en móvil:** prohibido guardar JWT o contraseñas en `SharedPreferences`; usar `flutter_secure_storage`.
4. **Cero regresiones:** toda la suite de Django (114 pruebas al 26/11/2026), la validación OpenAPI y las 8 E2E deben seguir pasando. No fijar el número como invariante rígida: usar “toda la suite actual”.
5. **Assets web offline:** no introducir dependencias CDN en `ticontrol/templates/`.
6. **Contrato único:** web y Flutter consumen el contrato documentado en [`CONTRATO-API.md`](CONTRATO-API.md). Un cambio incompatible exige actualizar ambos clientes y las pruebas.
7. **“Propios” no se decide en el cliente:** la regla de mantenimientos propios/asignados se aplica en el backend y se prueba.
8. **Escáner por plataforma:** no asumir que la cámara funciona en Windows; usar una abstracción y un fallback manual/USB.

---

## 4. Fase 0 — Decisiones, contrato y preparación

**Objetivo:** evitar construir JWT, modelos Flutter o pantallas sobre supuestos incorrectos.

### 4.1 Entregables

- [x] Plan corregido contra el repositorio real.
- [x] Contrato de API v0 en [`CONTRATO-API.md`](CONTRATO-API.md).
- [x] Matriz de plataformas y decisión de escáner.
- [x] Primera prueba Flutter de modelos (`flutter_prototipo/test/models_test.dart`).
- [x] Job de Flutter en CI (por ahora ejecuta `flutter test`).
- [ ] Instalar Flutter SDK en el entorno de desarrollo.
- [ ] Generar `android/`, `windows/` y `web/` con `flutter create`.
- [x] Confirmar la semántica de “mis mantenimientos” (`Q(tecnico) | Q(registrado_por)`).
- [ ] Confirmar el bundle ID definitivo.
- [ ] Dejar `flutter analyze` limpio y agregarlo al CI.

### 4.2 Preparación del proyecto Flutter

Con Flutter instalado:

```powershell
cd flutter_prototipo
flutter create . --platforms=android,windows,web
flutter pub get
flutter test
```

Reglas:
- No generar iOS en Windows; si iOS es requisito, usar un equipo macOS y un job de CI aparte.
- Revisar el diff de `flutter create` antes de confirmar: puede agregar `.gitignore`, `test/`, metadatos y archivos de plataforma.
- Confirmar `--org` y `applicationId`/bundle ID antes de publicar. Mientras tanto, no usar un identificador definitivo.
- Versionar las carpetas de plataforma necesarias; no versionar `build/`, `.dart_tool/` ni artefactos.
- Agregar al `.gitignore` las exclusiones de Flutter (`build/`, `.dart_tool/`, `.flutter-plugins*`, `*.iml`, etc.).

### 4.3 Contrato y modelo de datos

- Congelar el contrato v0 antes de escribir repositorios Flutter.
- Definir modelos tipados para `Equipo`, `Mantenimiento`, `Asignacion`, `Usuario` y `Estadisticas`.
- `Estadisticas` debe discriminar por `alcance` (`administrador`/`tecnico`) y tolerar campos ausentes.
- Definir el formato de errores y el manejo de `401/403/404/409`.
- Decidir paginación/filtros opt-in antes de que la app los use.

### 4.4 CI

El CI ya tiene tres jobs: backend, E2E y Flutter. El job de Flutter instala el SDK y ejecuta `flutter test`; `flutter analyze` se agregará cuando el proyecto tenga las carpetas de plataforma y esté sin warnings críticos.

### 4.5 Criterios de aceptación de Fase 0

- [x] Plan y contrato revisados y sin contradicciones con el código.
- [x] Decisiones de plataforma, escáner, offline y despliegue documentadas.
- [x] Existe al menos una prueba Flutter y un job de CI.
- [ ] `flutter create` ejecutado y carpetas de plataforma versionadas.
- [ ] `flutter pub get` y `flutter test` verdes en local y CI.
- [x] Semántica de mantenimientos confirmada e implementada.
- [ ] Bundle ID definitivo confirmado.
- [ ] `flutter analyze` sin errores/warnings críticos.

### 4.6 Estado de ejecución (revisado 26/11/2026)

- **Hecho:** plan corregido, contrato API, decisión de plataformas, prueba de modelos y job CI. El backend suma perfil personal, cambio de contraseña, JWT con refresh rotativo/blacklist, bloqueo compartido con el login web, throttling y paginación/filtros opt-in.
- **Verificado:** 114 pruebas Django y 8 E2E Playwright en verde; validación OpenAPI y `manage.py check` sin errores.
- **Bloqueado:** el comando `flutter` no está instalado ni en `PATH` en esta máquina. No se pudieron generar las carpetas de plataforma ni ejecutar `flutter test` localmente.
- **Pendiente siguiente:** Fase 0 sigue bloqueada hasta instalar Flutter SDK (descarga oficial, no `winget`) y ejecutar §4.2. Fase 1 backend quedó completada; el siguiente trabajo es Fase 2 cuando exista SDK.

---

## 5. Fase 1 — Preparación del backend para clientes móviles (completada)

### 5.1 Dependencias

Implementado en `ticontrol/requirements.txt`:

- `djangorestframework-simplejwt==5.5.1`.
- `rest_framework_simplejwt.token_blacklist` para rotación y revocación.

No se agregó `django-cors-headers` porque el objetivo actual es Android/Windows;
si se habilita Flutter Web desde otro origen, habrá que agregarlo y configurar
`CORS_ALLOWED_ORIGINS`.

### 5.2 Autenticación dual

`REST_FRAMEWORK["DEFAULT_AUTHENTICATION_CLASSES"]` quedó así:

```python
[
    "apps.api.authentication.SessionAuthentication401",
    "rest_framework_simplejwt.authentication.JWTAuthentication",
]
```

Configuración efectiva:
- Access token: 20 minutos; refresh token: 7 días.
- Rotación de refresh y blacklist del anterior.
- `CHECK_REVOKE_TOKEN`: un cambio de contraseña invalida access y refresh.
- `UPDATE_LAST_LOGIN`: el login JWT actualiza la última conexión.
- Throttling: 10/minuto para `/auth/token/`; 30/minuto para refresh y
  blacklist.
- OpenAPI documenta `SessionAuth` (cookie) y `jwtAuth` (Bearer).
- `/auth/token/` acepta usuario o correo y comparte el bloqueo persistente por
  cuenta/IP de `IntentoLogin` con el login web.

### 5.3 Endpoints

Se mantuvieron intactos:
- `/api/auth/csrf/`
- `/api/auth/login/`
- `/api/auth/logout/` (cierre de sesión web)
- `/api/auth/me/`

Se agregaron:
- `POST /api/auth/token/`.
- `POST /api/auth/token/refresh/` (devuelve access y refresh rotado).
- `POST /api/auth/token/blacklist/` para logout de Flutter.

`/api/auth/me/` funciona con cookie y con `Authorization: Bearer`; las pruebas
lo verifican sin sesión previa.

### 5.4 Contrato, filtros y paginación

- Implementado en `apps/api/listados.py`; sin `page`/`pageSize` los listados
  siguen devolviendo el array actual. Con cualquiera de ellos devuelven
  `{count, next, previous, results}` (20 por defecto, máximo 100).
- Filtros opt-in: `search`, `estado`, `tipo`, `resultado`, `tecnico`,
  `prioridad` y `rol`, según el endpoint.
- Un valor enumerado inválido devuelve `400`; página fuera de rango, `404`.
- Los parámetros y la forma condicional están documentados en OpenAPI.
- La web no necesitó cambios de contrato y las E2E siguen pasando.

### 5.5 Regla de mantenimientos propios (implementada)

El filtro del técnico es:

```python
Q(tecnico=request.user) | Q(registrado_por=request.user)
```

Se aplica en listado, detalle y estadísticas. Pruebas existentes:
- Un admin registra para un técnico → el técnico lo ve.
- Un técnico no ve el mantenimiento de otro.
- El detalle ajeno sigue devolviendo `404`.

### 5.6 Pruebas y aceptación (verificado)

- Token válido con usuario y correo; access o refresh inválido/expirado → `401`.
- Refresh rotativo, refresh anterior en blacklist y blacklist explícito → `401`.
- Técnico con JWT en `/asignaciones/` y `/usuarios/` → `403`.
- Throttling del endpoint (10/min) y bloqueo temporal tras credenciales incorrectas → `429`.
- Cambio de contraseña invalida tokens anteriores.
- Web con sesión/CSRF sigue pasando.
- `python manage.py test`: **114 pruebas OK**.
- `python manage.py spectacular --file schema.yml --validate`: sin errores.
- `npm run test:e2e`: **8 pruebas OK**.

---

## 6. Fase 2 — Refactorización y conexión de Flutter

### 6.1 Arquitectura interna objetivo

```text
flutter_prototipo/lib/
├── main.dart
├── core/
│   ├── config/env.dart
│   ├── network/api_client.dart
│   ├── network/auth_interceptor.dart
│   ├── router/app_router.dart
│   ├── storage/token_storage.dart
│   └── theme/theme.dart
├── features/
│   ├── auth/{data,domain,presentation}
│   ├── dashboard/{data,domain,presentation}
│   ├── equipos/{data,domain,presentation}
│   ├── asignaciones/{data,domain,presentation}
│   ├── mantenimiento/{data,domain,presentation}
│   ├── escaner/{data,presentation}
│   └── usuarios/{data,presentation}
└── shared/widgets/widgets.dart
```

### 6.2 Paquetes

Elegir **una** opción de estado; se recomienda `flutter_riverpod`. Agregar:

- `dio` (HTTP + interceptores).
- `flutter_secure_storage`.
- `flutter_riverpod`.
- `go_router`.
- `mobile_scanner` (solo Android/iOS/Web; **no Windows**).

Fijar versiones compatibles con la versión de Flutter que se instale y documentarlas en `pubspec.yaml`/README.

### 6.3 Autenticación

- Login contra `/api/auth/token/`.
- Guardar `access` y `refresh` en almacenamiento seguro.
- Interceptor Bearer con refresh single-flight y reintento.
- En `401` definitivo: limpiar tokens y volver al login.
- Logout: limpiar tokens y, si hay blacklist, revocar refresh.

### 6.4 Repositorios y roles

- Repositorios por feature, sin acceso directo a `mock_data` desde las pantallas.
- Mantener `mock_data` detrás de una interfaz para tests/demo; no eliminarlo sin reemplazo.
- `go_router` con guardias de autenticación y rol; el servidor sigue siendo la autoridad.
- El técnico no ve Asignaciones ni Usuarios; no puede forzarlos por deep link.

### 6.5 Escáner

- Android/iOS: `mobile_scanner` con Code128.
- Windows: lector USB como teclado o entrada manual; no usar `mobile_scanner`.
- Web: cámara opcional; documentar que el fallback ZXing puede requerir internet.
- Manual: consultar `/api/escaner/<codigo>/` y mostrar ficha.

### 6.6 Criterios de aceptación

- Login real, persistencia segura y refresh automático.
- Técnico no ve secciones admin y recibe `403` si fuerza la API.
- Escáner funciona según la plataforma elegida.
- `flutter analyze` sin errores/warnings críticos.
- `flutter test` verde y CI de Flutter activo.
- Paridad web ↔ app: crear desde una y ver en la otra.

---

## 7. Fase 3 — Seguridad, despliegue y verificación integral

1. **HTTPS:** Render provee TLS; en despliegue propio (Docker/Nginx UNP) usar certificado obligatorio. Android/iOS bloquean HTTP sin cifrar por defecto.
2. **Variables de entorno:** `DJANGO_DEBUG=False`, `DJANGO_SECRET_KEY`, `DJANGO_ALLOWED_HOSTS`, `DJANGO_CSRF_TRUSTED_ORIGINS`; Flutter con `--dart-define=API_BASE_URL=...`.
3. **Red de desarrollo:** documentar `10.0.2.2` para emulador Android, IP LAN para dispositivo físico, `localhost` para Windows/Web y CORS para Flutter Web.
4. **Producción real:** el plan free de Render no es apto para producción (suspensión por inactividad, límites/expiración de base). Definir plan pago o infraestructura UNP.
5. **Medios:** `MEDIA_ROOT` local no persiste en Render. Si se suben fotos, usar almacenamiento externo (S3/equivalente) y backups.
6. **Documentación:** decidir si `/api/docs/`, `/api/redoc/` y `/api/schema/` son públicos o restringidos.
7. **Distribución:** definir bundle ID, íconos, firma Android (AAB), instalador Windows (MSIX) y, si aplica, iOS/TestFlight.
8. **Paridad:** crear equipo/mantenimiento desde Flutter y verlo en web; imprimir Code128 en web y leerlo con la app.

---

## 8. Checklist rápido

### Fase 0

- [x] Corregir plan contra el repositorio.
- [x] Crear contrato de API v0.
- [x] Documentar plataformas, escáner, offline y despliegue.
- [x] Agregar prueba Flutter de modelos.
- [x] Agregar job Flutter al CI.
- [ ] Instalar Flutter SDK.
- [ ] Ejecutar `flutter create` y versionar plataformas.
- [x] Confirmar la semántica de mantenimientos.
- [ ] Confirmar bundle ID definitivo.
- [ ] `flutter analyze` limpio.

### Fase 1 (completada 26/11/2026)

- [x] Agregar `simplejwt` y `token_blacklist`.
- [x] Configurar autenticación dual y throttling.
- [x] Exponer `/api/auth/token/`, `/refresh/` y `/blacklist/`.
- [x] Implementar paginación/filtros opt-in.
- [x] Corregir “mis mantenimientos” y agregar pruebas.
- [x] Validar OpenAPI y suite completa con JWT (114 pruebas + 8 E2E).

### Fase 2

- [ ] Reestructurar `lib/` a `core/ + features/ + shared/`.
- [ ] Implementar `AuthInterceptor` con refresh single-flight.
- [ ] Repositorios conectados a `/api/`.
- [ ] Router con guardias de rol.
- [ ] Escáner por plataforma.
- [ ] Pruebas Flutter y CI.

### Fase 3

- [ ] HTTPS y variables de producción.
- [ ] Plan de hosting/base/backups/medios.
- [ ] Programar `python manage.py flushexpiredtokens` para limpiar la tabla de tokens JWT.
- [ ] Builds y firma Android/Windows; iOS si aplica.
- [ ] Prueba de paridad web ↔ app.

---

## 9. Decisiones abiertas

1. ¿Windows es objetivo real? Si sí, confirmar lector USB/manual como método de escaneo.
2. ¿iOS es requisito? Si sí, planificar macOS/Xcode y CI específico.
3. ~~“Mis mantenimientos”: ¿`tecnico` o `registrado_por`?~~ **Resuelto:** ambos (`Q(tecnico) | Q(registrado_por)`), implementado y probado.
4. ¿Offline entra en esta entrega o queda fuera?
5. ¿Render free es demo o se requiere producción real?
6. Bundle ID definitivo de la UNP.
