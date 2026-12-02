#!/usr/bin/env python
"""Ejecuta Playwright con SQLite temporal, fuera de los puertos 8000 y 8010."""
from __future__ import annotations

import os
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
BACKEND = ROOT / "ticontrol"
PORT = "8123"
BASE_URL = f"http://127.0.0.1:{PORT}"


def ejecutar(
    comando: list[str], entorno: dict[str, str], *, directorio: Path = ROOT
) -> int:
    resultado = subprocess.run(
        comando, cwd=directorio, env=entorno, check=False
    )
    return resultado.returncode


def main() -> int:
    if not (ROOT / "node_modules").is_dir():
        print("Falta node_modules/. Ejecute npm ci antes de las E2E.", file=sys.stderr)
        return 2

    with tempfile.TemporaryDirectory(prefix="ticontrol-e2e-") as temporal:
        base_temporal = Path(temporal)
        database = base_temporal / "e2e.sqlite3"
        entorno = os.environ.copy()
        entorno.update(
            {
                "DATABASE_URL": f"sqlite:///{database.as_posix()}",
                "DJANGO_SETTINGS_MODULE": "config.settings",
                "DJANGO_DEBUG": "True",
                "DJANGO_TESTING": "True",
                "DJANGO_SECRET_KEY": "e2e-isolated-only-" + "a" * 48,
                "DJANGO_ALLOWED_HOSTS": "127.0.0.1,localhost,testserver",
                "DJANGO_CSRF_TRUSTED_ORIGINS": BASE_URL,
                "DJANGO_SERVE_API_DOCS": "False",
                "E2E_BASE_URL": BASE_URL,
                "E2E_ISOLATED": "true",
                "E2E_SERVER_COMMAND": (
                    f'"{sys.executable}" ticontrol/manage.py runserver '
                    f"127.0.0.1:{PORT} --noreload"
                ),
            }
        )
        manage = [sys.executable, "manage.py"]
        for argumentos in (
            ["migrate", "--noinput", "--verbosity", "0"],
            ["seed_demo", "--reset", "--verbosity", "0"],
        ):
            codigo = ejecutar(
                [*manage, *argumentos], entorno, directorio=BACKEND
            )
            if codigo:
                return codigo

        npm = "npm.cmd" if os.name == "nt" else "npm"
        print(f"E2E aisladas: {BASE_URL}; base temporal destruida al finalizar.")
        return ejecutar([npm, "run", "test:e2e", "--"], entorno)


if __name__ == "__main__":
    raise SystemExit(main())
