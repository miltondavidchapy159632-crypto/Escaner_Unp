#!/usr/bin/env python
"""Exporta `database/schema.sql` y `database/seed.sql` desde PostgreSQL.

La fuente de verdad del esquema son las migraciones de Django. Estos archivos
sirven para revisión académica. El servicio `db` de Compose debe estar activo
y la base de origen debe contener únicamente datos sintéticos de `seed_demo`.
"""
from __future__ import annotations

import argparse
import shlex
import subprocess
import sys
from pathlib import Path

BASE_DIR = Path(__file__).resolve().parents[1]
DATABASE_DIR = BASE_DIR / "database"
REVIEW_NOTE = (
    b"-- Control TI UNP: artefacto para revision academica.\n"
    b"-- Fuente: migraciones de Django y datos sinteticos de seed_demo.\n\n"
)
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


def clean_dump(data: bytes) -> bytes:
    """Quita líneas que cambian en cada dump y normaliza el final del archivo.

    `\\restrict`/`\\unrestrict` son una protección de psql 16.15 para
    restaurar archivos no confiables; no son necesarias para estos artefactos
    de revisión y hacen que el archivo cambie en cada exportación. También se
    elimina el blanco final para que `git diff --check` quede limpio.
    """
    filtered = b"".join(
        line
        for line in data.splitlines(keepends=True)
        if not line.startswith((b"\\restrict ", b"\\unrestrict "))
    )
    return filtered.rstrip() + b"\n"


def run_pg_dump(extra_args: list[str], database: str | None = None) -> bytes:
    """Ejecuta pg_dump dentro del contenedor y devuelve los bytes crudos."""
    pg_args = [
        "pg_dump",
        '-U "$POSTGRES_USER"',
        f"-d {shlex.quote(database)}" if database else '-d "$POSTGRES_DB"',
        "--no-owner",
        "--no-privileges",
    ]
    pg_args.extend(shlex.quote(arg) for arg in extra_args)
    command = [
        "docker",
        "compose",
        "exec",
        "-T",
        "db",
        "sh",
        "-c",
        " ".join(pg_args),
    ]
    result = subprocess.run(
        command,
        cwd=BASE_DIR,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        check=False,
    )
    if result.returncode != 0:
        sys.stderr.write(result.stderr.decode("utf-8", errors="replace"))
        raise SystemExit(
            "No se pudo ejecutar pg_dump. Verifica que PostgreSQL esté activo "
            "con: docker compose up -d db"
        )
    return result.stdout


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--database", help="Nombre de la base PostgreSQL aislada.")
    options = parser.parse_args()

    print("Exportando schema.sql ...")
    schema = REVIEW_NOTE + clean_dump(run_pg_dump(["--schema-only"], options.database))

    print("Exportando seed.sql (solo tablas de la aplicación) ...")
    # INSERT con nombres de columna: más legible para revisión que COPY y
    # evita tabs finales cuando un campo de texto está vacío.
    data_args = ["--data-only", "--column-inserts"]
    data_args.extend(f"--table=public.{table}" for table in APP_TABLES)
    seed = REVIEW_NOTE + clean_dump(run_pg_dump(data_args, options.database))

    DATABASE_DIR.mkdir(parents=True, exist_ok=True)
    (DATABASE_DIR / "schema.sql").write_bytes(schema)
    (DATABASE_DIR / "seed.sql").write_bytes(seed)

    print(
        "Listo: "
        f"schema.sql ({len(schema) / 1024:.1f} KB), "
        f"seed.sql ({len(seed) / 1024:.1f} KB)."
    )


if __name__ == "__main__":
    main()
