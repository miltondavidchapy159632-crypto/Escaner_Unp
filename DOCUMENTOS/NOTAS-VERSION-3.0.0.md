# Notas de versión — Control TI UNP 3.0.0+3

**Fecha:** 02/12/2026  
**Tipo:** consolidación funcional, seguridad, pruebas y preparación de distribución.

## Incluido

### Cliente Flutter

- Arquitectura por características con Riverpod, repositorios, modelos y GoRouter.
- Autenticación JWT, refresh rotativo, blacklist y reintento de peticiones `401`.
- Renovación concurrente compartida para evitar rotaciones duplicadas.
- Login por usuario o correo con normalización de espacios.
- Guardas y menús por rol: administrador, técnico y solicitante.
- Panel, equipos, fichas, “Mis equipos”, asignaciones, solicitudes, mantenimientos, facultades, usuarios, perfil, estadísticas y auditoría.
- Paginación `page`/`pageSize` y filtros de servidor.
- Sincronización automática cada 10 segundos, pausada en segundo plano y formularios.
- Perfil editable y cambio de contraseña con revocación de tokens anteriores.
- Escáner Code128 con cámara en Android/Web, supresión de duplicados y entrada manual/USB en Windows.
- Errores normalizados y conservación de formularios ante conflictos `409`.
- Interfaz turquesa/esmeralda; login existente conservado.

### Seguridad y backend

- Producción exige clave segura, hosts explícitos, HTTPS, cookies seguras y HSTS de al menos un año.
- Documentación OpenAPI oculta por defecto; activación explícita mediante `DJANGO_SERVE_API_DOCS`.
- `seed_demo` bloqueado en producción y permitido solo en debug o pruebas aisladas detectadas.
- `check_production` bloquea `admin123`, `tec123` y `sol123`.
- Android release sin firma debug, sin cleartext y sin backup automático.
- Flutter Web bloquea contextos no seguros distintos de localhost.
- Cabeceras de seguridad, caché y fallback SPA preparados para la Web.
- CORS restringido a orígenes explícitos; en desarrollo se admite localhost en cualquier puerto y se rechazan dominios parecidos.
- E2E aisladas en SQLite/puerto 8123, con rechazo explícito de los puertos 8000 y 8010.

### Distribución

- Versión Flutter `3.0.0+3` y metadatos Windows.
- Firma Android condicionada a `android/key.properties`, ignorado por Git.
- Blueprint Render con documentación API deshabilitada.
- Limpieza de tokens vencidos en el arranque y cron diario opcional con aprobación de costo.
- Respaldo y restauración del esquema actual verificados en PostgreSQL temporal aislado.
- Manuales, formatos de aceptación/inventario y guías de soporte y reversión.

## Verificación local realizada

| Verificación | Resultado |
|---|---|
| `flutter analyze` | Sin incidencias |
| `flutter test` | 52 pruebas aprobadas |
| `python manage.py test` | 171 pruebas aprobadas en base aislada |
| `npm run test:e2e:isolated` | 10 pruebas Playwright aprobadas |
| `python ticontrol/scripts/run_flutter_e2e.py` | 11 pruebas E2E de Flutter Web aprobadas con capturas |
| OpenAPI y paridad Flutter | Esquema válido; 37 métodos/rutas verificados |
| `flutter build web --release` con API aislada | Correcto; URL embebida verificada |
| Respaldo/restauración PostgreSQL del esquema actual | Correcto en base temporal; dumps de 72,2 KiB y 72,1 KiB con hashes verificados |
| `flutter build windows --release` | Bloqueado: falta workload C++ y Modo de desarrollador |
| Compilación Android | Bloqueada: Android SDK no configurado |

Las E2E cubren recorridos autenticados de administrador, técnico y solicitante en Flutter Web y la interfaz Web con datos temporales. No sustituyen las pruebas físicas ni la firma formal del acta.

## Limitaciones conocidas

- No se ha publicado backend, Web ni aplicaciones en servicios externos.
- No se ha generado keystore organizacional ni firmado Android/Windows.
- No hay URL HTTPS productiva aprobada.
- El almacenamiento Web no es hardware-backed y depende de la protección frente a XSS del origen.
- El throttling de login en memoria no se comparte entre varios workers; producción debe usar un worker o almacenamiento compartido.
- El cliente no ofrece modo offline ni sincronización en tiempo real.
- No hay edición de mantenimientos ni impresión física desde Flutter.
- La cámara física Android, el lector USB y la firma de aceptación formal siguen pendientes.

## Actualización

No se incluyen migraciones destructivas en las notas de esta versión. Antes de actualizar un entorno real, ejecute respaldo, ensayo de restauración y el procedimiento de reversión aprobado. Consulte [`GUIA-INSTALACION-DISTRIBUCION.md`](GUIA-INSTALACION-DISTRIBUCION.md) y [`PLAN-SOPORTE-REVERSION.md`](PLAN-SOPORTE-REVERSION.md).
