-- Consultas de ejemplo — Sistema de Control de Equipos Informáticos
-- PostgreSQL 16 / esquema vigente con responsable en Usuario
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
    f.nombre AS facultad,
    e.ubicacion
FROM equipos AS e
LEFT JOIN facultades AS f ON f.id = e.facultad_id
WHERE e.estado = 'OPERATIVO'
  AND NOT EXISTS (
      SELECT 1
      FROM asignaciones AS a
      WHERE a.equipo_id = e.id
        AND a.fecha_devolucion IS NULL
  )
ORDER BY e.codigo_identificacion;

-- 3. Asignaciones activas con responsable y facultad.
-- responsable_nombre conserva el nombre histórico aunque la cuenta ya no exista
-- o el registro migrado haya quedado con responsable NULL.
SELECT
    e.codigo_identificacion,
    e.marca || ' ' || e.modelo AS equipo,
    f.nombre AS facultad,
    COALESCE(
        NULLIF(a.responsable_nombre, ''),
        NULLIF(TRIM(u.first_name || ' ' || u.last_name), ''),
        u.username,
        'Sin responsable'
    ) AS responsable,
    u.username AS responsable_username,
    CASE
        WHEN a.responsable_id IS NULL THEN 'Sin cuenta'
        ELSE 'Con cuenta'
    END AS responsable_cuenta,
    a.fecha_entrega,
    a.fecha_devolucion_prevista,
    (a.fecha_devolucion_prevista < CURRENT_DATE) AS vencida
FROM asignaciones AS a
JOIN equipos AS e ON e.id = a.equipo_id
LEFT JOIN facultades AS f ON f.id = e.facultad_id
LEFT JOIN usuarios AS u ON u.id = a.responsable_id
WHERE a.fecha_devolucion IS NULL
ORDER BY a.fecha_entrega;

-- 4. Asignaciones activas cuya devolución prevista ya venció.
SELECT
    e.codigo_identificacion,
    COALESCE(
        NULLIF(a.responsable_nombre, ''),
        NULLIF(TRIM(u.first_name || ' ' || u.last_name), ''),
        u.username,
        'Sin responsable'
    ) AS responsable,
    a.fecha_entrega,
    a.fecha_devolucion_prevista,
    (CURRENT_DATE - a.fecha_devolucion_prevista) AS dias_vencida
FROM asignaciones AS a
JOIN equipos AS e ON e.id = a.equipo_id
LEFT JOIN usuarios AS u ON u.id = a.responsable_id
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

-- 7. Asignaciones activas por facultad del equipo.
SELECT
    COALESCE(f.nombre, 'Sin facultad') AS facultad,
    COUNT(*) AS asignaciones_activas
FROM asignaciones AS a
JOIN equipos AS e ON e.id = a.equipo_id
LEFT JOIN facultades AS f ON f.id = e.facultad_id
WHERE a.fecha_devolucion IS NULL
GROUP BY f.nombre
ORDER BY asignaciones_activas DESC, facultad;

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
    COALESCE(
        NULLIF(a.responsable_nombre, ''),
        NULLIF(TRIM(u.first_name || ' ' || u.last_name), ''),
        u.username,
        'Sin responsable'
    ) AS responsable,
    u.username AS responsable_username,
    a.responsable_nombre AS responsable_historico,
    a.observaciones_entrega,
    a.observaciones_devolucion
FROM asignaciones AS a
JOIN equipos AS e ON e.id = a.equipo_id
LEFT JOIN usuarios AS u ON u.id = a.responsable_id
WHERE e.codigo_identificacion = 'TI-LAP-001'
ORDER BY a.fecha_entrega DESC;

-- 10. Usuarios técnicos activos y facultades que cubren.
SELECT
    u.username,
    COALESCE(NULLIF(TRIM(u.first_name || ' ' || u.last_name), ''), u.username) AS nombre,
    u.email,
    STRING_AGG(f.nombre, ', ' ORDER BY f.nombre) AS facultades
FROM usuarios AS u
LEFT JOIN usuarios_facultades AS uf ON uf.usuario_id = u.id
LEFT JOIN facultades AS f ON f.id = uf.facultad_id
WHERE u.rol = 'TECNICO'
  AND u.is_active = TRUE
GROUP BY u.id, u.username, u.first_name, u.last_name, u.email
ORDER BY u.username;
