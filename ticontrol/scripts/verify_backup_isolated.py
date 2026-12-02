#!/usr/bin/env python
"""Verifica backup y restauración en PostgreSQL aislado, sin puertos ni datos reales."""
from __future__ import annotations

import os
import subprocess
import sys
import tempfile
import uuid
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
BACKEND = ROOT / "ticontrol"
IMAGE = "ticontrol-web"


def ejecutar(
    comando: list[str],
    *,
    entorno: dict[str, str] | None = None,
    directorio: Path = ROOT,
) -> None:
    resultado = subprocess.run(
        comando,
        cwd=directorio,
        env=entorno,
        check=False,
    )
    if resultado.returncode:
        raise SystemExit(resultado.returncode)


def main() -> int:
    daemon = subprocess.run(
        ["docker", "info"],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
        check=False,
    )
    if daemon.returncode:
        print("Docker no está disponible. Inicie Docker Desktop y reintente.", file=sys.stderr)
        return 2

    imagen = subprocess.run(
        ["docker", "image", "inspect", IMAGE],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
        check=False,
    )
    if imagen.returncode:
        print(f"Falta la imagen {IMAGE}. Ejecute: docker compose build web", file=sys.stderr)
        return 2

    with tempfile.TemporaryDirectory(prefix="ticontrol-backup-check-") as temporal:
        base = Path(temporal)
        compose = base / "compose.yaml"
        respaldo = base / "ticontrol.dump"
        compose.write_text(
            """services:
  db:
    image: postgres:16-alpine
    environment:
      POSTGRES_DB: ticontrol
      POSTGRES_USER: ticontrol
      POSTGRES_PASSWORD: isolated-test-only
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U ticontrol -d ticontrol"]
      interval: 2s
      timeout: 3s
      retries: 30
      start_period: 2s
    volumes:
      - pgdata:/var/lib/postgresql/data
  setup:
    image: ticontrol-web
    environment:
      DATABASE_URL: postgres://ticontrol:isolated-test-only@db:5432/ticontrol
      DJANGO_DEBUG: "True"
      DJANGO_TESTING: "True"
      DJANGO_SECRET_KEY: isolated-backup-test-only
      DJANGO_ALLOWED_HOSTS: localhost,127.0.0.1,testserver
      DJANGO_CSRF_TRUSTED_ORIGINS: http://127.0.0.1:8123
      DJANGO_SERVE_API_DOCS: "False"
    command: >-
      sh -c "python manage.py migrate --noinput --verbosity 0 &&
             python manage.py seed_demo --reset --verbosity 0"
    depends_on:
      db:
        condition: service_healthy
volumes:
  pgdata:
""",
            encoding="utf-8",
        )
        proyecto = f"ticontrol-backup-{uuid.uuid4().hex[:12]}"
        compose_base = ["docker", "compose", "-p", proyecto, "-f", str(compose)]
        entorno = os.environ.copy()
        entorno.update(
            {
                "COMPOSE_FILE": str(compose),
                "COMPOSE_PROJECT_NAME": proyecto,
            }
        )
        try:
            print("Levantando PostgreSQL aislado sin puertos publicados ...", flush=True)
            ejecutar([*compose_base, "up", "-d", "--wait", "db"], entorno=entorno)
            ejecutar([*compose_base, "run", "--rm", "setup"], entorno=entorno)
            print("Creando y verificando respaldo del esquema actual ...", flush=True)
            ejecutar(
                [
                    sys.executable,
                    str(BACKEND / "scripts" / "backup_restore.py"),
                    "backup",
                    "--output",
                    str(respaldo),
                ],
                entorno=entorno,
                directorio=BACKEND,
            )
            ejecutar(
                [
                    sys.executable,
                    str(BACKEND / "scripts" / "backup_restore.py"),
                    "verify",
                    str(respaldo),
                ],
                entorno=entorno,
                directorio=BACKEND,
            )
            print("Respaldo y restauración aislados: correctos.", flush=True)
        finally:
            ejecutar(
                [*compose_base, "down", "--volumes", "--remove-orphans"],
                entorno=entorno,
            )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
