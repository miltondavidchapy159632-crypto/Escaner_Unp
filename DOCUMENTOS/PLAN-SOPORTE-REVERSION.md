# Plan de soporte y reversión

**Versión:** 3.0.0+3  
**Fecha:** 02/12/2026  
**Propietario del procedimiento:** __________  
**Contacto de escalamiento:** __________

## 1. Objetivo y límites

Restaurar el servicio y los datos ante una falla sin ocultar pérdidas ni modificar infraestructura compartida sin autorización. Este plan es un procedimiento propuesto; la organización debe aprobar responsables, ventanas, RPO/RTO y ejecutar ensayos antes de darlo por operativo.

## 2. Respaldos

### Copia local verificable

Con Docker Compose y el servicio `db` activo, desde `ticontrol/`:

```bash
python scripts/backup_restore.py backup
python scripts/backup_restore.py verify
```

El script crea un dump custom de PostgreSQL y su SHA-256. La verificación restaura en una base temporal, compara filas de las tablas de negocio, migraciones y estructura, y elimina la base temporal al terminar.

Para ensayar sin tocar la base habitual, indique la base de origen en ambos pasos:

```bash
python scripts/backup_restore.py backup --database ticontrol_ensayo
python scripts/backup_restore.py verify --database ticontrol_ensayo
```

No ejecutar `verify` como sustituto de una restauración productiva: su propósito es comprobar que el archivo sirve.

Ensayo local del 29/11/2026 sobre una base temporal con el esquema actual: dump de 72,2 KiB, SHA-256 `cbbf85641de1b3f7c7df8f6f1dac4fc1e70fb5e053b718f592e80b1b43fee6bc`, restauración con `facultades=14`, `usuarios=9`, `equipos=140`, `asignaciones=5`, `mantenimientos=6` y `solicitudes_mantenimiento=1`; estructura de 19 tablas, 65 restricciones y 67 índices. La base temporal se eliminó al finalizar. Una repetición aislada del 30/11/2026 produjo el dump de 72,1 KiB con SHA-256 `01439b55ed6d4fc4d126a1d720455681b8355a70d89bc2782e1220c39da67573` y los mismos conteos.

### Limpieza de tokens JWT

Los refresh tokens vencidos y sus entradas de blacklist se eliminan con:

```bash
python manage.py flushexpiredtokens
```

El blueprint [`render.yaml`](../render.yaml) ejecuta la limpieza al arrancar cada despliegue, después de las validaciones y antes de Gunicorn. No crea recursos de pago. Para una limpieza diaria aunque no haya despliegues, [`render.cron.example.yaml`](../render.cron.example.yaml) contiene un blueprint opcional con cron a las 03:15 UTC (22:15 en America/Bogota); requiere aprobación previa del plan Render `0.5c-512mb` y reemplaza, no se suma, a `render.yaml`.

En una instalación Docker Compose con servicio `web`, la misma tarea puede ejecutarse desde el programador autorizado del servidor:

```bash
docker compose run --rm -T web python manage.py flushexpiredtokens
```

En Windows puede usarse el Programador de tareas con la misma acción y credenciales restringidas. Registrar hora, código de salida y resultado; una limpieza fallida no debe impedir autenticar usuarios, pero sí debe generar aviso. La ejecución real del cron productivo queda pendiente de la cuenta Render y de la aprobación de costo.

La prueba `LimpiezaTokensApiTests` verifica que la tarea elimina tokens vencidos y conserva los vigentes; se ejecutó dentro de la suite Django de 171 pruebas del 02/12/2026.

### Programación propuesta

| Actividad | Frecuencia propuesta | Aprobación |
|---|---|---|
| Respaldo | Diario, fuera de horas pico | __________ |
| Verificación de restauración | Semanal | __________ |
| Copia fuera del proveedor | Semanal o según criticidad | __________ |
| Ensayo de recuperación completo | Trimestral y antes de cambios mayores | __________ |

En producción se recomienda respaldo administrado del proveedor o un trabajo externo con alertas. El plan gratuito de Render no garantiza backups automáticos. El script local usa Docker Compose y no debe asumirse compatible con la administración interna de Render sin adaptarlo y probarlo.

### Retención y métricas

- RPO aprobado: __________.
- RTO aprobado: __________.
- Retención: __________.
- Almacenamiento cifrado y acceso restringido: __________.
- Última verificación: __________.
- Responsable de revisar fallos: __________.

Conservar fecha, tamaño, SHA-256, base de origen y resultado. Nunca conservar credenciales dentro del dump compartido o del inventario.

## 3. Restauración productiva

La restauración exige autorización porque sobrescribe datos.

1. Declarar incidente y registrar hora de inicio, alcance y responsable.
2. Poner la aplicación en mantenimiento o impedir escrituras.
3. Crear un respaldo del estado actual, aunque esté dañado, para análisis y cumplimiento.
4. Confirmar archivo, SHA-256, fecha y que la restauración se ensayó en un ambiente aislado.
5. Estimar pérdida de datos desde el último respaldo hasta el incidente y obtener aprobación del negocio.
6. Restaurar con la herramienta del proveedor o un procedimiento PostgreSQL probado.
7. Ejecutar migraciones necesarias para alcanzar la versión compatible del backend.
8. Ejecutar `check`, `check --deploy --fail-level WARNING` y `check_production`.
9. Validar conteos, integridad referencial, login de los tres roles y una operación crítica.
10. Registrar hora de recuperación, pérdida efectiva e incidencias; habilitar escrituras.
11. Programar revisión posterior y actualizar el plan si falló algún paso.

Para recuperar una base operativa se usa su respaldo completo. Los SQL de
entrega reproducen el esquema vigente con los datos sintéticos de la demo en
una base de revisión. [SQL de entrega](../ticontrol/database/README.md)

## 4. Reversión de software

### Cliente Flutter

1. Detener distribución de la versión defectuosa.
2. Conservar evidencia, versión y hashes afectados.
3. Publicar de nuevo el último build Web compatible o retirar el release de la tienda según sus políticas.
4. Para Android/Windows, entregar el paquete anterior firmado con la misma clave/certificado.
5. Probar actualización, login, permisos y operaciones críticas.
6. No intentar borrar tokens locales mediante un downgrade; cerrar sesión y volver a autenticar si hay incompatibilidad.

### Backend

1. Confirmar que el cliente desplegado es compatible con la versión anterior.
2. Detener escrituras si la reversión implica migraciones o cambios de contrato.
3. Respaldar el estado actual.
4. Revertir el despliegue desde la herramienta del proveedor a la última versión estable conocida.
5. Si se añadieron columnas/tablas compatibles, la reversión de código puede dejarlas sin uso; no eliminarlas automáticamente.
6. No ejecutar `migrate zero` ni invertir migraciones destructivas como primer recurso.
7. Si los cambios de esquema son incompatibles, restaurar el respaldo previo solo con aprobación de pérdida de datos.
8. Ejecutar validaciones y recorridos antes de abrir tráfico.

## 5. Monitoreo mínimo

| Señal | Medio propuesto | Umbral/acción |
|---|---|---|
| `/health/` | Monitor externo HTTPS | Alerta si no responde 200 |
| Latencia/error 5xx | Logs y monitor del proveedor | Investigar tendencia y picos |
| Espacio de base | Métricas del proveedor | Alertar antes del 80 % |
| Respaldos | Resultado del trabajo y hash | Alertar si no hay copia diaria |
| Restauración | Resultado de `verify` | Bloquear declaración de recuperable si falla |
| Certificado TLS | Verificación de vigencia | Renovar antes del vencimiento |
| Login fallido | Logs y bloqueo persistente | Revisar ataques sin registrar contraseñas |

Los umbrales numéricos definitivos los define la organización. No incluir tokens ni contraseñas en alertas.

Comprobaciones manuales reproducibles:

```bash
curl --fail --silent --show-error https://<servidor>/health/
python manage.py flushexpiredtokens
python manage.py check --deploy --fail-level WARNING
python manage.py check_production
```

El monitor externo debe comprobar `/health/` por HTTPS, conservar el resultado y avisar ante respuestas no `200`, certificado inválido o ausencia de varias comprobaciones consecutivas. Las alertas de respaldo y limpieza deben revisar el resultado del trabajo, no solo que el proceso haya arrancado. La configuración del proveedor y el envío real de alertas requieren cuenta y responsables aprobados.

## 6. Diagnóstico de incidentes

| Síntoma | Comprobaciones | Acción segura |
|---|---|---|
| Health no responde | Servicio, logs, base, migraciones | Escalar; no reiniciar en loop |
| Login falla para todos | Conectividad, secreto, base, reloj TLS | Comparar cambios recientes |
| `401` constante | Refresh revocado, versión de token, hora | Cerrar sesión y autenticar |
| `403` inesperado | Rol, estado, facultad/cobertura | Revisar cuenta; no ampliar permisos a ciegas |
| `409` | Otra sesión cambió el registro | Actualizar y revisar antes de repetir |
| Web no carga assets | Build, rutas, caché, service worker | Publicar build completo y purgar caché |
| Cámara falla | HTTPS, permiso, dispositivo | Usar entrada manual |
| USB escribe en otro campo | Foco y configuración del lector | Enfocar campo manual y probar en aislado |

## 7. Niveles de soporte

| Nivel | Responsable | Alcance |
|---|---|---|
| 1 | Mesa de ayuda/área usuaria | Acceso, red básica, reproducción y captura sin secretos |
| 2 | Administrador del sistema | Cuentas, permisos, logs, configuración y respaldos |
| 3 | Equipo técnico del software | Defectos, migraciones, compatibilidad y releases |
| 4 | Proveedor/infraestructura | DNS, TLS, base, hosting y disponibilidad |

Tiempos de respuesta y solución aprobados: __________.

## 8. Cierre y mejora

Cada incidente debe registrar cronología, impacto, causa, acciones, pérdida de datos, responsables y lecciones aprendidas. Actualizar el inventario, los runbooks y las pruebas de regresión afectadas. Una reversión no cierra el incidente hasta validar datos, permisos y operaciones de los tres roles.
