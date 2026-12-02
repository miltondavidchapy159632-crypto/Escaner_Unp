# Acta de aceptación — Control TI UNP

**Versión evaluada:** 3.0.0+3  
**Ambiente y URL:** __________  
**Fecha de evaluación:** __________  
**Equipo evaluador:** __________  
**Build/commit:** __________

El acta se firma solo después de completar las pruebas en el ambiente aprobado. Una casilla pendiente o fallida impide declarar aceptación total, pero permite una aceptación condicional si se registran responsables y fechas.

## 1. Resultados de verificación técnica

| Prueba | Evidencia | Resultado |
|---|---|---|
| `flutter analyze` | __________ | Aprobado / Fallido |
| `flutter test` | __________ | Aprobado / Fallido |
| Suite Django | __________ | Aprobado / Fallido |
| OpenAPI y migraciones | __________ | Aprobado / Fallido |
| E2E aisladas | __________ | Aprobado / Fallido |
| `check_production` | __________ | Aprobado / Fallido |
| Build Web productivo | __________ | Aprobado / Fallido |
| AAB/APK Android firmado | __________ | Aprobado / Fallido |
| Paquete Windows | __________ | Aprobado / Fallido |

## 2. Aceptación por rol

### Administrador

- [ ] Inicia sesión y cierra sesión.
- [ ] Gestiona facultades sin eliminarlas.
- [ ] Crea/edita equipos y revisa fichas.
- [ ] Crea y devuelve una asignación válida.
- [ ] El sistema rechaza responsable inactivo o de otra facultad.
- [ ] Gestiona usuarios y mantiene al menos un administrador activo.
- [ ] Registra/consulta mantenimientos y solicitudes.
- [ ] Consulta estadísticas y auditoría con filtros.
- [ ] Edita perfil y cambia contraseña; las sesiones anteriores se revocan.

### Técnico

- [ ] Solo ve sus facultades de cobertura.
- [ ] Solo ve mantenimientos propios o registrados por él.
- [ ] Registra un mantenimiento válido.
- [ ] Toma y gestiona solicitudes permitidas.
- [ ] No accede a asignaciones, usuarios ni auditoría.
- [ ] Consulta perfil y coberturas.

### Solicitante

- [ ] Solo ve su facultad y solicitudes propias.
- [ ] “Mis equipos” muestra sus asignaciones activas.
- [ ] Crea una solicitud válida.
- [ ] No solicita equipos de otra facultad o en estado no permitido.
- [ ] Consulta perfil, actividad y estadísticas de su alcance.

## 3. Dispositivos y plataformas

- [ ] Android físico: cámara Code128 y entrada manual.
- [ ] Android: permiso denegado/cámara ausente ofrece fallback.
- [ ] Windows: lector USB y entrada manual sin interferir con otros campos.
- [ ] Chrome/Edge: cámara con permiso y sin cámara.
- [ ] Web: HTTPS, rutas directas, caché y service worker.
- [ ] Instalación y actualización sobre la versión anterior.
- [ ] Pantalla pequeña, tablet y escritorio.
- [ ] Rotación, teclado virtual, foco y accesibilidad básica.
- [ ] Red lenta/intermitente y recuperación sin perder formularios.
- [ ] Volumen representativo de datos.

## 4. Paridad, seguridad y recuperación

- [ ] Un cambio aprobado en la Web aparece en Flutter dentro del ciclo de 10 segundos.
- [ ] Un cambio aprobado en Flutter aparece en la Web al actualizar.
- [ ] Roles y alcances se rechazan también en la API.
- [ ] Sesión expirada y refresh revocado obligan a autenticarse.
- [ ] API productiva solo por HTTPS y con cabeceras esperadas.
- [ ] Documentación API oculta según la decisión aprobada.
- [ ] Credenciales demo eliminadas y secretos fuera del repositorio.
- [ ] Respaldo creado y restauración ensayada en ambiente aislado.
- [ ] Procedimiento de reversión ensayado o revisado.
- [ ] Monitoreo y alertas verificados.

## 5. Incidencias

| ID | Descripción | Severidad | Responsable | Fecha compromiso | Estado |
|---|---|---|---|---|---|
| ____ | ____________________ | ____ | __________ | __________ | ____ |
| ____ | ____________________ | ____ | __________ | __________ | ____ |
| ____ | ____________________ | ____ | __________ | __________ | ____ |

## 6. Decisión

- [ ] **Aceptado:** todos los criterios obligatorios aprobados.
- [ ] **Aceptación condicional:** incidencias no críticas con responsables y fechas.
- [ ] **Rechazado:** existen incidencias críticas o faltan evidencias obligatorias.

Observaciones:  
__________________________________________________________________  
__________________________________________________________________

| Rol | Nombre | Firma | Fecha |
|---|---|---|---|
| Usuario responsable del área | __________ | __________ | __________ |
| Administrador del sistema | __________ | __________ | __________ |
| Equipo técnico/de desarrollo | __________ | __________ | __________ |
