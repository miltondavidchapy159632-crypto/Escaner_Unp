# SQL de entrega

Las migraciones de Django definen el esquema vigente. Los archivos SQL permiten
revisar y reproducir el modelo de la demo en una base PostgreSQL vacía.

| Archivo | Contenido |
|---|---|
| `schema.sql` | Esquema generado después de aplicar las migraciones. Incluye facultades, usuarios, inventario, asignaciones, mantenimiento, solicitudes y auditoría. |
| `seed.sql` | Datos sintéticos de `seed_demo` con 14 facultades, 9 usuarios, 140 equipos, 5 asignaciones, 6 intervenciones y 1 solicitud. |
| `queries.sql` | Consultas para revisar asignaciones, disponibilidad, mantenimiento y reportes. |

El esquema usa `asignaciones.responsable_id` como referencia a `usuarios.id`.
`responsable_nombre` conserva el nombre de las asignaciones históricas. Para
instalar el sistema se ejecuta `migrate`. Para proteger una base operativa se
usa un respaldo completo con el [procedimiento de recuperación](../../DOCUMENTOS/PLAN-SOPORTE-REVERSION.md).

## Regenerar la demo

Desde `ticontrol/`, usar una instancia local de PostgreSQL 16 y una base nueva
reservada para la exportación. Los comandos usan el usuario de ejemplo
`ticontrol`. Ajustarlo al usuario de la instancia si corresponde.

```powershell
docker compose up -d --wait db
docker compose exec -T db createdb -U ticontrol ticontrol_entrega
docker compose run --rm -e POSTGRES_DB=ticontrol_entrega -e DJANGO_DEBUG=True web python manage.py migrate --noinput
docker compose run --rm -e POSTGRES_DB=ticontrol_entrega -e DJANGO_DEBUG=True web python manage.py seed_demo
python scripts/export_sql.py --database ticontrol_entrega
```

Si la base de exportación ya existe, elegir un nombre nuevo y usarlo en todos
los comandos. Detener el proceso si algún comando falla. Los datos de origen
deben ser sintéticos. El exportador usa `pg_dump` dentro del contenedor y guarda
ambos archivos en UTF-8.

## Comprobar la entrega

Restaurar los archivos en otra base vacía. En Windows, la redirección de
`cmd.exe` conserva los bytes UTF-8 de los archivos.

```powershell
docker compose exec -T db createdb -U ticontrol ticontrol_revision
cmd.exe /d /c "docker compose exec -T db psql -X -v ON_ERROR_STOP=1 -U ticontrol -d ticontrol_revision < database\schema.sql"
cmd.exe /d /c "docker compose exec -T db psql -X -v ON_ERROR_STOP=1 -U ticontrol -d ticontrol_revision < database\seed.sql"
cmd.exe /d /c "docker compose exec -T db psql -X -v ON_ERROR_STOP=1 -U ticontrol -d ticontrol_revision < database\queries.sql"
```

CI repite esta restauración en PostgreSQL 16, comprueba los conteos y compara
la estructura contra una base creada por las migraciones.
