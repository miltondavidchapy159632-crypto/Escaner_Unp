#!/usr/bin/env python
"""Respaldo y restauración verificable de PostgreSQL con Docker Compose.

Uso (desde `ticontrol/`, con el servicio `db` activo):

    python scripts/backup_restore.py backup
    python scripts/backup_restore.py verify
    python scripts/backup_restore.py verify backups/ticontrol-....dump
    python scripts/backup_restore.py backup --database ticontrol_ensayo
    python scripts/backup_restore.py verify --database ticontrol_ensayo

`backup` crea un archivo custom de `pg_dump`, su SHA-256 y un nombre fechado.
`verify` restaura el respaldo en una base temporal, compara filas y estructura,
y elimina la base temporal al terminar. `--database` permite ensayar con una
base distinta de `POSTGRES_DB`; la verificación compara contra esa misma base.
No imprime contraseñas.
"""
from __future__ import annotations

import argparse
import hashlib
import shlex
import subprocess
import sys
from datetime import datetime, timezone
from pathlib import Path

BASE_DIR = Path(__file__).resolve().parents[1]
BACKUPS_DIR = BASE_DIR / "backups"
APP_TABLES = (
    "facultades",
    "usuarios",
    "usuarios_facultades",
    "intentos_login",
    "equipos",
    "asignaciones",
    "mantenimientos",
    "solicitudes_mantenimiento",
)


def utc_stamp() -> str:
    return datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%SZ")


def run_compose(
    shell_command: str,
    *,
    input_data: bytes | None = None,
) -> subprocess.CompletedProcess:
    """Ejecuta un comando dentro del contenedor `db` sin mostrar secretos."""
    command = [
        "docker",
        "compose",
        "exec",
        "-T",
        "db",
        "sh",
        "-c",
        shell_command,
    ]
    result = subprocess.run(
        command,
        cwd=BASE_DIR,
        input=input_data,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        check=False,
    )
    if result.returncode != 0:
        detail = result.stderr.decode("utf-8", errors="replace").strip()
        raise SystemExit(
            "Falló la operación de PostgreSQL. Verifica que `db` esté activo "
            f"con `docker compose up -d db`.\n{detail}"
        )
    return result


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def create_backup(
    output: Path | None = None,
    database: str | None = None,
) -> Path:
    BACKUPS_DIR.mkdir(parents=True, exist_ok=True)
    target = output or BACKUPS_DIR / f"ticontrol-{utc_stamp()}.dump"
    target = target.resolve()
    target.parent.mkdir(parents=True, exist_ok=True)

    source_database = database or current_database()
    safe_source = shlex.quote(source_database)
    dump = run_compose(
        f'pg_dump -U "$POSTGRES_USER" -d {safe_source} '
        "--format=custom --compress=9 --no-owner --no-privileges"
    ).stdout
    if not dump:
        raise SystemExit("pg_dump devolvió un archivo vacío.")

    target.write_bytes(dump)
    digest = sha256_file(target)
    checksum_path = target.with_name(f"{target.name}.sha256")
    checksum_path.write_text(f"{digest}  {target.name}\n", encoding="utf-8")

    print(f"Base de origen: {source_database}")
    print(f"Respaldo creado: {target} ({len(dump) / 1024:.1f} KiB)")
    print(f"SHA-256: {digest}")
    print(
        "Verificación: python scripts/backup_restore.py verify "
        f"{target} --database {source_database}"
    )
    return target


def latest_backup() -> Path:
    candidates = sorted(BACKUPS_DIR.glob("ticontrol-*.dump"))
    if not candidates:
        raise SystemExit(
            "No hay respaldos en backups/. Ejecuta primero: "
            "python scripts/backup_restore.py backup"
        )
    return candidates[-1]


def verify_checksum(backup: Path) -> str:
    digest = sha256_file(backup)
    checksum_path = backup.with_name(f"{backup.name}.sha256")
    if checksum_path.exists():
        expected = checksum_path.read_text(encoding="utf-8").split()[0]
        if expected != digest:
            raise SystemExit(
                f"El SHA-256 no coincide con {checksum_path.name}. "
                "El respaldo está alterado."
            )
    return digest


def psql_scalar(database: str, sql: str) -> str:
    safe_database = shlex.quote(database)
    safe_sql = shlex.quote(sql)
    result = run_compose(
        f'psql -X -q -A -t -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" '
        f"-d {safe_database} -c {safe_sql}"
    )
    return result.stdout.decode("utf-8", errors="strict").strip()


def current_database() -> str:
    result = run_compose(
        'psql -X -q -A -t -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" '
        '-d "$POSTGRES_DB" -c "SELECT current_database()"'
    )
    return result.stdout.decode("utf-8", errors="strict").strip()


def metrics(database: str) -> dict[str, str]:
    parts = [
        f"SELECT '{table}' AS clave, count(*)::text AS valor FROM {table}"
        for table in (*APP_TABLES, "django_migrations")
    ]
    parts.extend(
        [
            "SELECT 'tablas_publicas', count(*)::text "
            "FROM information_schema.tables "
            "WHERE table_schema = 'public' AND table_type = 'BASE TABLE'",
            "SELECT 'restricciones', count(*)::text "
            "FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace "
            "WHERE n.nspname = 'public'",
            "SELECT 'indices', count(*)::text "
            "FROM pg_indexes WHERE schemaname = 'public'",
        ]
    )
    output = psql_scalar(database, " UNION ALL ".join(parts))
    result: dict[str, str] = {}
    for line in output.splitlines():
        key, _, value = line.partition("|")
        if key:
            result[key] = value
    return result


def verify_backup(backup: Path, database: str | None = None) -> None:
    backup = backup.resolve()
    if not backup.is_file():
        raise SystemExit(f"No existe el respaldo: {backup}")

    digest = verify_checksum(backup)
    temp_database = f"ticontrol_restore_{utc_stamp().lower()}"
    safe_temp = shlex.quote(temp_database)

    print(f"Respaldo: {backup} ({backup.stat().st_size / 1024:.1f} KiB)")
    print(f"SHA-256 verificado: {digest}")
    source_database = database or current_database()
    print(f"Base de origen: {source_database}")
    print("Comparando métricas de origen y restauración ...")
    source_metrics = metrics(source_database)

    create_sql = f'CREATE DATABASE "{temp_database}"'
    drop_sql = f'DROP DATABASE IF EXISTS "{temp_database}" WITH (FORCE)'
    try:
        run_compose(
            f'psql -X -q -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" '
            f'-d postgres -c {shlex.quote(create_sql)}'
        )
        dump = backup.read_bytes()
        run_compose(
            f'pg_restore -U "$POSTGRES_USER" -d {safe_temp} '
            "--clean --if-exists --exit-on-error --no-owner --no-privileges",
            input_data=dump,
        )
        restored_metrics = metrics(temp_database)

        if restored_metrics != source_metrics:
            differences = []
            for key in sorted(set(source_metrics) | set(restored_metrics)):
                if source_metrics.get(key) != restored_metrics.get(key):
                    differences.append(
                        f"  {key}: origen={source_metrics.get(key)} "
                        f"restaurado={restored_metrics.get(key)}"
                    )
            raise SystemExit(
                "La restauración no coincide con el origen:\n"
                + "\n".join(differences)
            )

        summary = ", ".join(
            f"{table}={source_metrics[table]}" for table in APP_TABLES
        )
        print(f"Restauración verificada en {temp_database}: {summary}")
        print(
            "Estructura verificada: "
            f"tablas={source_metrics['tablas_publicas']}, "
            f"restricciones={source_metrics['restricciones']}, "
            f"índices={source_metrics['indices']}."
        )
    finally:
        try:
            run_compose(
                f'psql -X -q -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" '
                f'-d postgres -c {shlex.quote(drop_sql)}'
            )
        except SystemExit as error:
            print(f"Advertencia: no se pudo eliminar {temp_database}: {error}", file=sys.stderr)


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Respalda y verifica la restauración de PostgreSQL."
    )
    subparsers = parser.add_subparsers(dest="command", required=True)

    backup_parser = subparsers.add_parser("backup", help="Crear un pg_dump custom")
    backup_parser.add_argument(
        "--output",
        type=Path,
        help="Ruta del respaldo (por defecto backups/ticontrol-<fecha>.dump)",
    )
    backup_parser.add_argument(
        "--database",
        help="Base a respaldar (por defecto POSTGRES_DB del contenedor)",
    )

    verify_parser = subparsers.add_parser(
        "verify", help="Restaurar en una base temporal y comparar"
    )
    verify_parser.add_argument(
        "backup",
        nargs="?",
        type=Path,
        help="Respaldo a verificar (por defecto el más reciente)",
    )
    verify_parser.add_argument(
        "--database",
        help="Base de origen para comparar (por defecto POSTGRES_DB)",
    )

    args = parser.parse_args()
    if args.command == "backup":
        create_backup(args.output, args.database)
    else:
        verify_backup(args.backup or latest_backup(), args.database)


if __name__ == "__main__":
    main()
