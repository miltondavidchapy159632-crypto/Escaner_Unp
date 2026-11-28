# Artefactos SQL — Base de datos

La fuente de verdad del esquema son las **migraciones de Django**. Los archivos
SQL son fotografías de PostgreSQL 16 para revisión, entrega académica y respaldo;
no sustituyen `migrate` ni `seed_demo`.

| Archivo | Contenido |
|---|---|
| `schema.sql` | Volcado histórico anterior al refactor; no representa el esquema vigente. |
| `seed.sql` | Datos históricos anteriores al refactor; no representan el seed vigente. |
| `queries.sql` | Consultas de ejemplo para reportes y sustentación, adaptadas al esquema vigente. |

> **Advertencia de vigencia (28/11/2026):** los `schema.sql` y `seed.sql`
> incluidos todavía corresponden a un volcado anterior al refactor y contienen
> `areas`, `empleados` y `asignaciones.empleado_id`. **No deben restaurarse ni
> usarse como referencia del esquema actual.** No se regeneraron en esta
> actualización porque el entorno no tiene `psql`/`pg_dump` instalados y el
> demonio de Docker no está disponible; no se utilizó ni modificó la base real
> para fabricar un volcado. Deben regenerarse en un PostgreSQL aislado después
> de aplicar todas las migraciones.

El esquema vigente usa `asignaciones.responsable_id` como FK directa a
`usuarios.id` y conserva `asignaciones.responsable_nombre` como nombre histórico.
Las asignaciones antiguas sin cuenta pueden tener `responsable_id = NULL`; las
nuevas exigen un usuario activo con rol `SOLICITANTE` y la misma facultad que el
equipo. La facultad se almacena en `Usuario`/`Equipo`; la ubicación física sigue
en `Equipo.ubicacion`.

> El `seed.sql` histórico contiene hashes de contraseña, no contraseñas en texto
> plano. Su contenido sigue siendo sintético, pero no debe usarse como seed del
> esquema actual ni con datos reales de estudiantes.

## Regenerar de forma aislada

En un entorno Docker separado del servicio que contiene datos institucionales,
con el contenedor `db` activo y la copia de trabajo correspondiente:

```powershell
cd ticontrol
docker compose up -d db
docker compose run --rm web python manage.py migrate
docker compose run --rm web python manage.py seed_demo
python scripts/export_sql.py
```

El script ejecuta `pg_dump` dentro del contenedor y escribe los archivos en
UTF-8, evitando problemas de codificación de la consola de Windows. Su lista de
tablas de aplicación ya excluye `areas`/`empleados` e incluye `facultades`,
`usuarios_facultades`, `intentos_login` y `solicitudes_mantenimiento`.

No ejecutar `export_sql.py` contra la base real solo para actualizar estos
archivos. Verificar que el entorno esté aislado y que las migraciones del
refactor estén aplicadas antes de exportar.

## Restaurar / revisar

El flujo normal de instalación **no** usa `schema.sql`; usa las migraciones:

```powershell
docker compose run --rm web python manage.py migrate
docker compose run --rm web python manage.py seed_demo
```

`schema.sql` y `seed.sql` sirven para que el docente revise el diseño SQL y
para conservar una copia del estado de la demo. Mientras no se regeneren, su
contenido es histórico. No aplicar `schema.sql` sobre una base que ya tiene
migraciones aplicadas: las tablas ya existirían.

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
proyecto. Por eso el archivo se envía por la entrada estándar de `psql`. Las
consultas de asignaciones usan `LEFT JOIN` para no perder registros históricos
con `responsable = NULL` y agrupan por facultad, no por área.
