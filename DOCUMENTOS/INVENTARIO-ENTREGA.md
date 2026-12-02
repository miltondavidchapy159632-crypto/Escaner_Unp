# Inventario de entrega y custodios

**Versión:** 3.0.0+3  
**Fecha de entrega:** __________  
**Responsable de entrega:** __________  
**Responsable receptor:** __________

> Este documento registra **ubicaciones y responsables**, nunca contraseñas, tokens, cookies, claves privadas ni contenido de keystores. Debe almacenarse en una ubicación accesible solo para las personas autorizadas.

## 1. Identificación del sistema

| Elemento | Valor |
|---|---|
| Nombre | Control TI UNP |
| Versión backend | __________ |
| Versión Flutter | 3.0.0+3 |
| Entorno | Producción / Demo / Pruebas: __________ |
| Repositorio y rama/release | __________ |
| Fecha de corte | __________ |
| Administrador técnico | __________ |
| Contacto de soporte | __________ |
| Ventana de mantenimiento | __________ |
| Criticidad aprobada | __________ |

## 2. Servicios y red

| Elemento | Valor aprobado |
|---|---|
| URL HTTPS backend | __________ |
| URL HTTPS Web | __________ |
| API base Flutter | __________ |
| Hosting estático | __________ |
| Proveedor/base PostgreSQL | __________ |
| Región | __________ |
| Origen CORS autorizado | __________ |
| Certificado TLS y renovación | __________ |
| Dominio/DNS responsable | __________ |
| Health check y monitor | __________ |

## 3. Credenciales y secretos

| Secreto | Ubicación del gestor (no valor) | Custodio | Rotación |
|---|---|---|---|
| `DJANGO_SECRET_KEY` | __________ | __________ | __________ |
| Credenciales de base | __________ | __________ | __________ |
| Cuenta administrador inicial | __________ | __________ | __________ |
| Keystore Android | __________ | __________ | __________ |
| Contraseñas de keystore | __________ | __________ | __________ |
| Certificado de firma Windows | __________ | __________ | __________ |
| Cuenta Render/hosting | __________ | __________ | __________ |
| Acceso a repositorio | __________ | __________ | __________ |
| Credenciales de monitoreo | __________ | __________ | __________ |

Verificaciones:

- [ ] No hay secretos en Git, documentación, logs, paquetes ni capturas.
- [ ] Credenciales demo eliminadas o sustituidas en producción.
- [ ] Accesos individuales; no se comparten cuentas administrativas.
- [ ] Respaldos de claves probados y custodia dual definida cuando corresponda.

## 4. Artefactos

| Artefacto | Versión/commit | Ruta o repositorio | SHA-256 | Fecha |
|---|---|---|---|---|
| Backend | __________ | __________ | __________ | __________ |
| Build Web | __________ | __________ | __________ | __________ |
| AAB Android | __________ | __________ | __________ | __________ |
| APK interno | __________ | __________ | __________ | __________ |
| Paquete Windows | __________ | __________ | __________ | __________ |
| Esquema OpenAPI | __________ | __________ | __________ | __________ |
| Manuales | 3.0.0+3 | `DOCUMENTOS/` | __________ | __________ |
| Evidencia de pruebas | __________ | __________ | __________ | __________ |

## 5. Datos y recuperación

| Elemento | Valor |
|---|---|
| Volumen aproximado | __________ |
| Último respaldo verificado | __________ |
| Ubicación del respaldo | __________ |
| Frecuencia aprobada | __________ |
| Retención aprobada | __________ |
| RPO aprobado | __________ |
| RTO aprobado | __________ |
| Fecha/hora del último ensayo de restauración | __________ |
| Resultado y responsable | __________ |
| Copia fuera del proveedor principal | __________ |
| Procedimiento de restauración | `PLAN-SOPORTE-REVERSION.md` |

## 6. Dispositivos y aceptación

| Plataforma/dispositivo | Versión SO | Prueba cámara/USB | Recorridos por rol | Estado |
|---|---|---|---|---|
| Android físico | __________ | __________ | __________ | __________ |
| Windows físico | __________ | __________ | __________ | __________ |
| Chrome/Edge | __________ | __________ | __________ | __________ |
| Móvil/tablet | __________ | __________ | __________ | __________ |

## 7. Entrega y custodia

- [ ] Paquetes y hashes verificados por el receptor.
- [ ] Secretos entregados por un canal distinto al de los paquetes.
- [ ] Manuales entregados y accesibles.
- [ ] Acta de aceptación completada o incidencias registradas.
- [ ] Responsables de soporte y reversión notificados.
- [ ] Accesos de demostración retirados cuando corresponda.

| Rol | Nombre | Firma | Fecha |
|---|---|---|---|
| Entrega | __________ | __________ | __________ |
| Recepción técnica | __________ | __________ | __________ |
| Recepción funcional | __________ | __________ | __________ |
| Seguridad/datos | __________ | __________ | __________ |
