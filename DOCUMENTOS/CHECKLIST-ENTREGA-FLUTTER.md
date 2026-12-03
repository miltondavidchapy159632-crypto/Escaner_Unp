# Plan de entrega por fases del cliente Flutter — Control TI UNP

**Fecha de corte:** 02/12/2026  
**Estado general:** fases 0 a 7 implementadas; la aceptación E2E local de Flutter Web aprobó 11 recorridos con capturas y métricas por rol. Quedan criterios de cámara Web autenticada, rotación/accesibilidad y volumen representativo, además de las pruebas físicas. La Fase 8 está preparada con build Web correcto y Android/Windows pendientes de requisitos externos; la Fase 9 está documentada, sin aprobación formal ni publicación productiva.  
**Documentos relacionados:** [Plan de arquitectura](PLAN-ARQUITECTURA-WEB-FLUTTER.md), [Contrato API v2.0](CONTRATO-API.md) y [Notas de versión](NOTAS-VERSION-3.0.0.md).

Cada fase incluye un objetivo, tareas verificables y criterios de salida. Las casillas marcadas ya están implementadas; las demás están pendientes.

---

## Resumen de fases

| Fase | Nombre | Resultado esperado | Dependencia |
|---|---|---|---|
| 0 | Base arquitectónica y conexión | Web y Flutter consumen el mismo backend con configuración segura. | Ninguna |
| 1 | Sincronización automática | Flutter refleja cambios de la web cada 10 segundos. | Fase 0 |
| 2 | Paginación y flujo del solicitante | Listados escalables y ciclo básico de solicitudes. | Fases 0 y 1 |
| 3 | Flujo del técnico | Mantenimientos y gestión de solicitudes. | Fase 2 |
| 4 | Administración completa | CRUD administrativo, asignaciones y devoluciones. | Fase 2 |
| 5 | Perfil, estadísticas y auditoría | Información personal, indicadores y trazabilidad. | Fases 3 y 4 |
| 6 | Escáner multiplataforma | Lectura real de códigos en Android, Windows y Web según alcance. | Fase 2 |
| 7 | Seguridad, pruebas y aceptación | Calidad y paridad funcional verificadas. | Todas las funcionales |
| 8 | Compilación y distribución | Paquetes de release y backend publicados. | Fase 7 |
| 9 | Documentación y entrega | Manuales, aceptación y soporte definidos. | Fase 8 |

Las fases 3, 4 y 6 pueden avanzar en paralelo cuando la Fase 2 estabilice los contratos de listados y solicitudes.

**Corte de implementación (02/12/2026):** Fases 0 a 7 implementadas en código; se aprobaron 11 pruebas E2E de Flutter Web sobre SQLite temporal, incluidas las métricas por rol. Siguen pendientes la cámara Web autenticada con y sin dispositivo, rotación/accesibilidad, el volumen representativo y las pruebas físicas. La Fase 8 tiene configuración de release y build Web; Android y Windows siguen bloqueados por SDK/Modo de desarrollador y firma organizacional. La Fase 9 cuenta con manuales y formatos, pero la aceptación formal, la URL productiva y la aprobación formal siguen pendientes.

---

# Fase 0 — Base arquitectónica y conexión

## Objetivo

Garantizar que la web y Flutter compartan datos mediante Django, sin acoplar una interfaz con la otra.

```text
Web existente ── cookie de sesión + CSRF ──┐
                                           ├── Django + DRF ── PostgreSQL
App Flutter ─── JWT Bearer + refresh ───────┘
```

- Django es la fuente de verdad del negocio, permisos y datos.
- La web mantiene sesión/CSRF; Flutter mantiene JWT.
- No se comparten cookies, tokens ni almacenamiento local.
- Los cambios aparecen en el otro cliente al consultar la API.
- Flutter no lee HTML de la web ni depende de que la web esté abierta.

## Arquitectura interna de Flutter

```text
flutter_prototipo/lib/
├── core/
│   ├── config/       # API_BASE_URL y ambientes
│   ├── network/      # Dio, interceptores y errores
│   ├── providers.dart
│   ├── router/       # GoRouter y guardias por rol
│   ├── storage/      # Tokens seguros
│   └── theme/        # Tema turquesa/esmeralda
├── features/
│   ├── auth/
│   ├── dashboard/
│   ├── equipos/
│   ├── escaner/
│   ├── asignaciones/
│   ├── mantenimiento/
│   ├── solicitudes/
│   ├── usuarios/
│   ├── facultades/
│   ├── perfil/
│   └── auditoria/
├── shared/
│   ├── models/
│   └── widgets/
└── main.dart
```

Flujo de datos:

```text
Pantalla → Provider Riverpod → Repository → Dio → Interceptor → API
                                                           │
Pantalla ← Provider actualizado ← Modelo ← JSON ← Serializer ┘
```

## Reglas que no cambian

- Las pantallas no llaman directamente a `Dio`.
- Los repositorios no deciden permisos; confían en el alcance del servidor.
- Roles desconocidos se rechazan sin asumir permisos.
- La facultad directa no se sustituye por nombres ni coberturas.
- No existe `Area`, `Empleado` ni `empleadoId`.
- Las nuevas asignaciones exigen un solicitante activo de la misma facultad.
- Las asignaciones históricas pueden tener `responsableId: null`.
- “Mis equipos” filtra por el responsable autenticado.
- Los filtros locales nunca amplían el alcance autorizado.
- No se rellenan con ceros campos omitidos en estadísticas por alcance.
- El cache es temporal en memoria; no se asume disponibilidad offline.
- Ningún refresco puede borrar información escrita en un formulario.
- Se mantiene el login actual y la paleta turquesa/esmeralda.

## Contrato API

- Base: `/api/`.
- JSON `camelCase`; fechas `YYYY-MM-DD`.
- Errores `detail` o por campo.
- Estados esperados: `200`, `201`, `204`, `400`, `401`, `403`, `404`, `409`.
- Access token: 20 minutos.
- Refresh token: 7 días con rotación y blacklist.
- Paginación con `page` y `pageSize`; máximo 100.
- Todo cambio de contrato exige actualizar OpenAPI y pruebas.

## Tareas

- [x] Definir Django como backend compartido.
- [x] Implementar autenticación JWT y almacenamiento seguro en Flutter.
- [x] Implementar refresh single-flight y reintento de petición.
- [x] Implementar router y guardias por rol.
- [x] Implementar expiración de sesión ante `401` definitivo.
- [ ] Seleccionar la URL HTTPS definitiva de la API.
- [x] Separar configuraciones de desarrollo, demo y producción.
- [x] Configurar `API_BASE_URL` por plataforma.
- [x] Aislar las E2E en SQLite/puerto 8123; rechazar 8000 y 8010 y conservar la demo persistente en 8010.
- [x] Configurar CORS solo para orígenes autorizados si Flutter Web usa otro dominio.
- [x] Implementar validación productiva de hosts, orígenes CSRF, HTTPS y cookies seguras.
- [ ] Validar que Android y Windows accedan a la URL del servidor.
- [x] Validar OpenAPI antes de cerrar cada cambio de contrato.
- [x] Preparar `flushexpiredtokens` en el arranque y cron diario externo opcional; la activación productiva requiere aprobación de costo.

## Criterios de salida

- [ ] Login funcional desde todas las plataformas objetivo.
- [x] Cada rol recibe únicamente los datos autorizados (API, guardias de ruta y E2E Web).
- [x] Flutter Web funciona con CORS bajo el origen aislado de aceptación.
- [x] Desarrollo, demo y producción no comparten configuración accidentalmente: defaults separados y `prod` exige `API_BASE_URL` HTTPS.
- [x] OpenAPI coincide con backend y clientes; 37 métodos/rutas de Flutter verificados.

---

# Fase 1 — Sincronización automática cada 10 segundos

## Objetivo

Reflejar cambios hechos en la web dentro de Flutter sin pulsar “Actualizar”.

Se usará **refresco periódico**, no WebSocket. El retraso esperado es de aproximadamente 10 segundos más el tiempo de la petición.

## Diseño

| Aspecto | Acuerdo |
|---|---|
| Intervalo | 10 segundos, configurable. |
| Pantallas | Panel, equipos, “Mis equipos”, asignaciones, solicitudes, mantenimientos y usuarios. |
| Formularios | No se refrescan durante edición o envío. |
| Segundo plano | Temporizador pausado. |
| Regreso a la app | Consulta inmediata. |
| Solapamiento | No se inicia otra petición si ya existe una en curso. |
| Carga visual | Datos anteriores e indicador discreto. |
| Error de red | Se conserva la última información válida. |
| `401` | Expiración de sesión mediante el interceptor existente. |
| Actualización manual | Se conserva. |
| WebSocket | Evolución futura, fuera de esta fase. |

## Tareas

- [x] Crear una utilidad o componente `AutoRefresh` reutilizable.
- [x] Invalidar los proveedores visibles cada 10 segundos.
- [x] Observar `AppLifecycleState`.
- [x] Refrescar inmediatamente al volver a `resumed`.
- [x] Evitar peticiones simultáneas.
- [x] Mantener scroll, filtros, selecciones y texto.
- [x] Mostrar la hora de la última actualización exitosa.
- [x] No usar spinner de pantalla completa en cada ciclo.
- [x] Invalidar estadísticas relacionadas cuando corresponda.
- [x] Añadir pruebas con tiempo simulado.

## Criterios de salida

- [x] Un equipo modificado en la web se actualiza en Flutter dentro del ciclo (E2E 05).
- [x] Una solicitud modificada por un técnico aparece actualizada al solicitante (E2E 03).
- [x] No hay peticiones periódicas en segundo plano.
- [x] Un formulario abierto no pierde información.
- [x] Una petición lenta no genera consultas duplicadas.
- [x] Un fallo de red no elimina los datos visibles.
- [x] La actualización manual sigue disponible.

---

# Fase 2 — Paginación y flujo del solicitante

## Objetivo

Preparar listados para volumen real y completar el ciclo del solicitante.

## Paginación

- [x] Crear `Pagina<T>` con `count`, `next`, `previous` y `results`.
- [x] Enviar `page` y `pageSize`.
- [x] Respetar el máximo de 100 elementos.
- [x] Implementar carga inicial, actualización y páginas siguientes.
- [x] Conservar filtros al cambiar de página.
- [x] Tratar página fuera de rango como `404`.
- [x] Tratar filtro enumerado inválido como `400`.
- [x] Evitar cargar catálogos completos para selectores.
- [x] Aplicar a equipos, asignaciones, mantenimientos, solicitudes, usuarios y auditoría cuando exista.

## Solicitante

- [x] Mantener inventario y ficha limitados a su facultad.
- [x] Mantener “Mis equipos” limitado al responsable autenticado.
- [x] Implementar `GET/POST /api/solicitudes/`.
- [x] Implementar `GET /api/solicitudes/<id>/`.
- [x] Validar equipo, facultad y solicitud activa.
- [x] Mostrar estado, prioridad y fecha de seguimiento.
- [x] Manejar errores `400`, `403`, `404` y `409`.
- [x] Refrescar automáticamente la lista y el detalle de solicitudes.

## Criterios de salida

- [x] Un solicitante crea una solicitud válida.
- [x] No puede solicitar equipos fuera de su facultad.
- [x] No puede consultar solicitudes ajenas.
- [x] Los listados no cargan todo el inventario de una sola vez.
- [x] Los filtros y la paginación funcionan juntos.

---

# Fase 3 — Flujo del técnico

## Objetivo

Permitir que el técnico registre mantenimientos y gestione solicitudes dentro de sus coberturas.

## Mantenimientos

- [x] Implementar `POST /api/mantenimientos/`.
- [x] Implementar `GET /api/mantenimientos/<id>/`.
- [x] Registrar equipo, técnico, fecha, tipo, descripción y resultado.
- [x] Mostrar intervenciones propias o registradas por el técnico.
- [x] Diferenciar técnico ejecutor de usuario registrador.
- [x] Aplicar filtros `search`, `tipo`, `resultado`, `tecnico` y `facultad`.
- [x] Mantener el contrato actual: no hay `PATCH` de mantenimiento.

## Solicitudes

- [x] Implementar `PATCH /api/solicitudes/<id>/`.
- [x] Tomar solicitudes pendientes dentro de la cobertura.
- [x] Asignar técnico cuando corresponda.
- [x] Cambiar estado, resolver y cancelar según permisos.
- [x] Impedir acciones sobre solicitudes fuera de alcance.
- [x] Mostrar errores de conflicto `409` sin duplicar acciones.

## Criterios de salida

- [x] El técnico registra un mantenimiento válido en un recorrido de aceptación (E2E 03).
- [x] Solo ve y modifica solicitudes de sus facultades (E2E 03 y pruebas de alcance).
- [x] Solo ve intervenciones propias o registradas por él (pruebas de alcance del backend).
- [x] Una solicitud asignada no se pierde tras el refresco automático (E2E 03).

---

# Fase 4 — Administración completa

## Objetivo

Completar las operaciones administrativas que hoy existen en la web.

## Facultades y técnicos

- [x] `GET/POST /api/facultades/`.
- [x] `GET/PATCH/PUT /api/facultades/<id>/`.
- [x] Activar y desactivar facultades.
- [x] `GET /api/tecnicos/`.
- [x] Selector de técnicos según facultad.

## Equipos

- [x] `POST /api/equipos/`.
- [x] `GET/PATCH/PUT /api/equipos/<codigo>/`.
- [x] `GET /api/equipos/disponibles/`.
- [x] Validar facultad obligatoria.
- [x] Bloquear ediciones incompatibles con asignaciones activas.
- [x] Mantener paginación y filtros por tipo/facultad.

## Asignaciones

- [x] `GET /api/asignaciones/<id>/`.
- [x] `POST /api/asignaciones/<id>/devolver/`.
- [x] Formulario de devolución con fecha y observaciones.
- [x] Validar mismo facultad para nuevas asignaciones.
- [x] Manejar conflictos `409`.
- [x] Conservar soporte para asignaciones históricas sin cuenta asociada.

## Usuarios

- [x] `POST /api/usuarios/`.
- [x] `GET /api/usuarios/<username>/`.
- [x] `PATCH /api/usuarios/<username>/`.
- [x] Gestionar rol, estado, contraseña, facultad y coberturas.
- [x] Filtrar por búsqueda, rol y facultad.
- [x] Mantener el filtro de solicitantes en el servidor.

## Criterios de salida

- [x] El administrador completa altas y ediciones sin usar la web en un recorrido de aceptación (E2E 02).
- [x] Una asignación se crea y se devuelve correctamente (E2E 02).
- [x] No se puede asignar a un solicitante de otra facultad (pruebas de API y reglas de negocio).
- [x] Un usuario inactivo no aparece como disponible para asignación (pruebas de API).
- [x] Las operaciones administrativas quedan registradas por el backend (auditoría E2E 02).

---

# Fase 5 — Perfil, estadísticas y auditoría

## Objetivo

Incorporar la información personal, los indicadores por alcance y la trazabilidad administrativa.

## Perfil

- [x] `GET /api/perfil/`.
- [x] `PATCH /api/perfil/`.
- [x] Mostrar facultad, coberturas, métricas y actividad.
- [x] Editar nombre y correo.
- [x] `POST /api/auth/password/`.
- [x] Validar contraseña actual, nueva y confirmación.
- [x] Probar revocación de tokens después del cambio.

## Estadísticas

- [x] Completar el modelo de `GET /api/estadisticas/`.
- [x] Diferenciar `administrador`, `tecnico` y `solicitante`.
- [x] Implementar `GET /api/estadisticas/facultades/`.
- [x] No inventar campos ausentes por alcance.
- [x] Refrescar indicadores con el ciclo automático.

## Auditoría

- [x] `GET /api/auditoria/`.
- [x] Filtros por usuario, acción, módulo y fecha.
- [x] Paginación.
- [x] Acceso exclusivo para administrador.

## Criterios de salida

- [x] Cada rol actualiza sus datos personales en un recorrido de aceptación (E2E 04).
- [x] El cambio de contraseña invalida los tokens anteriores.
- [x] Cada panel muestra únicamente métricas de su alcance en un recorrido de aceptación (E2E 01).
- [x] La auditoría permite reconstruir acciones administrativas en un recorrido de aceptación (E2E 02).

---

# Fase 6 — Escáner multiplataforma

## Objetivo

Reemplazar la simulación por lectura real de códigos y mantener entrada manual como respaldo.

## Android

- [x] Integrar `mobile_scanner` con Code128.
- [x] Agregar permiso `CAMERA`.
- [x] Solicitar permiso en tiempo de ejecución.
- [x] Conectar `onDetect` con la búsqueda de ficha.
- [x] Evitar lecturas duplicadas.
- [x] Manejar cámara negada o no disponible.
- [ ] Probar en dispositivo físico.

## Windows

- [x] Entrada manual.
- [x] Lector USB que se comporte como teclado.
- [x] Mantener el foco del campo manual al abrir la pantalla.
- [ ] Probar el lector USB físico sin interferir con otros campos.

## Web

- [x] Decidir si la cámara forma parte de la entrega.
- [x] Requerir HTTPS o localhost.
- [x] Solicitar permisos del navegador.
- [x] Mantener entrada manual.

## Común

- [x] Consultar `GET /api/escaner/<codigo>/`.
- [x] Diferenciar equipo inexistente de equipo fuera de alcance sin revelar información.
- [x] Revisar el estado antes de ofrecer acciones.
- [x] Decidir si se imprimirán o compartirán etiquetas Code128: no se simula impresión en esta versión.

## Criterios de salida

- [x] Un código válido abre la ficha correcta mediante entrada manual.
- [x] Un código fuera de facultad no expone información.
- [ ] Un error de cámara ofrece una alternativa usable en un dispositivo físico.
- [ ] El lector USB no interrumpe otros campos en una prueba física.

---

# Fase 7 — Seguridad, pruebas y aceptación

## Objetivo

Verificar que la aplicación sea segura, consistente y cumpla la paridad con la web.

## Seguridad

- [x] HTTPS obligatorio en release.
- [x] Tokens fuera de `SharedPreferences`, logs y analítica.
- [x] Revisar límites del almacenamiento seguro en Flutter Web: WebCrypto + `localStorage`, sin respaldo hardware y con riesgo residual de XSS.
- [x] CORS restringido a orígenes autorizados.
- [x] Cookies seguras y hosts permitidos validados en producción.
- [x] Revocación por logout y cambio de contraseña.
- [x] Pruebas de intento de ampliación de alcance.
- [x] Ejecutar `check_production`.
- [x] Decidir visibilidad de `/api/docs/`, `/api/redoc/` y `/api/schema/`: ocultas por defecto y activación explícita.
- [x] Revisar dependencias y licencias directas; avisos nativos/binarios pendientes documentados en [Licencias](LICENCIAS-DEPENDENCIAS.md).

## Pruebas automáticas

- [x] Modelos y serialización.
- [x] Refresh concurrente.
- [x] `401` después del refresh.
- [x] Refresh inválido o revocado.
- [x] Login por usuario y correo.
- [x] Router y menús por rol.
- [x] Paginación y filtros.
- [x] Estadísticas por `alcance`.
- [x] Formularios y validaciones.
- [x] Errores `400`, `401`, `403`, `404`, `409`.
- [x] Refresco de 10 segundos y ciclo de vida.
- [x] Conservación de formularios y scroll.
- [x] Escáner manual, normalización y supresión de duplicados; cámara Web cubierta por E2E sintética. Cámara física pendiente.
- [x] Integración autenticada Flutter Web para los tres roles y propagación de un cambio externo al perfil en 10 segundos.
- [x] Aceptación E2E de Flutter Web con 11 recorridos Playwright, capturas y build verificado (02/12/2026).

## Paridad web ↔ Flutter

- [x] Login y perfil.
- [x] Administrador global.
- [x] Técnico por coberturas.
- [x] Solicitante por facultad directa.
- [x] Asignación válida e inválida.
- [x] Asignación histórica sin cuenta.
- [x] “Mis equipos”.
- [x] Solicitud de equipo no asignado.
- [x] Mantenimiento propio o registrado.
- [x] Escáner dentro y fuera de alcance.
- [x] Cambios visibles desde ambos clientes en un recorrido autenticado de extremo a extremo (E2E 05).
- [x] Paginación y errores consistentes.

## Pruebas de plataforma

- [ ] Android en emulador y dispositivo físico.
- [ ] Windows con USB y entrada manual.
- [ ] Chrome/Edge con cámara y sin cámara en una sesión autenticada.
- [x] Pantallas pequeñas, tabletas y escritorio en aceptación visual automatizada (E2E 05).
- [ ] Rotación, teclado, foco y accesibilidad.
- [x] Red lenta, intermitente y sin conexión (E2E 05).
- [ ] Volumen representativo de datos.

## Comandos de verificación

```bash
cd ticontrol
python manage.py makemigrations --check --dry-run
python manage.py check
python manage.py test
python manage.py spectacular --file /tmp/schema.yaml --validate
cd ..
python ticontrol/scripts/check_flutter_api_parity.py
```

```bash
cd flutter_prototipo
flutter analyze
flutter test
flutter build web --release --dart-define=APP_ENV=prod --dart-define=API_BASE_URL=https://<dominio>/api/
```

```bash
npm run test:e2e:isolated
npm run test:flutter:isolated
python ticontrol/scripts/run_flutter_e2e.py
```

Las E2E web usan SQLite temporal y el puerto 8123; nunca deben apuntar a 8000 (datos reales) ni 8010 (demo persistente). La aceptación Flutter Web usa SQLite temporal, API en 8124 y build estático en 8130 con Playwright/Edge; `--skip-build` reutiliza el build compilado con `API_BASE_URL` verificado. La integración Flutter con WebDriver usa además 4444 y requiere un driver compatible. Ningún recorrido elimina la demo persistente.

## Criterios de salida

- [x] Análisis y pruebas locales sin fallos.
- [x] No existen brechas de autorización conocidas en la suite automatizada.
- [x] Los tres roles aprueban sus recorridos principales en la interfaz Flutter (E2E 01, 03 y 04).
- [x] Los cambios se propagan correctamente entre clientes en aceptación autenticada (E2E 05).

---

# Fase 8 — Compilación y distribución

## Objetivo

Generar artefactos instalables y publicar el backend y los clientes.

## Android

- [x] Definir nombre y versión (`3.0.0+3`).
- [x] Confirmar bundle ID `pe.edu.unp.ticontrol`.
- [x] Configurar icono y metadatos; pantalla de inicio nativa por revisar.
- [x] Configurar permisos y política de red.
- [ ] Generar y resguardar keystore organizacional.
- [ ] Firmar AAB/APK.
- [ ] Ejecutar `flutter build appbundle --release`.
- [ ] Probar instalación y actualización.
- [ ] Preparar ficha y privacidad si se publica en Play Store.

## Windows

- [x] Icono y metadatos.
- [ ] Firma si la organización lo requiere.
- [ ] Generar MSIX o ejecutable acordado.
- [ ] Probar instalación en Windows limpio.
- [x] Documentar requisitos.

## Web

- [ ] Compilar con API de producción.
- [ ] Publicar `build/web/`.
- [x] Configurar fallback a `index.html`.
- [x] HTTPS y cabeceras de seguridad preparadas.
- [x] Revisar caché y service worker.
- [x] Probar CORS si corresponde (E2E local 01 y origen aislado 8130).

## Backend

- [x] Definir el orden de migraciones antes del cliente.
- [x] Validar OpenAPI y `check_production`.
- [x] Configurar y probar restauración de backups del esquema actual en un entorno PostgreSQL temporal aislado.
- [x] No ejecutar `seed_demo` en producción.
- [x] Cambiar o eliminar credenciales demo antes de producción.
- [ ] Confirmar capacidad del plan de base de datos.
- [x] Definir monitoreo y alertas.
- [ ] Configurar y probar el monitoreo contratado.
- [ ] Decidir si Render free será solo demo o si se requiere infraestructura productiva.

## Criterios de salida

- [ ] Android, Windows y Web se instalan o despliegan.
- [ ] Los paquetes quedan firmados cuando corresponda.
- [ ] La API productiva responde por HTTPS.
- [x] Existe un respaldo restaurable del esquema actual verificado en entorno aislado.
- [x] Un rollback de versión está definido.

---

# Fase 9 — Documentación y entrega

## Objetivo

Entregar el sistema con instrucciones, aceptación y soporte.

- [x] Manual de usuario por rol: [MANUAL-USUARIO-FLUTTER.md](MANUAL-USUARIO-FLUTTER.md).
- [x] Manual de instalación y actualización: [GUIA-INSTALACION-DISTRIBUCION.md](GUIA-INSTALACION-DISTRIBUCION.md).
- [x] Instrucciones de `API_BASE_URL` en la guía de instalación.
- [x] Guía de red, permisos y solución de problemas: [GUIA-RED-PERMISOS.md](GUIA-RED-PERMISOS.md).
- [x] Notas de versión: [NOTAS-VERSION-3.0.0.md](NOTAS-VERSION-3.0.0.md).
- [x] Inventario de credenciales y responsables fuera del repositorio: [INVENTARIO-ENTREGA.md](INVENTARIO-ENTREGA.md).
- [x] Acta de aceptación: [ACTA-ACEPTACION.md](ACTA-ACEPTACION.md).
- [x] Plan de soporte y reversión: [PLAN-SOPORTE-REVERSION.md](PLAN-SOPORTE-REVERSION.md).
- [ ] Aprobación formal de usuarios responsables.

## Definición de terminado global

- [x] No usa datos mock en producción.
- [x] Cubre las operaciones necesarias para los tres roles.
- [x] Consume únicamente el contrato aprobado.
- [x] Usa paginación en listados grandes.
- [x] Refleja cambios de la web cada 10 segundos.
- [ ] Tiene escáner funcional validado en las plataformas acordadas.
- [x] Maneja sesión, errores y alcance correctamente.
- [ ] Aprueba análisis, pruebas y todas las compilaciones objetivo.
- [ ] Se prueba en dispositivos reales.
- [ ] Se comunica con el backend desplegado.
- [ ] Cuenta con paquetes firmados, manual, respaldo y soporte aprobados.

---

# Apéndice A — Estado actual del cliente Flutter

## Implementado

- [x] Proyecto Android, Windows y Web.
- [x] JWT, almacenamiento seguro, refresh y blacklist.
- [x] Router por rol.
- [x] Modelos y repositorios principales.
- [x] Login, restauración y logout.
- [x] URL de API configurable en la app y detección del servidor en la red local; un cambio de IP no obliga a recompilar.
- [x] Panel, inventario y ficha.
- [x] “Mis equipos”.
- [x] Listado, creación, detalle y devolución de asignaciones.
- [x] Listados paginados de mantenimientos y solicitudes con alcance del servidor.
- [x] Creación y detalle de solicitudes; toma, asignación y transiciones por rol.
- [x] Creación y detalle de mantenimientos con filtros por alcance.
- [x] CRUD de facultades, equipos y usuarios con filtros y selectores.
- [x] Perfil editable, cambio de contraseña y revocación de tokens.
- [x] Estadísticas por rol y estadísticas comparativas de facultades.
- [x] Auditoría administrativa paginada y filtrable.
- [x] Actualización automática cada 10 segundos en panel y listados.
- [x] Escáner Code128 real con entrada manual y lector USB como respaldo.
- [x] Errores normalizados y roles inválidos rechazados.
- [x] Validación por facultad directa.
- [x] Filtro de solicitantes en el servidor.
- [x] Pruebas unitarias, de red, router, widgets y escáner manual.

## Verificación local del corte (02/12/2026)

- `flutter analyze`: sin incidencias.
- `flutter test`: 60 pruebas aprobadas.
- `flutter build web --release` con `APP_ENV=demo` y `API_BASE_URL=http://127.0.0.1:8124/api/`: correcto. El runner comprueba que la URL quede embebida en `main.dart.js`.
- Detección local verificada desde el PC: `ServerDiscovery` encontró `http://192.168.100.10:8010/api/`, confirmó `/health/` de la IP actual y descartó la IP anterior.
- `python manage.py test`: 171 pruebas aprobadas; base de prueba aislada y sin cambios en datos reales.
- `python manage.py makemigrations --check --dry-run`: sin cambios.
- `python manage.py check`: sin incidencias.
- `python manage.py spectacular --file <temporal> --validate`: esquema OpenAPI válido.
- `python ticontrol/scripts/check_flutter_api_parity.py`: 37 métodos/rutas de Flutter presentes en OpenAPI.
- `npm run test:e2e:isolated`: 10 pruebas Playwright aprobadas contra SQLite temporal en el puerto 8123; base eliminada al terminar.
- `python ticontrol/scripts/run_flutter_e2e.py`: 11 pruebas Playwright de Flutter Web aprobadas con Edge, SQLite temporal, API en 8124 y build estático en 8130. Capturas actualizadas en `DOCUMENTOS/capturas/flutter/`.
- La aceptación automatizada cubre login y métricas por rol, CORS, alta/edición/asignación/devolución/auditoría, ciclo de solicitud, escáner manual con alcance por facultad, perfil, cambio de contraseña, sincronización web→Flutter, tamaños de pantalla y fallos de red.
- Respaldo/restauración validado en un esquema temporal: 19 tablas, 65 restricciones, 67 índices y conteos de datos coincidentes. Evidencia: `ticontrol/backups/ticontrol-20261129T125629Z.dump`, 72,2 KiB, SHA-256 `cbbf85641de1b3f7c7df8f6f1dac4fc1e70fb5e053b718f592e80b1b43fee6bc`.
- La limpieza de refresh tokens vencidos y su blacklist tiene prueba automatizada; el cron opcional está documentado en `render.cron.example.yaml` y su ejecución requiere un plan pago.
- `git diff --check`: sin errores de espacios o conflictos de marcado.
- `flutter build apk --debug`: bloqueado por ausencia de Android SDK. La compilación Android y la prueba de cámara física quedan pendientes.
- `flutter build windows --release`: bloqueado por ausencia del workload C++ de Visual Studio y porque Windows exige el Modo de desarrollador para crear enlaces simbólicos. No se modificó esa configuración del sistema.
- El APK con la URL configurable y la detección local se compila en GitHub Actions al publicar `main`.

## Documentación de entrega

- [Manual de usuario por rol](MANUAL-USUARIO-FLUTTER.md).
- [Instalación, compilación y distribución](GUIA-INSTALACION-DISTRIBUCION.md).
- [Red, permisos y solución de problemas](GUIA-RED-PERMISOS.md).
- [Notas de versión](NOTAS-VERSION-3.0.0.md).
- [Inventario de entrega y custodios](INVENTARIO-ENTREGA.md).
- [Acta de aceptación](ACTA-ACEPTACION.md).
- [Soporte y reversión](PLAN-SOPORTE-REVERSION.md).
- [Licencias y avisos](LICENCIAS-DEPENDENCIAS.md).

## Pendiente o parcial

- [ ] Compilación Android con SDK, keystore organizacional y prueba de cámara en dispositivo físico.
- [ ] Compilación Windows con workload C++ de Visual Studio, Modo de desarrollador y prueba de lector USB físico.
- [ ] Pruebas de cámara Web autenticada en Chrome/Edge con y sin cámara, rotación/teclado/accesibilidad y volumen representativo.
- [x] Recorridos autenticados automatizados de administrador, técnico y solicitante con capturas; la firma formal del acta sigue pendiente.
- [ ] Configuración productiva, URL HTTPS y credenciales definitivas.
- [ ] Publicación del backend y de la Web; pruebas de actualización de Android/Windows.
- [x] Respaldo y restauración verificados con el esquema actual en una base temporal.
- [ ] Avisos de licencias nativos/binarios y licencia propia del proyecto.
- [x] Script de limpieza y blueprint opcional de cron definidos, con prueba de limpieza aprobada; la ejecución periódica en Render requiere plan pago.
- [ ] Activación productiva de monitoreo y respaldos.
- [ ] Aprobación formal mediante acta.

---

# Apéndice B — Cobertura de endpoints por fase

| Área | Endpoints | Fase |
|---|---|---|
| Autenticación | `POST /api/auth/token/`, `refresh/`, `blacklist/`; `GET /api/auth/me/` | 0 |
| Perfil | `GET/PATCH /api/perfil/`; `POST /api/auth/password/` | 5 |
| Facultades | `GET/POST /api/facultades/`; `GET/PATCH/PUT /api/facultades/<id>/` | 4 |
| Técnicos | `GET /api/tecnicos/` | 4 |
| Equipos | `GET/POST /api/equipos/`; `GET/PATCH/PUT /api/equipos/<codigo>/`; `GET /api/equipos/disponibles/` | 2 y 4 |
| Escáner | `GET /api/escaner/<codigo>/` | 6 |
| Asignaciones | `GET/POST /api/asignaciones/`; `GET /api/asignaciones/<id>/`; `POST /api/asignaciones/<id>/devolver/` | 2 y 4 |
| Mis equipos | `GET /api/mis-equipos/` | 1 y 2 |
| Mantenimientos | `GET/POST /api/mantenimientos/`; `GET /api/mantenimientos/<id>/` | 3 |
| Solicitudes | `GET/POST /api/solicitudes/`; `GET/PATCH /api/solicitudes/<id>/` | 2 y 3 |
| Estadísticas | `GET /api/estadisticas/`; `GET /api/estadisticas/facultades/` | 5 |
| Usuarios | `GET/POST /api/usuarios/`; `GET/PATCH /api/usuarios/<username>/` | 4 |
| Auditoría | `GET /api/auditoria/` | 5 |

**Nota:** el contrato actual no incluye `PATCH` de mantenimientos. Si se requiere editar intervenciones, primero deben definirse reglas de rol y auditoría en backend.
