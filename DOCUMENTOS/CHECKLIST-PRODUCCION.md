# Checklist de producción y aceptación — Fases 4 y 5

**Proyecto:** Sistema de Control de Equipos Informáticos (TI)

**Fecha de verificación histórica:** 26/10/2026 (Fase 4) · 16/11/2026 (Fase 5: roles y pantalla única)

**Actualización del checklist:** 28/11/2026 (refactor de responsables y tres roles) · 29/11/2026 (Fases 7–9, seguridad y preparación de entrega) · 30/11/2026 (respaldo del esquema actual y mantenimiento) · 02/12/2026 (aceptación E2E de Flutter Web y paridad OpenAPI)

**Entorno histórico:** Windows 11 · Docker Desktop · PostgreSQL 16 · Python 3.13 en contenedor · Edge headless para E2E local; Chromium 1.64.1 en CI.

> **Estado:** la configuración de producción y el respaldo se verificaron
> localmente en el esquema actual, con PostgreSQL temporal y sin tocar las bases
> reales o la demo persistente. La versión 2.0 elimina áreas/empleados y apunta
> las asignaciones directamente a usuarios `SOLICITANTE`. El cliente Flutter
> 3.0.0+3 y las Fases 0–7 están implementados y verificados localmente, con
> build Web y 11 recorridos E2E aprobados. Las pruebas físicas, el respaldo
> productivo y la publicación HTTPS siguen pendientes; no se declara una URL
> sin comprobarla.

---

## 1. Evidencia histórica ejecutada (pre-refactor v2.0)

| Verificación | Comando o medio | Resultado |
|---|---|---|
| Suite Django | `docker compose run --rm web python manage.py test` | **114 pruebas OK** (26/11/2026) |
| E2E Playwright | `npm run test:e2e` | **8 pruebas OK** (26/11/2026) |
| Esquema OpenAPI | `python manage.py spectacular --file /tmp/schema.yml --validate` | Sin errores |
| Migraciones pendientes | `python manage.py makemigrations --check --dry-run` | `No changes detected` |
| Configuración de producción | `DJANGO_DEBUG=False python manage.py check --deploy --fail-level WARNING` | `System check identified no issues` |
| Estáticos | `python manage.py collectstatic --noinput` | 195 archivos, 182 post-procesados |
| Imagen Gunicorn | `docker compose build web` | Imagen construida con usuario `ticontrol` |
| Servidor WSGI | Gunicorn 26.2.0 + WhiteNoise en contenedor | `/health/` → `200`; `/` → `200`; CSS → `200` |
| Cabeceras HTTPS | Petición con `X-Forwarded-Proto: https` | HSTS, `Secure`, `nosniff`, `X-Frame-Options: DENY`, `Referrer-Policy` |
| Redirección HTTPS | Petición HTTP a una página interna | Redirección a HTTPS |
| Respaldo | `python scripts/backup_restore.py backup` | Dump custom + SHA-256 |
| Restauración | `python scripts/backup_restore.py verify` | Restaurada en base temporal y comparada |
| Códigos de aceptación | E2E de dos navegadores | Técnico `403` (equipos, asignaciones, usuarios), duplicado `400`, escáner inexistente `404` |
| Etiqueta | E2E con ZXing | `TI-LAP-001` decodificado desde la etiqueta generada |
| Escáner extendido | E2E con cámara sintética | ZXing se activa sin `BarcodeDetector` |
| Roles (Fase 5) | E2E con dos sesiones en la pantalla única | El técnico no ve Asignaciones/Usuarios ni puede forzarlas por URL; solo ve sus mantenimientos; admin gestiona usuarios |
| Capturas del manual | `npm run capture:manual` | 10 PNG en `DOCUMENTOS/capturas/` |

### Evidencia local posterior (29/11–02/12/2026)

| Verificación | Resultado |
|---|---|
| `python manage.py test` | **171 pruebas OK** en base de prueba aislada (02/12/2026) |
| CORS de Flutter Web | **3 pruebas OK**: origen explícito, localhost en cualquier puerto y rechazo de origen no autorizado |
| `flutter analyze` | Sin incidencias |
| `flutter test` | **52 pruebas OK** |
| `npm run test:e2e:isolated` | **10 pruebas OK** en SQLite temporal/puerto 8123 |
| `python ticontrol/scripts/run_flutter_e2e.py` | **11 pruebas OK** con Flutter Web, Edge y SQLite temporal; API 8124 y build 8130 |
| `flutter build web --release` con `API_BASE_URL` aislada | Build Web correcto; URL embebida verificada en `main.dart.js` |
| OpenAPI y paridad Flutter | Esquema válido; **37 métodos/rutas** de Flutter presentes en OpenAPI |
| Capturas de aceptación Flutter | **31 PNG** en `DOCUMENTOS/capturas/flutter/` |
| Respaldo/restauración del esquema actual | Correcto en PostgreSQL temporal; dumps de 72,2 KiB y 72,1 KiB con hashes verificados (ver §2) |
| `flutter build windows --release` | Bloqueado: falta workload C++ de Visual Studio y Modo de desarrollador |
| Compilación Android | Bloqueada: Android SDK no configurado |

Estos resultados validan código local; no sustituyen respaldo productivo,
despliegue HTTPS, pruebas físicas ni aceptación formal.

**Respaldo histórico verificado:** correspondiente al esquema anterior, con
áreas y empleados. No es válido como evidencia del esquema actual:

```text
Archivo: ticontrol-20261026T165306Z.dump (54,2 KiB)
SHA-256: 2d015f2646712e6af69c9005768719c2b3ad2ed93b34734bb35e209c0af09e47
Restauración: usuarios=4, areas=5, empleados=5, equipos=8,
              asignaciones=5, mantenimientos=6
Estructura: tablas=15, restricciones=46, índices=51
```

La base temporal `ticontrol_restore_...` se elimina al finalizar. El dump local
está en `ticontrol/backups/` y no se versiona.

---

## 2. Configuración de producción

- [x] `DEBUG=False` obligatorio; `DJANGO_SECRET_KEY` insegura bloquea el arranque.
- [x] `render.yaml` con secreto generado, PostgreSQL enlazado y `DATABASE_URL`.
- [x] `ALLOWED_HOSTS` y `CSRF_TRUSTED_ORIGINS` derivados de
      `RENDER_EXTERNAL_HOSTNAME`.
- [x] `SECURE_PROXY_SSL_HEADER` para el proxy TLS de Render.
- [x] Redirección HTTPS (`SECURE_SSL_REDIRECT`), excepto `/health/`.
- [x] HSTS de un año, subdominios y preload; cookies `Secure`.
- [x] `X-Frame-Options: DENY`, `X-Content-Type-Options: nosniff` y
      `Referrer-Policy: same-origin`.
- [x] Gunicorn con usuario sin privilegios y socket de control desactivado.
- [x] WhiteNoise sirve los estáticos comprimidos desde el proceso WSGI.
- [x] `collectstatic` forma parte del build de Render.
- [x] `/health/` comprueba la conexión a PostgreSQL.
- [x] Migraciones, `check --deploy` y `check_production` antes de Gunicorn.
- [x] `check_production` bloquea contraseñas `admin123`/`tec123`/`sol123` en producción.
- [x] El Blueprint conserva la base privada y ejecuta `bootstrap_admin` con
      variables de Render. `seed_demo` queda reservado para la demo local.
- [x] Respaldo y restauración local verificados con hash y comparación de
      estructura en la base anterior al refactor (evidencia histórica).
- [x] `backup` y `verify` repetidos con el esquema actual en una base PostgreSQL
      temporal creada con migraciones y `seed_demo`. Evidencia del 29/11/2026:
      dump de 72,2 KiB, SHA-256
      `cbbf85641de1b3f7c7df8f6f1dac4fc1e70fb5e053b718f592e80b1b43fee6bc`.
      Repetición aislada del 30/11/2026: dump de 72,1 KiB, SHA-256
      `01439b55ed6d4fc4d126a1d720455681b8355a70d89bc2782e1220c39da67573`.
      Ambas restauraciones verificaron `facultades=14`, `usuarios=9`,
      `usuarios_facultades=16`, `intentos_login=0`, `equipos=140`,
      `asignaciones=5`, `mantenimientos=6`, `solicitudes_mantenimiento=1`,
      `tablas=19`, `restricciones=65`, `índices=67`. Las bases y contenedores
      temporales se eliminaron al finalizar.
- [x] `flushexpiredtokens` preparado en el arranque de `render.yaml`. El cron
      diario es opcional mediante [`render.cron.example.yaml`](../render.cron.example.yaml),
      requiere plan de pago de Render y no se activa sin aprobación de costo.
- [x] Secretos fuera de Git (`.env` y variables de Render).
- [ ] URL HTTPS pública verificada. **Pendiente de cuenta Render/repositorio remoto.**
- [ ] Separar el rol de migración (DDL) del rol de ejecución (DML) para una
      instalación de mayor criticidad. Render ya entrega un usuario de base no
      superusuario, limitado a esa base.
- [ ] Respaldo administrado o cron externo sobre la base de Render. El plan
      gratuito no incluye backups automáticos.

---

## 3. Procedimiento de publicación en Render

- [ ] Aplicar el Blueprint a la rama con CI en verde, cargar el secreto de
      Django y crear el administrador con las variables del primer arranque.
- [ ] Verificar HTTPS, `/health/`, login, permisos, estáticos y `404` en las
      rutas públicas de documentación API.
- [ ] Registrar la revisión y la URL comprobada en el
      [inventario](INVENTARIO-ENTREGA.md) y completar el [acta](ACTA-ACEPTACION.md).

[Pasos de publicación y comprobación pública](GUIA-INSTALACION-DISTRIBUCION.md#6-backend)

---

## 4. Aceptación funcional

| Criterio | Resultado |
|---|---|
| Login, logout y datos compartidos entre sesiones independientes | Cumple en E2E. Una nueva sesión web de la misma cuenta reemplaza la anterior. |
| Técnico recibe `403` al crear equipo por API | Cumple; comprobado en navegador y API. |
| Código duplicado devuelve `400` | Cumple; mensaje dentro del modal. |
| Escáner devuelve `404` para código inexistente | Cumple; alerta controlada. |
| Asignación, devolución y mantenimiento actualizan la API | Cumple en E2E Flutter 02/03; verificación productiva con PostgreSQL pendiente. |
| Una asignación nueva exige solicitante activo de la misma facultad | Cumple; prueba automatizada de API con rechazo `400`. |
| Asignación histórica sin cuenta conserva nombre y `responsableId: null` | Cumple; prueba automatizada de API y listado. |
| Etiqueta Code128 imprimible y legible | Cumple; ZXing decodifica el SVG generado. |
| Cámara con `BarcodeDetector`/ZXing sin romper USB/manual | Cumple en la interfaz web; escáner manual Flutter cubierto por E2E 04. |
| Sin dependencias CDN para la interfaz | Cumple; assets vendorizados. |
| Documentación OpenAPI | El esquema y las rutas consumidas por Flutter se validan en CI. |
| Aceptación E2E Flutter Web | Cumple; 11 recorridos aprobados con capturas en `DOCUMENTOS/capturas/flutter/`. |
| CI con PostgreSQL y Playwright | GitHub Actions ejecuta la suite Django y los recorridos Web. Registrar la ejecución de la revisión que se publique. |
| SQL de entrega vigente | Restauración aislada verificada. CI aplica los tres SQL en PostgreSQL 16 y compara el esquema con el generado por las migraciones. |
| Respaldo restaurado en entorno de prueba | Cumple localmente. |
| Manual actualizado con capturas reales y guion | Cumple. |
| URL HTTPS pública | **Pendiente externa.** |

---

## 5. Riesgos y acciones antes de la exposición

| Riesgo | Mitigación |
|---|---|
| Render free suspendido o base vencida | Verificar el día anterior; tener demo local con Docker. |
| Chromium descargado bloqueado por Application Control en Windows | Usar Edge local (`npm run test:e2e`) y Chromium en Ubuntu/CI. |
| Revisión pendiente de publicar | Vincular el Blueprint a la rama base con los cambios revisados y CI en verde. |
| Base publicada vacía | Cargar las variables de `bootstrap_admin` y verificar el primer inicio de sesión. |
| Respaldo pendiente del entorno publicado | Elegir un respaldo administrado o programar `pg_dump` desde un entorno aprobado. Ensayar la restauración antes de cargar datos reales. |
| Migración destructiva | Ensayar con `backup`/`verify` y aplicar en ventana de mantenimiento. |

---

## 6. Firma de aceptación

| Elemento | Estado |
|---|---|
| Fases 0–7 | Completadas y verificadas localmente, con aceptación E2E de Flutter Web. |
| Implementación Fase 4 | Completada y verificada localmente en el esquema anterior. |
| Refactor v2.0 | Implementado y verificado localmente con el esquema actual. |
| Publicación HTTPS | Pendiente de credenciales externas. |
| Manual y capturas | Documentación actualizada el 02/12/2026; 31 capturas E2E en `DOCUMENTOS/capturas/flutter/`. |
| Aprobación formal | Pendiente de firma del acta por los responsables. |

Publicar la revisión aprobada mediante el Blueprint. Registrar la URL tras
comprobar `/health/`, login, cabeceras HTTPS y el acceso a la documentación
API según la configuración. Completar las pruebas físicas, la firma y el
ensayo de restauración del entorno publicado. Los manuales,
formatos de aceptación y el plan de soporte/reversión están en
[CHECKLIST-ENTREGA-FLUTTER.md](CHECKLIST-ENTREGA-FLUTTER.md).
