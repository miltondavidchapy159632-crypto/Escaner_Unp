# Guía de red, permisos y solución de problemas

**Versión:** 3.0.0+3  
**Fecha:** 02/12/2026

## 1. Arquitectura de conexión

```text
Navegador Web ── sesión Django + CSRF ──┐
                                       ├── API Django/DRF ── PostgreSQL
Flutter Android/Windows/Web ── JWT ─────┘
```

- Web y Flutter comparten backend y datos; no comparten cookies ni tokens.
- La Web usa cookie `HttpOnly` y token CSRF en escrituras.
- Flutter usa access token Bearer de 20 minutos y refresh token rotativo de 7 días.
- Las reglas de autorización se aplican en el servidor.
- No hay operación offline ni sincronización en tiempo real; el refresco es cada 10 segundos.

## 2. Puertos y ambientes

| Puerto | Uso | Regla |
|---|---|---|
| 8000 | Datos reales/desarrollo local | No ejecutar pruebas destructivas |
| 8010 | Demo persistente de 140 equipos | No usar como base de E2E |
| 8123 | E2E web temporal con SQLite | Base destruida al finalizar |
| 8124 | API temporal de aceptación Flutter Web | Base SQLite destruida al finalizar |
| 8130 | Build estático temporal de Flutter Web | Solo para Playwright local |
| 4444 | WebDriver opcional de `flutter drive` | No lo usa la aceptación Playwright |
| 443 | Producción HTTPS | Único esquema permitido para release |
| 5432 | PostgreSQL | Solo red privada o túnel autorizado; no exponer a Internet |

El emulador Android estándar accede al host como `10.0.2.2`, no como `127.0.0.1`.

## 3. Requisitos de red

El cliente necesita:

- Resolver el nombre del servidor por DNS.
- Salir por TCP 443 hacia la API aprobada.
- Confiar en el certificado TLS del servidor.
- Acceder a los estáticos de la Web si usa navegador.
- En Android, permiso de Internet y, para cámara, permiso `CAMERA`.
- En Web, contexto seguro HTTPS o localhost para almacenamiento y cámara.

No se requiere acceso directo del cliente a PostgreSQL.

## 4. Configuración de producción

| Variable | Requisito |
|---|---|
| `DJANGO_DEBUG` | `False` |
| `DJANGO_SECRET_KEY` | Secreto fuerte, fuera de Git |
| `DJANGO_ALLOWED_HOSTS` | Hosts exactos, sin `*` ni vacío |
| `DJANGO_CSRF_TRUSTED_ORIGINS` | Orígenes HTTPS exactos de la Web |
| `DATABASE_URL` | Base productiva privada |
| `DJANGO_SERVE_API_DOCS` | `False` salvo aprobación expresa |
| `API_BASE_URL` en Flutter | URL HTTPS terminada en `/api/` |

Para Flutter Web en un dominio distinto al de la API, el backend debe autorizar ese origen CORS exacto. Las peticiones con credenciales no deben usar comodín.

## 5. Verificación por capas

### DNS y TLS

Desde la red del usuario:

```bash
nslookup <servidor-aprobado>
curl -I https://<servidor-aprobado>/health/
```

No usar `-k` ni desactivar la validación de certificados para "solucionar" un fallo. Si hay un proxy corporativo, instale su certificado raíz mediante el procedimiento de TI.

### Salud del backend

`GET /health/` debe responder `200` con estado `ok` cuando PostgreSQL está disponible. Un fallo de salud puede indicar servicio caído, base no disponible o migración/arranque incompleto.

### Login

1. Pruebe primero la Web con un usuario autorizado.
2. Después Flutter con el mismo rol.
3. Si Web funciona y Flutter no, revise URL compilada, CORS, TLS y logs del cliente.
4. Si ambos fallan, revise backend, base, cuenta y bloqueos de login.

### Alcance

Un `403` no se corrige creando una cuenta administrativa. Verifique rol, estado, facultad directa y coberturas. La UI oculta secciones, pero la API es la autoridad.

## 6. Problemas de Flutter

| Problema | Causas probables | Diagnóstico |
|---|---|---|
| "Error de conexión" | DNS, TLS, firewall, API caída | Probar health desde la misma red |
| Anda en navegador, no en Android | Host local incorrecto, HTTP bloqueado, certificado | Usar `10.0.2.2` solo en emulador; producción HTTPS |
| Sesión se cierra | Refresh revocado/expirado, cambio de contraseña | Volver a autenticar; revisar hora del servidor |
| `401` repetido | Token inválido o refresh fallido | Cerrar sesión; no borrar datos para ocultarlo |
| `403` | Rol/estado/alcance | Revisar cuenta en administración |
| `404` en equipo | Código inexistente o fuera de alcance | Verificar código sin intentar enumerar equipos |
| `409` | Cambio concurrente | Actualizar y revisar la versión actual |
| Formulario pierde datos | Regresión del cliente | Registrar pasos y no repetir el envío a ciegas |
| No refleja cambios | App en segundo plano, error de red, servidor caído | Volver a primer plano y actualizar manualmente |

## 7. Cámara y lector USB

### Cámara Android/Web

- Android: conceder permiso en ajustes si se denegó antes.
- Web: usar HTTPS o localhost y permitir cámara en el navegador.
- Un equipo sin cámara debe seguir operando con entrada manual.
- Códigos distintos a Code128 no se procesan en el escáner Flutter.
- La supresión de duplicados es de 2 segundos por código; no implica que una lectura antigua sea válida para siempre.

### Lector USB Windows

1. Confirmar que el lector se presenta como teclado y envía Intro al final.
2. Abrir Escáner y esperar el foco en el campo manual.
3. Escanear un Code128 conocido y verificar que el texto no cae en otro control.
4. Si no envía Intro, pulsarlo manualmente según el flujo.
5. Probar con una aplicación de texto fuera de Control TI para separar un problema del lector de uno del cliente.

La prueba física organizacional sigue pendiente.

## 8. Rendimiento y volumen

- Los listados usan paginación `page`/`pageSize`, máximo 100.
- Los selectores no deben cargar catálogos completos sin necesidad.
- El refresco evita solicitudes solapadas y conserva los últimos datos si hay error.
- Para pruebas de volumen, use una base aislada; no cargue datos sintéticos en producción.
- Registre tiempo de respuesta, memoria y comportamiento con 140 equipos y con el volumen real estimado.

## 9. Logs y evidencia segura

Registre:

- Fecha/hora con zona horaria.
- Usuario y rol, sin contraseña.
- Plataforma y versión.
- Pantalla/acción y código de equipo cuando sea necesario.
- Código HTTP y mensaje exacto.
- Resultado esperado y obtenido.

No recopilar access/refresh tokens, cookies, cuerpos con secretos, keystores, `key.properties` ni volcados completos en tickets. Redacte datos personales innecesarios antes de compartir capturas.

## 10. Escalamiento

1. **Nivel 1:** repetir el problema, verificar red y capturar evidencia sin secretos.
2. **Nivel 2:** revisar cuenta, rol, facultad/cobertura, logs y estado del servicio.
3. **Nivel 3:** revisar release, contrato API, migraciones y regresiones.
4. **Nivel 4:** proveedor de DNS/TLS/hosting/base de datos.

Ante pérdida de datos o necesidad de restaurar, use [`PLAN-SOPORTE-REVERSION.md`](PLAN-SOPORTE-REVERSION.md) y obtenga autorización antes de sobrescribir información.
