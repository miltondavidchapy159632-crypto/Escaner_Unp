# Artefactos SQL — Base de datos

Estos archivos son una **fotografía** de la base PostgreSQL 16 para revisión,
entrega académica y respaldo. La fuente de verdad del esquema son las
migraciones de Django; no se editan a mano.

| Archivo | Contenido |
|---|---|
| `schema.sql` | DDL completo generado con `pg_dump --schema-only`: tablas de la aplicación y tablas internas de Django. |
| `seed.sql` | Solo datos de las tablas de la aplicación: usuarios, áreas, empleados, equipos, asignaciones y mantenimientos. |
| `queries.sql` | Consultas de ejemplo para reportes y sustentación. |

> `seed.sql` contiene hashes de contraseñas, no contraseñas en texto plano. Es
> información sintética de demostración; no usar datos reales de estudiantes.

## Regenerar

Con Docker Desktop activo y el contenedor `db` en ejecución:

```powershell
cd ticontrol
docker compose up -d db
python scripts/export_sql.py
```

El script ejecuta `pg_dump` dentro del contenedor y escribe los archivos en
UTF-8, evitando problemas de codificación de la consola de Windows. Si se
cargaron datos nuevos, primero ejecutar `seed_demo` o las operaciones
correspondientes.

## Restaurar / revisar

El flujo normal de instalación **no** usa `schema.sql`; usa las migraciones:

```powershell
docker compose run --rm web python manage.py migrate
docker compose run --rm web python manage.py seed_demo
```

`schema.sql` y `seed.sql` sirven para que el docente revise el diseño SQL y
para conservar una copia del estado de la demo. No aplicar `schema.sql` sobre
una base que ya tiene migraciones aplicadas: las tablas ya existirían.

## Consultas

`queries.sql` se puede ejecutar desde el host:

```powershell
cmd /c "docker compose exec -T db psql -U ticontrol -d ticontrol < database\queries.sql"
```

También se puede abrir una consola interactiva y pegar las consultas:

```powershell
docker compose exec db psql -U ticontrol -d ticontrol
```

El contenedor `db` solo monta el volumen de datos; no monta el directorio del
proyecto. Por eso el archivo se envía por la entrada estándar de `psql`.
