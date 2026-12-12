# Documentación de Control TI UNP

## Resumen para el administrador

Control TI centraliza el inventario, la custodia y las intervenciones de los
equipos por facultad. El panel Web de Django y la aplicación Flutter consultan
la misma API y la misma base de datos.

| Tarea | Dónde realizarla |
|---|---|
| Revisar equipos y su estado por facultad | Abrir **Panel**, consultar **Resumen por facultad** y filtrar el inventario. |
| Registrar un equipo | Abrir **Equipos → Nuevo equipo** y elegir una facultad activa. El alta corresponde al rol Administrador. |
| Entregar o devolver un equipo | Abrir **Asignaciones**. La entrega vincula un equipo operativo con un solicitante activo de su facultad. Registrar la devolución antes de dar de baja un equipo asignado. |
| Atender una falla | Revisar **Solicitudes**, asignar un técnico con cobertura y consultar el estado. La intervención con resultado **En reparación** cambia el estado del equipo. |
| Revisar las acciones en el sistema | Usar **Auditoría** para consultar actividad, sesiones y el detalle por usuario. El CSV exporta eventos de auditoría. |

## Referencias vigentes

| Necesidad | Documento |
|---|---|
| Conocer qué se comprobó y qué falta | [Plan de mejoras](../PLAN-MEJORAS.md#estado-de-la-entrega-vigente-12122026) |
| Revisar el modelo y los permisos por facultad | [Plan de facultades](../PLAN-FACULTADES.md#2-modelo-de-datos-vigente) y [actores](ACTORES-Y-ACTIVIDADES.md) |
| Usar el panel o la aplicación | [Manual Web](MANUAL-Frontend-TI.md) y [manual Flutter](MANUAL-USUARIO-FLUTTER.md) |
| Reproducir el esquema y los datos de la demo | [SQL de entrega](../ticontrol/database/README.md) |
| Consultar rutas, permisos y respuestas | [Contrato de la API](CONTRATO-API.md) |
| Publicar la demo y registrar evidencias | [Guía de Render](GUIA-INSTALACION-DISTRIBUCION.md#6-backend), [checklist](CHECKLIST-PRODUCCION.md) y [acta](ACTA-ACEPTACION.md) |
| Recuperar una base o volver a una versión estable | [Plan de soporte y reversión](PLAN-SOPORTE-REVERSION.md) |

## Documentos del diseño inicial

Los PDF de descripción y servidor web y los Word de comunicaciones y
diagramas conservan el planteamiento original del curso. El modelo vigente
está en el plan de facultades. El equipo y el solicitante tienen una
facultad, el técnico tiene coberturas y la asignación apunta a la cuenta
responsable. Para desplegar, usar las instrucciones de la guía de Render.
