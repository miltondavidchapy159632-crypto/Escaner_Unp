# Checklist de producción y aceptación — Fases 4 y 5

**Proyecto:** Sistema de Control de Equipos Informáticos (TI)  
**Fecha de verificación local:** 26/10/2026 (Fase 4) · 16/11/2026 (Fase 5: roles y pantalla única)  
**Entorno:** Windows 11 · Docker Desktop · PostgreSQL 16 · Python 3.13 en contenedor · Edge headless para E2E local; Chromium 1.64.1 en CI.

> **Estado:** configuración de producción y respaldo verificados localmente.
> La Fase 5 añade la separación completa de roles (admin vs técnico) y la
> pantalla única `panel.html` con secciones por rol, incluida la gestión de
> usuarios. La publicación HTTPS en Render está preparada en `render.yaml`,
> pero queda pendiente de conectar el repositorio a una cuenta de Render. No
> se declara una URL pública hasta comprobarla.

---

## 1. Evidencia ejecutada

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

**Respaldo verificado:**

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
- [x] `check_production` bloquea contraseñas `admin123`/`tec123` en producción.
- [x] `seed_demo` no se ejecuta en producción; el administrador se crea por
      Render Shell con contraseña única.
- [x] Respaldo y restauración local verificados con hash y comparación de
      estructura.
- [x] Secretos fuera de Git (`.env` y variables de Render).
- [ ] URL HTTPS pública verificada. **Pendiente de cuenta Render/repositorio remoto.**
- [ ] Separar el rol de migración (DDL) del rol de ejecución (DML) para una
      instalación de mayor criticidad. Render ya entrega un usuario de base no
      superusuario, limitado a esa base.
- [ ] Respaldo administrado o cron externo sobre la base de Render. El plan
      gratuito no incluye backups automáticos.

---

## 3. Procedimiento de publicación en Render

1. Subir el repositorio a GitHub. Actualmente el repositorio local no tiene
   remoto configurado, por lo que este paso requiere una cuenta externa.
2. En Render, **New → Blueprint**, conectar el repositorio y aplicar
   [`render.yaml`](../render.yaml).
3. Confirmar que el servicio crea `ticontrol-db`, genera `DJANGO_SECRET_KEY` y
   arranca con Gunicorn.
4. Abrir **Shell** y ejecutar:

```bash
python manage.py createsuperuser
python manage.py shell -c "from apps.usuarios.models import Usuario; Usuario.objects.filter(is_superuser=True).update(rol='ADMIN')"
```

5. No ejecutar `seed_demo` ni cargar credenciales académicas.
6. Verificar:

```text
https://<servicio>.onrender.com/health/     -> 200 {"status":"ok"}
https://<servicio>.onrender.com/            -> login
https://<servicio>.onrender.com/api/docs/   -> Swagger UI
```

7. Registrar la URL verificada en `README.md`, `PLAN-MEJORAS.md` y este
   checklist.

**Nota Render free:** el servicio puede suspenderse por inactividad y la base
gratuita tiene vencimiento. Para la exposición, verificar el estado el mismo
día o usar la demo local con Docker.

---

## 4. Aceptación funcional

| Criterio | Resultado |
|---|---|
| Login real, logout y sesión compartida entre navegadores | Cumple; E2E con dos contextos. |
| Técnico recibe `403` al crear equipo por API | Cumple; comprobado en navegador y API. |
| Código duplicado devuelve `400` | Cumple; mensaje dentro del modal. |
| Escáner devuelve `404` para código inexistente | Cumple; alerta controlada. |
| Asignación, devolución y mantenimiento actualizan PostgreSQL | Cumple; suite API y E2E. |
| Etiqueta Code128 imprimible y legible | Cumple; ZXing decodifica el SVG generado. |
| Cámara con `BarcodeDetector`/ZXing sin romper USB/manual | Cumple; E2E con cámara sintética. |
| Sin dependencias CDN para la interfaz | Cumple; assets vendorizados. |
| Documentación OpenAPI | Cumple; esquema validado. |
| CI con PostgreSQL y Playwright | Cumple en el workflow; ejecución remota pendiente de push. |
| Respaldo restaurado en entorno de prueba | Cumple localmente. |
| Manual actualizado con capturas reales y guion | Cumple. |
| URL HTTPS pública | **Pendiente externa.** |

---

## 5. Riesgos y acciones antes de la exposición

| Riesgo | Mitigación |
|---|---|
| Render free suspendido o base vencida | Verificar el día anterior; tener demo local con Docker. |
| Chromium descargado bloqueado por Application Control en Windows | Usar Edge local (`npm run test:e2e`) y Chromium en Ubuntu/CI. |
| Sin remoto Git configurado | Crear repositorio GitHub y hacer push antes del Blueprint. |
| Base de producción vacía | Crear superusuario único por Render Shell; no usar `seed_demo`. |
| Respaldo solo local | Programar `backup_restore.py backup` a diario y `verify` semanal; o activar backups del proveedor. |
| Migración destructiva | Ensayar con `backup`/`verify` y aplicar en ventana de mantenimiento. |

---

## 6. Firma de aceptación

| Elemento | Estado |
|---|---|
| Fases 0–3 | Completadas y verificadas. |
| Implementación Fase 4 | Completada y verificada localmente. |
| Publicación HTTPS | Pendiente de credenciales externas. |
| Manual y capturas | Actualizados el 26/10/2026. |

**Siguiente acción:** conectar el repositorio a GitHub y ejecutar el Blueprint de
Render; después registrar la URL pública y repetir las comprobaciones de
`/health/`, login, `/api/docs/` y cabeceras HTTPS.
