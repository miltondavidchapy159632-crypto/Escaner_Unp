# Manual de usuario — Cliente Flutter Control TI UNP

**Versión de referencia:** 3.0.0+3  
**Fecha:** 02/12/2026  
**Alcance:** Android, Windows y Web. Las instrucciones físicas de cámara y USB requieren validación en los dispositivos de la organización.

## 1. Acceso y sesión

1. Abra la aplicación o la dirección Web HTTPS aprobada.
2. Introduzca su usuario o correo institucional y su contraseña.
3. Seleccione **Iniciar sesión**. Si la cuenta está inactiva o las credenciales son incorrectas, la aplicación mostrará un error sin revelar datos de otras cuentas.
4. Para salir, abra el menú de perfil y seleccione **Cerrar sesión**. El refresh token se invalida en el servidor.

La sesión móvil/de escritorio usa tokens de acceso y renovación. El acceso dura 20 minutos y se renueva mientras el refresh token siga siendo válido, hasta 7 días. Si la sesión se revoca o el refresh falla de forma definitiva, deberá iniciar sesión nuevamente.

En Flutter Web, los tokens se protegen mediante WebCrypto y `localStorage`, pero no tienen respaldo de hardware y siguen expuestos a un ataque XSS del mismo origen. Por ello la aplicación exige HTTPS, salvo `localhost` o `127.0.0.1` durante desarrollo.

## 2. Actualización automática

El panel y los listados se actualizan cada **10 segundos** mientras la aplicación está en primer plano. No es necesario pulsar Actualizar para ver un cambio aprobado en la web o en otra sesión.

- Al volver a la aplicación se consulta el servidor inmediatamente.
- No se inicia otra consulta si la anterior sigue en curso.
- Durante un formulario se pausa el refresco para conservar lo escrito.
- Si falla la red, se mantienen los últimos datos válidos y podrá usar la actualización manual.
- La hora de la última actualización exitosa indica la frescura de la información.

La sincronización es consulta periódica, no tiempo real ni modo offline. Una operación solo es definitiva después de recibir la confirmación del servidor.

## 3. Administrador

### Panel y facultades

- Consulte los indicadores globales desde **Panel**.
- En **Facultades**, cree, edite, active o desactive facultades. No se eliminan facultades con operaciones asociadas.
- En **Estadísticas**, compare facultades y revise los totales según el alcance administrativo.

### Equipos y asignaciones

1. En **Equipos**, busque o filtre por facultad y estado.
2. Cree un equipo con código, serie, tipo, facultad y demás datos obligatorios. El código y la serie deben ser únicos.
3. Abra la ficha para revisar estado, responsable e historial.
4. En **Asignaciones**, seleccione un equipo operativo disponible y un solicitante activo de la misma facultad.
5. Confirme la entrega y, cuando corresponda, registre la devolución con fecha y observaciones.

Una asignación histórica puede mostrar un nombre sin cuenta asociada; en ese caso `responsableId` es nulo. Eso no permite crear nuevas asignaciones sin solicitante válido.

### Mantenimientos y solicitudes

- El administrador ve el historial completo de mantenimientos y puede indicar el técnico responsable.
- Puede registrar una intervención y revisar su detalle. La edición de mantenimientos no forma parte del contrato actual.
- Puede consultar solicitudes de todas las facultades, tomarlas, asignarlas, cambiarlas de estado, resolverlas o cancelarlas según las reglas del servidor.
- Un cambio de estado inválido o una acción ya realizada por otra sesión devuelve un conflicto; actualice antes de reintentar.

### Usuarios y auditoría

- En **Usuarios**, cree cuentas, asigne rol, estado, facultad o coberturas y cambie contraseñas cuando corresponda.
- Los solicitantes tienen facultad directa; los técnicos pueden tener varias coberturas.
- No se puede dejar al sistema sin al menos un administrador activo.
- En **Auditoría**, filtre por usuario, acción, módulo y fecha. Esta sección es exclusiva del administrador.
- En **Mi perfil**, consulte sus datos y actividad, edite nombres/correo o cambie su contraseña. El cambio invalida las sesiones anteriores.

## 4. Técnico

- **Panel:** muestra únicamente indicadores de sus facultades de cobertura.
- **Equipos:** consulte el inventario de sus coberturas y abra fichas. No puede crear ni editar equipos.
- **Escáner:** lea un Code128 o escriba el código para consultar una ficha dentro de su alcance.
- **Solicitudes:** consulte las solicitudes asignadas o pendientes de sus facultades; tome una solicitud, gestiónela y registre su resolución o cancelación cuando corresponda.
- **Mantenimientos:** registre una revisión o reparación para usted mismo. Solo verá intervenciones propias o aquellas en las que figura como usuario registrador.
- **Perfil:** consulte facultades y coberturas, edite sus datos personales y cambie su contraseña.

El técnico no tiene acceso a asignaciones, usuarios ni auditoría. Intentar abrir esas rutas o llamar sus endpoints produce rechazo del servidor.

## 5. Solicitante

- **Panel:** muestra su facultad, su actividad y los indicadores permitidos para su rol.
- **Equipos:** consulte el inventario de su facultad. Puede abrir fichas y usar el escáner, pero no modificar equipos.
- **Mis equipos:** muestra las asignaciones activas en las que usted es responsable.
- **Solicitudes:** cree solicitudes para equipos operativos o en reparación de su facultad, aunque no estén asignados a usted. Consulte estado, prioridad, fecha de seguimiento y detalle; no verá solicitudes ajenas.
- **Perfil:** edite nombres y correo, cambie contraseña y revise sus métricas y actividad.

No puede solicitar equipos de otra facultad ni equipos fuera de los estados permitidos.

## 6. Escáner y etiquetas

### Android

1. Abra **Escáner**.
2. Conceda el permiso de cámara cuando se solicite.
3. Apunte la cámara a una etiqueta **Code128**. Se aceptan lecturas repetidas solo una vez durante una ventana de 2 segundos.
4. Si la cámara se deniega o falla, use el campo manual. Una lectura fuera de alcance no muestra datos del equipo.

### Windows

Use el campo manual o un lector USB configurado como teclado. Sitúe el cursor en el campo, escanee el código y pulse Intro si el lector no envía el terminador automáticamente. La prueba física del lector sigue pendiente.

### Web

La cámara requiere HTTPS o localhost y permiso del navegador. La implementación detecta `BarcodeDetector` y usa ZXing como respaldo. Sin cámara, siempre está disponible la entrada manual.

La impresión de etiquetas Code128 está implementada en la interfaz Web; el cliente Flutter no declara impresión física en esta versión.

## 7. Errores frecuentes

| Mensaje o situación | Qué hacer |
|---|---|
| Error de conexión | Compruebe HTTPS, DNS, red y que la API esté disponible; reintente manualmente. |
| Sesión expirada | Vuelva a iniciar sesión. |
| Acceso denegado (`403`) | No reintente con otra ruta; pida al administrador que revise rol, estado y facultad/cobertura. |
| No encontrado (`404`) | Verifique el código o identificador. El escáner no revela si un equipo fuera de alcance existe. |
| Conflicto (`409`) | Actualice la información y revise el cambio realizado por otra sesión antes de guardar. |
| Datos inválidos (`400`) | Corrija los campos señalados por el formulario. |
| Cámara no disponible | Revise permisos, HTTPS/localhost y use entrada manual. |
| Cambios tardíos | Espere el ciclo de 10 segundos o pulse Actualizar; confirme que el servidor no está caído. |

## 8. Respaldo de una operación

Antes de una entrega, devolución, cambio de estado, baja o cambio de contraseña:

1. Confirme equipo, solicitante, facultad y estado.
2. Espere la confirmación de guardado.
3. Actualice y compruebe el detalle o historial.
4. Si aparece un conflicto, no repita la acción a ciegas.

Para incidencias, registre fecha/hora, usuario, rol, pantalla, acción, código de equipo y mensaje exacto. **No adjunte contraseñas, tokens ni archivos de clave privada**.

## 9. Aceptación pendiente

Este manual describe el comportamiento implementado, no constituye aprobación del usuario. Los recorridos visuales autenticados de los tres roles están cubiertos por la suite E2E de Flutter Web con capturas en `DOCUMENTOS/capturas/flutter/`; faltan las pruebas físicas de Android, Windows USB y cámara Web, además de la aprobación formal.
