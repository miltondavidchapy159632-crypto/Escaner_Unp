#!/usr/bin/env python
"""Ejecuta integración Flutter contra SQLite temporal en el puerto 8123."""
from __future__ import annotations

import os
import shutil
import socket
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
BACKEND = ROOT / "ticontrol"
FLUTTER = ROOT / "flutter_prototipo"
PORT = "8123"
WEB_PORT = "8124"
DRIVER_PORT = "4444"
BASE_URL = f"http://127.0.0.1:{PORT}"


def ejecutar(
    comando: list[str], entorno: dict[str, str], *, directorio: Path = ROOT
) -> int:
    return subprocess.run(comando, cwd=directorio, env=entorno, check=False).returncode


def esperar_http(
    url: str, proceso: subprocess.Popen[bytes], *, descripcion: str
) -> None:
    for _ in range(60):
        if proceso.poll() is not None:
            raise RuntimeError(f"{descripcion} terminó antes de estar listo.")
        try:
            with urllib.request.urlopen(url, timeout=1) as respuesta:
                if respuesta.status == 200:
                    return
        except (urllib.error.URLError, TimeoutError):
            pass
        time.sleep(0.5)
    raise RuntimeError(f"{descripcion} no respondió a tiempo.")


def detener(proceso: subprocess.Popen[bytes]) -> None:
    if proceso.poll() is not None:
        return
    proceso.terminate()
    try:
        proceso.wait(timeout=10)
    except subprocess.TimeoutExpired:
        proceso.kill()
        proceso.wait(timeout=5)


def main() -> int:
    flutter = "flutter.bat" if os.name == "nt" else "flutter"
    if shutil.which(flutter) is None:
        print("Falta Flutter en PATH.", file=sys.stderr)
        return 2

    edge = Path(r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe")
    chrome = os.environ.get("CHROME_EXECUTABLE", "").strip()
    if chrome and Path(chrome).is_file():
        navegador = "chrome"
        binario_navegador = Path(chrome)
    elif edge.is_file():
        navegador = "edge"
        binario_navegador = edge
    else:
        navegador = "chrome"
        binario_navegador = None
    variable_driver = "MSEDGEDRIVER" if navegador == "edge" else "CHROMEDRIVER"
    base_driver = "msedgedriver" if navegador == "edge" else "chromedriver"
    nombre_driver = f"{base_driver}{'.exe' if os.name == 'nt' else ''}"
    driver = os.environ.get(variable_driver) or shutil.which(nombre_driver)
    if not driver or not Path(driver).is_file():
        print(
            f"Falta {nombre_driver} compatible con {navegador}. "
            f"Añádelo a PATH o define {variable_driver}.",
            file=sys.stderr,
        )
        return 2

    for puerto in (PORT, WEB_PORT, DRIVER_PORT):
        with socket.socket() as sonda:
            if sonda.connect_ex(("127.0.0.1", int(puerto))) == 0:
                print(
                    f"El puerto {puerto} ya está ocupado. No se usará un servidor ajeno.",
                    file=sys.stderr,
                )
                return 2

    with tempfile.TemporaryDirectory(prefix="ticontrol-flutter-integration-") as temporal:
        database = Path(temporal) / "integration.sqlite3"
        copia_flutter = Path(temporal) / "flutter_prototipo"
        # Una copia solo Web evita exigir simbólicos de plugins de escritorio en Windows.
        shutil.copytree(
            FLUTTER,
            copia_flutter,
            ignore=shutil.ignore_patterns(
                "android",
                "ios",
                "windows",
                "linux",
                "macos",
                "build",
                ".dart_tool",
                ".flutter-plugins-dependencies",
                ".git",
            ),
        )
        entorno = os.environ.copy()
        entorno.update(
            {
                "DATABASE_URL": f"sqlite:///{database.as_posix()}",
                "DJANGO_SETTINGS_MODULE": "config.settings",
                "DJANGO_DEBUG": "True",
                "DJANGO_TESTING": "True",
                "DJANGO_SECRET_KEY": "flutter-integration-isolated-" + "a" * 48,
                "DJANGO_ALLOWED_HOSTS": "127.0.0.1,localhost,testserver",
                "DJANGO_CSRF_TRUSTED_ORIGINS": BASE_URL,
                "DJANGO_SERVE_API_DOCS": "False",
            }
        )
        if binario_navegador is not None:
            entorno.setdefault("CHROME_EXECUTABLE", str(binario_navegador))

        manage = [sys.executable, "manage.py"]
        for argumentos in (
            ["migrate", "--noinput", "--verbosity", "0"],
            ["seed_demo", "--reset", "--verbosity", "0"],
        ):
            codigo = ejecutar([*manage, *argumentos], entorno, directorio=BACKEND)
            if codigo:
                return codigo

        servidor = subprocess.Popen(
            [*manage, "runserver", f"127.0.0.1:{PORT}", "--noreload"],
            cwd=BACKEND,
            env=entorno,
        )
        proceso_driver: subprocess.Popen[bytes] | None = None
        try:
            esperar_http(
                f"{BASE_URL}/health/",
                servidor,
                descripcion="El servidor temporal",
            )
            proceso_driver = subprocess.Popen(
                [driver, f"--port={DRIVER_PORT}"],
                cwd=BACKEND,
                env=entorno,
            )
            esperar_http(
                f"http://127.0.0.1:{DRIVER_PORT}/status",
                proceso_driver,
                descripcion="El WebDriver",
            )
            print(f"Integración Flutter aislada: {BASE_URL}; SQLite temporal.")
            return ejecutar(
                [
                    flutter,
                    "drive",
                    "--driver=test_driver/integration_test.dart",
                    "--target=integration_test/auth_sync_test.dart",
                    "-d",
                    "web-server",
                    f"--web-port={WEB_PORT}",
                    "--web-hostname=127.0.0.1",
                    f"--browser-name={navegador}",
                    f"--driver-port={DRIVER_PORT}",
                    "--headless",
                    "--timeout=300",
                    "--dart-define=APP_ENV=dev",
                    f"--dart-define=API_BASE_URL={BASE_URL}/api/",
                ],
                entorno,
                directorio=copia_flutter,
            )
        except RuntimeError as error:
            print(str(error), file=sys.stderr)
            return 2
        finally:
            if proceso_driver is not None:
                detener(proceso_driver)
            detener(servidor)


if __name__ == "__main__":
    raise SystemExit(main())
