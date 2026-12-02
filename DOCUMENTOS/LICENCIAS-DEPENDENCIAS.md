# Inventario de licencias y avisos de terceros

**Revisión:** 02/12/2026  
**Alcance:** dependencias directas declaradas y activos vendorizados localmente. No es una auditoría legal ni una lista exhaustiva de dependencias transitivas/binarias.

## 1. Resultado

No se identificó licencia de copyleft fuerte entre las dependencias directas revisadas. Existen obligaciones de atribución y conservación de avisos. Hay componentes nativos y binarios cuyos textos de licencia no pudieron confirmarse localmente y que deben revisarse antes de distribuir los paquetes Android/Windows o el backend.

No existe una licencia propia del proyecto en la raíz. La organización debe definir los términos de uso/distribución del código propio sin asumir que una dependencia permisiva concede derechos sobre los materiales de la UNP.

## 2. Cliente Flutter

Versiones fijadas en `flutter_prototipo/pubspec.lock`:

| Paquete | Versión | Licencia declarada/local |
|---|---|---|
| Dio | 5.11.1 | MIT |
| flutter_riverpod | 2.6.1 | MIT |
| flutter_secure_storage | 11.2.0 | BSD-3-Clause |
| go_router | 18.1.4 | BSD-3-Clause |
| material_ui | 1.11.1 | BSD-3-Clause |
| mobile_scanner | 7.5.0 | BSD-3-Clause |
| flutter_lints | 3.0.2 | BSD-3-Clause |
| Flutter/flutter_test SDK | SDK instalado | BSD-3-Clause |

Evidencia: archivos `LICENSE` de las carpetas versionadas en la caché de Pub y `C:/Users/Milton/flutter/LICENSE`.

`mobile_scanner` integra ML Kit, AndroidX y ZXing. Su licencia BSD no acredita por sí sola los avisos de esos componentes nativos. Deben conservarse los avisos generados por Gradle/Android y revisarse al generar el AAB/APK.

La compilación Web genera `build/web/assets/NOTICES`; ese archivo contiene avisos de componentes como `abseil-cpp` bajo Apache-2.0 y debe publicarse junto con el build.

## 3. Backend Python

Versiones fijadas en `ticontrol/requirements.txt`:

| Paquete | Versión | Licencia declarada/local |
|---|---|---|
| Django | 5.2.18 | BSD-3-Clause |
| python-dotenv | 1.2.4 | BSD-3-Clause |
| djangorestframework | 3.18.3 | BSD-3-Clause |
| drf-spectacular | 0.30.0 | BSD-3-Clause |
| drf-spectacular-sidecar | 2026.10.1 | BSD-3-Clause |
| dj-database-url | 3.1.2 | BSD-3-Clause |
| djangorestframework-simplejwt | 5.5.1 | MIT |
| django-cors-headers | 4.9.0 | MIT |
| WhiteNoise | 6.12.0 | MIT |
| psycopg / psycopg-binary | 3.3.6 | LGPL-3.0-only |
| Gunicorn | 26.2.0 | MIT |

Evidencia: metadatos `*.dist-info/METADATA` y carpetas `licenses/` del entorno Python instalado. La licencia de Gunicorn 26.2.0 se confirmó en los metadatos publicados de PyPI (`license_expression: MIT`) y en su descripción oficial.

### Observaciones LGPL

`psycopg` y `psycopg-binary` declaran LGPL-3.0-only. Al distribuir binarios deben conservarse la licencia y los avisos aplicables y asegurar el mecanismo de reemplazo/reenlace que exija la licencia. No hubo modificación de estas bibliotecas en el proyecto. El asesoramiento legal y el mecanismo concreto de distribución deben validarse antes de publicar.

Las DLL de `psycopg_binary.libs` (incluidas libpq/OpenSSL) no tenían un archivo de licencia adyacente confirmado en la revisión local. Sus avisos quedan pendientes.

### Documentación de API

`drf-spectacular-sidecar` incluye:

- Redoc: MIT.
- Swagger UI: Apache-2.0.

Conservar sus textos de licencia si se distribuyen esos activos, aunque las rutas estén ocultas en producción.

## 4. Herramientas de desarrollo Node

| Paquete | Versión | Licencia | Ámbito |
|---|---|---|---|
| @playwright/test | 1.64.1 | Apache-2.0 | Desarrollo/E2E |

Evidencia: `package-lock.json` y `node_modules/@playwright/test/LICENSE`. Conservar también `NOTICE` cuando corresponda a la distribución de herramientas o artefactos derivados.

## 5. Activos Web vendorizados

| Activo | Versión | Licencia/evidencia |
|---|---|---|
| Bootstrap | 5.3.3 | MIT según `ticontrol/static/vendor/README.md` |
| Bootstrap Icons | 1.11.3 | MIT según el mismo README |
| jQuery | 3.7.1 | MIT según el mismo README |
| DataTables | 2.1.8 | MIT según el mismo README |
| JsBarcode | 3.11.6 | MIT; LICENSE completo conservado |
| ZXing JS | 0.21.3 | Apache-2.0; prevalece `static/vendor/zxing/LICENSE.txt` sobre el metadato npm citado en el README |

El README de terceros fue corregido para presentar ZXing como Apache-2.0, coherente con la distribución local.

## 6. Acciones antes de distribuir

- [ ] Definir licencia/términos del código propio y materiales académicos.
- [x] Confirmar la licencia de Gunicorn desde una fuente oficial o el paquete instalado.
- [ ] Recopilar avisos nativos de Android: ML Kit, AndroidX, ZXing y demás bibliotecas del AAB.
- [ ] Confirmar avisos de libpq/OpenSSL y el mecanismo LGPL de `psycopg-binary`.
- [ ] Conservar `build/web/assets/NOTICES` en la publicación Web.
- [ ] Conservar licencias y NOTICE de Swagger UI/Redoc si se distribuyen.
- [ ] Revisar licencias de cada dependencia transitiva nueva al actualizar versiones.
- [ ] No actualizar dependencias como parte de esta auditoría sin pruebas y aprobación.

## 7. Evidencia local

- `flutter_prototipo/pubspec.yaml` y `pubspec.lock`.
- `C:/Users/Milton/AppData/Local/Pub/Cache/hosted/pub.dev/*/LICENSE`.
- `C:/Users/Milton/flutter/LICENSE`.
- `ticontrol/requirements.txt` y metadatos de paquetes Python instalados.
- Metadatos públicos de PyPI para Gunicorn 26.2.0 (`license_expression: MIT`).
- `package-lock.json` y `node_modules/@playwright/test/LICENSE`.
- `ticontrol/static/vendor/README.md`, `JsBarcode/MIT-LICENSE.txt` y `zxing/LICENSE.txt`.
- `flutter_prototipo/build/web/assets/NOTICES`.
