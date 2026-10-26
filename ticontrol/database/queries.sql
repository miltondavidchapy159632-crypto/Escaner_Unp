-- Consultas de ejemplo — Sistema de Control de Equipos Informáticos
-- PostgreSQL 16 / Fase 1
-- Ejecutar con: docker compose exec db psql -U ticontrol -d ticontrol

-- 1. Resumen general para el dashboard.
SELECT
    (SELECT COUNT(*) FROM equipos) AS total_equipos,
    (SELECT COUNT(*) FROM equipos WHERE estado = 'OPERATIVO') AS equipos_operativos,
    (SELECT COUNT(*) FROM equipos WHERE estado = 'EN_REPARACION') AS equipos_en_reparacion,
    (SELECT COUNT(*) FROM equipos WHERE estado = 'DADO_DE_BAJA') AS equipos_dados_de_baja,
    (SELECT COUNT(*) FROM asignaciones WHERE fecha_devolucion IS NULL) AS asignaciones_activas,
    (SELECT COUNT(*) FROM mantenimientos) AS mantenimientos_registrados;

-- 2. Equipos disponibles: operativos y sin asignación activa.
SELECT
    e.codigo_identificacion,
    e.tipo,
    e.marca,
    e.modelo,
    e.ubicacion
FROM equipos AS e
WHERE e.estado = 'OPERATIVO'
  AND NOT EXISTS (
      SELECT 1
      FROM asignaciones AS a
      WHERE a.equipo_id = e.id
        AND a.fecha_devolucion IS NULL
  )
ORDER BY e.codigo_identificacion;

-- 3. Asignaciones activas con empleado y área.
SELECT
    e.codigo_identificacion,
    e.marca || ' ' || e.modelo AS equipo,
    em.nombres || ' ' || em.apellidos AS empleado,
    ar.nombre AS area,
    a.fecha_entrega,
    a.fecha_devolucion_prevista,
    (a.fecha_devolucion_prevista < CURRENT_DATE) AS vencida
FROM asignaciones AS a
JOIN equipos AS e ON e.id = a.equipo_id
JOIN empleados AS em ON em.id = a.empleado_id
JOIN areas AS ar ON ar.id = em.area_id
WHERE a.fecha_devolucion IS NULL
ORDER BY a.fecha_entrega;

-- 4. Asignaciones activas cuya devolución prevista ya venció.
SELECT
    e.codigo_identificacion,
    em.nombres || ' ' || em.apellidos AS empleado,
    a.fecha_entrega,
    a.fecha_devolucion_prevista,
    (CURRENT_DATE - a.fecha_devolucion_prevista) AS dias_vencida
FROM asignaciones AS a
JOIN equipos AS e ON e.id = a.equipo_id
JOIN empleados AS em ON em.id = a.empleado_id
WHERE a.fecha_devolucion IS NULL
  AND a.fecha_devolucion_prevista IS NOT NULL
  AND a.fecha_devolucion_prevista < CURRENT_DATE
ORDER BY a.fecha_devolucion_prevista;

-- 5. Historial de mantenimiento con técnico responsable.
SELECT
    m.fecha,
    e.codigo_identificacion,
    m.tipo,
    m.descripcion,
    u.username AS tecnico,
    m.resultado,
    m.estado_anterior,
    m.estado_nuevo
FROM mantenimientos AS m
JOIN equipos AS e ON e.id = m.equipo_id
JOIN usuarios AS u ON u.id = m.tecnico_id
ORDER BY m.fecha DESC, m.id DESC;

-- 6. Equipos por estado.
SELECT estado, COUNT(*) AS cantidad
FROM equipos
GROUP BY estado
ORDER BY estado;

-- 7. Asignaciones activas por área.
SELECT
    ar.nombre AS area,
    COUNT(*) AS asignaciones_activas
FROM asignaciones AS a
JOIN empleados AS em ON em.id = a.empleado_id
JOIN areas AS ar ON ar.id = em.area_id
WHERE a.fecha_devolucion IS NULL
GROUP BY ar.nombre
ORDER BY asignaciones_activas DESC, ar.nombre;

-- 8. Cantidad de mantenimientos por equipo y último mantenimiento.
SELECT
    e.codigo_identificacion,
    COUNT(m.id) AS total_mantenimientos,
    MAX(m.fecha) AS ultimo_mantenimiento
FROM equipos AS e
LEFT JOIN mantenimientos AS m ON m.equipo_id = e.id
GROUP BY e.id, e.codigo_identificacion
ORDER BY total_mantenimientos DESC, e.codigo_identificacion;

-- 9. Historial completo de un equipo (ejemplo con TI-LAP-001).
SELECT
    a.fecha_entrega,
    a.fecha_devolucion_prevista,
    a.fecha_devolucion,
    em.nombres || ' ' || em.apellidos AS empleado,
    a.observaciones_entrega,
    a.observaciones_devolucion
FROM asignaciones AS a
JOIN equipos AS e ON e.id = a.equipo_id
JOIN empleados AS em ON em.id = a.empleado_id
WHERE e.codigo_identificacion = 'TI-LAP-001'
ORDER BY a.fecha_entrega DESC;

-- 10. Usuarios técnicos activos.
SELECT
    u.username,
    u.first_name || ' ' || u.last_name AS nombre,
    u.email
FROM usuarios AS u
WHERE u.rol = 'TECNICO'
  AND u.is_active = TRUE
ORDER BY u.username;
