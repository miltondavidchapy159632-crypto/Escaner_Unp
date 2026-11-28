--
-- ADVERTENCIA: datos históricos anteriores al refactor de facultades y responsables.
-- NO restaurar como seed vigente. Usar manage.py seed_demo en un entorno aislado.
-- Véase database/README.md.
--
-- PostgreSQL database dump
--


-- Dumped from database version 16.15
-- Dumped by pg_dump version 16.15

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- Data for Name: areas; Type: TABLE DATA; Schema: public; Owner: -
--

INSERT INTO public.areas (id, creado_en, actualizado_en, nombre, activo) VALUES (1, '2026-10-26 14:31:31.785857+00', '2026-10-26 14:31:31.785888+00', 'Matemáticas', true);
INSERT INTO public.areas (id, creado_en, actualizado_en, nombre, activo) VALUES (2, '2026-10-26 14:31:31.789956+00', '2026-10-26 14:31:31.789971+00', 'Secretaría', true);
INSERT INTO public.areas (id, creado_en, actualizado_en, nombre, activo) VALUES (3, '2026-10-26 14:31:31.792639+00', '2026-10-26 14:31:31.792646+00', 'Ciencias', true);
INSERT INTO public.areas (id, creado_en, actualizado_en, nombre, activo) VALUES (4, '2026-10-26 14:31:31.795089+00', '2026-10-26 14:31:31.795095+00', 'Biblioteca', true);
INSERT INTO public.areas (id, creado_en, actualizado_en, nombre, activo) VALUES (5, '2026-10-26 14:31:31.797099+00', '2026-10-26 14:31:31.797115+00', 'TI', true);


--
-- Data for Name: empleados; Type: TABLE DATA; Schema: public; Owner: -
--

INSERT INTO public.empleados (id, creado_en, actualizado_en, nombres, apellidos, documento, cargo, email, activo, area_id) VALUES (1, '2026-10-26 14:31:32.388712+00', '2026-10-26 14:31:32.388731+00', 'Juan', 'Pérez', '10000001', 'Docente', 'juan.perez@ticontrol.local', true, 1);
INSERT INTO public.empleados (id, creado_en, actualizado_en, nombres, apellidos, documento, cargo, email, activo, area_id) VALUES (2, '2026-10-26 14:31:32.391912+00', '2026-10-26 14:31:32.391921+00', 'María', 'Torres', '10000002', 'Administrativa', 'maria.torres@ticontrol.local', true, 2);
INSERT INTO public.empleados (id, creado_en, actualizado_en, nombres, apellidos, documento, cargo, email, activo, area_id) VALUES (3, '2026-10-26 14:31:32.394195+00', '2026-10-26 14:31:32.394205+00', 'Carlos', 'Ruiz', '10000003', 'Docente', 'carlos.ruiz@ticontrol.local', true, 3);
INSERT INTO public.empleados (id, creado_en, actualizado_en, nombres, apellidos, documento, cargo, email, activo, area_id) VALUES (4, '2026-10-26 14:31:32.396774+00', '2026-10-26 14:31:32.396786+00', 'Ana', 'López', '10000004', 'Administrativa', 'ana.lopez@ticontrol.local', true, 4);
INSERT INTO public.empleados (id, creado_en, actualizado_en, nombres, apellidos, documento, cargo, email, activo, area_id) VALUES (5, '2026-10-26 14:31:32.399261+00', '2026-10-26 14:31:32.399273+00', 'Luis', 'García', '10000005', 'Soporte', 'luis.garcia@ticontrol.local', true, 5);


--
-- Data for Name: equipos; Type: TABLE DATA; Schema: public; Owner: -
--

INSERT INTO public.equipos (id, creado_en, actualizado_en, codigo_identificacion, tipo, marca, modelo, numero_serie, fecha_adquisicion, estado, ubicacion, observaciones) VALUES (1, '2026-10-26 14:31:32.404332+00', '2026-10-26 14:31:32.404346+00', 'TI-LAP-001', 'LAPTOP', 'Lenovo', 'ThinkPad E14', 'SN-LAP-1001', '2023-03-15', 'OPERATIVO', 'Laboratorio de TI', 'Equipo asignado al docente Juan Pérez.');
INSERT INTO public.equipos (id, creado_en, actualizado_en, codigo_identificacion, tipo, marca, modelo, numero_serie, fecha_adquisicion, estado, ubicacion, observaciones) VALUES (2, '2026-10-26 14:31:32.409007+00', '2026-10-26 14:31:32.409023+00', 'TI-LAP-002', 'LAPTOP', 'HP', 'ProBook 450', 'SN-LAP-1002', '2023-05-20', 'EN_REPARACION', 'Taller de TI', 'Pendiente cambio de batería.');
INSERT INTO public.equipos (id, creado_en, actualizado_en, codigo_identificacion, tipo, marca, modelo, numero_serie, fecha_adquisicion, estado, ubicacion, observaciones) VALUES (3, '2026-10-26 14:31:32.411161+00', '2026-10-26 14:31:32.411168+00', 'TI-PC-003', 'DESKTOP', 'Dell', 'OptiPlex 3080', 'SN-PC-2003', '2022-11-02', 'OPERATIVO', 'Secretaría', '');
INSERT INTO public.equipos (id, creado_en, actualizado_en, codigo_identificacion, tipo, marca, modelo, numero_serie, fecha_adquisicion, estado, ubicacion, observaciones) VALUES (4, '2026-10-26 14:31:32.413124+00', '2026-10-26 14:31:32.41314+00', 'TI-MON-004', 'MONITOR', 'Samsung', 'S24C310', 'SN-MON-3004', '2023-01-10', 'OPERATIVO', 'Biblioteca', '');
INSERT INTO public.equipos (id, creado_en, actualizado_en, codigo_identificacion, tipo, marca, modelo, numero_serie, fecha_adquisicion, estado, ubicacion, observaciones) VALUES (5, '2026-10-26 14:31:32.415384+00', '2026-10-26 14:31:32.415391+00', 'TI-IMP-005', 'IMPRESORA', 'Epson', 'EcoTank L3250', 'SN-IMP-4005', '2022-08-25', 'DADO_DE_BAJA', 'Almacén de baja', 'Costo de reparación superior al valor del equipo.');
INSERT INTO public.equipos (id, creado_en, actualizado_en, codigo_identificacion, tipo, marca, modelo, numero_serie, fecha_adquisicion, estado, ubicacion, observaciones) VALUES (6, '2026-10-26 14:31:32.417414+00', '2026-10-26 14:31:32.417423+00', 'TI-PRO-006', 'PROYECTOR', 'BenQ', 'MS560', 'SN-PRO-5006', '2023-09-01', 'OPERATIVO', 'Aula de Ciencias', '');
INSERT INTO public.equipos (id, creado_en, actualizado_en, codigo_identificacion, tipo, marca, modelo, numero_serie, fecha_adquisicion, estado, ubicacion, observaciones) VALUES (7, '2026-10-26 14:31:32.419825+00', '2026-10-26 14:31:32.419833+00', 'TI-LAP-007', 'LAPTOP', 'Acer', 'Aspire 5', 'SN-LAP-1007', '2024-02-12', 'OPERATIVO', 'Área de TI', '');
INSERT INTO public.equipos (id, creado_en, actualizado_en, codigo_identificacion, tipo, marca, modelo, numero_serie, fecha_adquisicion, estado, ubicacion, observaciones) VALUES (8, '2026-10-26 14:31:32.422134+00', '2026-10-26 14:31:32.422142+00', 'TI-PC-008', 'DESKTOP', 'HP', 'ProDesk 400', 'SN-PC-2008', '2024-04-18', 'EN_REPARACION', 'Taller de TI', 'Pendiente cambio de pasta térmica.');


--
-- Data for Name: usuarios; Type: TABLE DATA; Schema: public; Owner: -
--

INSERT INTO public.usuarios (id, password, last_login, is_superuser, username, first_name, last_name, email, is_staff, is_active, date_joined, creado_en, actualizado_en, rol) VALUES (2, 'pbkdf2_sha256$1000000$MrXj8Zqpiz88fpK3zfzjIS$0472DEaD+Zz5tn8pJ8MmZ5lhijx93f0ix6ZGeVu2i3w=', NULL, false, 'tecnico', 'Luis', 'García', 'luis.garcia@ticontrol.local', false, true, '2026-10-26 14:31:31.947789+00', '2026-10-26 14:31:32.086369+00', '2026-10-26 14:31:32.086378+00', 'TECNICO');
INSERT INTO public.usuarios (id, password, last_login, is_superuser, username, first_name, last_name, email, is_staff, is_active, date_joined, creado_en, actualizado_en, rol) VALUES (3, 'pbkdf2_sha256$1000000$gGEnu1wgofcaNqCgxlYkW2$EWkUeDQ6MfvP4DlcvSIQOqxsQZvpgQDq0LV32N1Fg64=', NULL, false, 'psanchez', 'Pedro', 'Sánchez', 'pedro.sanchez@ticontrol.local', false, true, '2026-10-26 14:31:32.089356+00', '2026-10-26 14:31:32.237551+00', '2026-10-26 14:31:32.237571+00', 'TECNICO');
INSERT INTO public.usuarios (id, password, last_login, is_superuser, username, first_name, last_name, email, is_staff, is_active, date_joined, creado_en, actualizado_en, rol) VALUES (4, 'pbkdf2_sha256$1000000$qLAtCNU1jsqlIqvQkX1UBH$vJ5b7W1+SiJRLYKr0ar4V6U7PodU+Zr7G2T18/m6A9s=', NULL, false, 'rdiaz', 'Rosa', 'Díaz', 'rosa.diaz@ticontrol.local', false, true, '2026-10-26 14:31:32.240297+00', '2026-10-26 14:31:32.383785+00', '2026-10-26 14:31:32.383794+00', 'TECNICO');
INSERT INTO public.usuarios (id, password, last_login, is_superuser, username, first_name, last_name, email, is_staff, is_active, date_joined, creado_en, actualizado_en, rol) VALUES (1, 'pbkdf2_sha256$1000000$77Uh2g2DyDqVtEjtKZ48O8$ZmWXsalJUiyrS5i4yuihOaHmHo4J0hlyJ/7xNXuL3yk=', '2026-10-26 14:40:34.7595+00', true, 'admin', 'Administrador', 'TI', 'admin@ticontrol.local', true, true, '2026-10-26 14:31:31.801213+00', '2026-10-26 14:31:31.938087+00', '2026-10-26 14:31:31.938098+00', 'ADMIN');


--
-- Data for Name: asignaciones; Type: TABLE DATA; Schema: public; Owner: -
--

INSERT INTO public.asignaciones (id, creado_en, actualizado_en, fecha_entrega, fecha_devolucion_prevista, fecha_devolucion, observaciones_entrega, observaciones_devolucion, devuelto_por_id, empleado_id, equipo_id, registrado_por_id) VALUES (1, '2026-10-26 14:31:32.429223+00', '2026-10-26 14:31:32.429236+00', '2024-02-01', '2024-12-31', NULL, 'Con cargador y maletín.', '', NULL, 1, 1, 1);
INSERT INTO public.asignaciones (id, creado_en, actualizado_en, fecha_entrega, fecha_devolucion_prevista, fecha_devolucion, observaciones_entrega, observaciones_devolucion, devuelto_por_id, empleado_id, equipo_id, registrado_por_id) VALUES (2, '2026-10-26 14:31:32.434268+00', '2026-10-26 14:31:32.434279+00', '2023-06-10', '2024-06-10', '2024-01-15', 'Equipo completo.', 'Equipo devuelto en buen estado.', 1, 2, 3, 1);
INSERT INTO public.asignaciones (id, creado_en, actualizado_en, fecha_entrega, fecha_devolucion_prevista, fecha_devolucion, observaciones_entrega, observaciones_devolucion, devuelto_por_id, empleado_id, equipo_id, registrado_por_id) VALUES (3, '2026-10-26 14:31:32.439832+00', '2026-10-26 14:31:32.439846+00', '2024-03-05', '2024-12-20', NULL, 'Uso en aula de ciencias.', '', NULL, 3, 6, 1);
INSERT INTO public.asignaciones (id, creado_en, actualizado_en, fecha_entrega, fecha_devolucion_prevista, fecha_devolucion, observaciones_entrega, observaciones_devolucion, devuelto_por_id, empleado_id, equipo_id, registrado_por_id) VALUES (4, '2026-10-26 14:31:32.443845+00', '2026-10-26 14:31:32.443856+00', '2023-09-12', '2024-09-12', '2024-05-30', 'Monitor con cable HDMI.', 'Sin observaciones.', 1, 4, 4, 1);
INSERT INTO public.asignaciones (id, creado_en, actualizado_en, fecha_entrega, fecha_devolucion_prevista, fecha_devolucion, observaciones_entrega, observaciones_devolucion, devuelto_por_id, empleado_id, equipo_id, registrado_por_id) VALUES (5, '2026-10-26 14:31:32.447532+00', '2026-10-26 14:31:32.447539+00', '2024-06-01', '2025-06-01', NULL, 'Soporte técnico.', '', NULL, 5, 7, 1);


--
-- Data for Name: mantenimientos; Type: TABLE DATA; Schema: public; Owner: -
--

INSERT INTO public.mantenimientos (id, creado_en, actualizado_en, fecha, tipo, descripcion, observaciones, resultado, estado_anterior, estado_nuevo, equipo_id, registrado_por_id, tecnico_id) VALUES (1, '2026-10-26 14:31:32.452303+00', '2026-10-26 14:31:32.452322+00', '2024-06-10', 'REPARACION', 'No encendía: fuente de poder reemplazada y prueba de arranque OK.', 'Se recomienda cambio de batería en 6 meses.', 'EN_REPARACION', 'OPERATIVO', 'EN_REPARACION', 2, 2, 2);
INSERT INTO public.mantenimientos (id, creado_en, actualizado_en, fecha, tipo, descripcion, observaciones, resultado, estado_anterior, estado_nuevo, equipo_id, registrado_por_id, tecnico_id) VALUES (2, '2026-10-26 14:31:32.45816+00', '2026-10-26 14:31:32.458179+00', '2024-05-22', 'REVISION', 'Revisión preventiva: limpieza interna, verificación de antivirus y copias.', '', 'OPERATIVO', 'OPERATIVO', 'OPERATIVO', 3, 3, 3);
INSERT INTO public.mantenimientos (id, creado_en, actualizado_en, fecha, tipo, descripcion, observaciones, resultado, estado_anterior, estado_nuevo, equipo_id, registrado_por_id, tecnico_id) VALUES (3, '2026-10-26 14:31:32.462342+00', '2026-10-26 14:31:32.462354+00', '2024-05-15', 'ACTUALIZACION', 'Ampliación de RAM a 16 GB y actualización del sistema operativo.', 'Equipo entregado al docente.', 'OPERATIVO', 'OPERATIVO', 'OPERATIVO', 1, 2, 2);
INSERT INTO public.mantenimientos (id, creado_en, actualizado_en, fecha, tipo, descripcion, observaciones, resultado, estado_anterior, estado_nuevo, equipo_id, registrado_por_id, tecnico_id) VALUES (4, '2026-10-26 14:31:32.465858+00', '2026-10-26 14:31:32.465871+00', '2024-04-30', 'REPARACION', 'Atasco de papel recurrente; cabezal y rodillos dañados sin repuesto.', 'Costo de reparación supera el valor del equipo.', 'DADO_DE_BAJA', 'OPERATIVO', 'DADO_DE_BAJA', 5, 4, 4);
INSERT INTO public.mantenimientos (id, creado_en, actualizado_en, fecha, tipo, descripcion, observaciones, resultado, estado_anterior, estado_nuevo, equipo_id, registrado_por_id, tecnico_id) VALUES (5, '2026-10-26 14:31:32.470216+00', '2026-10-26 14:31:32.470233+00', '2024-04-12', 'LIMPIEZA', 'Limpieza de filtros y lente, ajuste de enfoque.', '', 'OPERATIVO', 'OPERATIVO', 'OPERATIVO', 6, 3, 3);
INSERT INTO public.mantenimientos (id, creado_en, actualizado_en, fecha, tipo, descripcion, observaciones, resultado, estado_anterior, estado_nuevo, equipo_id, registrado_por_id, tecnico_id) VALUES (6, '2026-10-26 14:31:32.476015+00', '2026-10-26 14:31:32.476066+00', '2024-03-28', 'REVISION', 'Diagnóstico por reinicios aleatorios: sobrecalentamiento de CPU.', 'Queda pendiente cambio de pasta térmica.', 'EN_REPARACION', 'OPERATIVO', 'EN_REPARACION', 8, 2, 2);


--
-- Name: areas_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.areas_id_seq', 5, true);


--
-- Name: asignaciones_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.asignaciones_id_seq', 5, true);


--
-- Name: empleados_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.empleados_id_seq', 5, true);


--
-- Name: equipos_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.equipos_id_seq', 8, true);


--
-- Name: mantenimientos_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.mantenimientos_id_seq', 6, true);


--
-- Name: usuarios_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.usuarios_id_seq', 4, true);


--
-- PostgreSQL database dump complete
--
