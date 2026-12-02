#!/usr/bin/env python
"""Ejecuta la aceptación E2E del cliente Flutter Web en un entorno aislado.

Levanta Django con una base SQLite temporal en el puerto 8124, publica el
build de Flutter Web en el puerto 8130 y ejecuta Playwright. Nunca usa los
puertos 8000 (datos reales), 8010 (demo persistente) ni 8123 (E2E web).
"""
from __future__ import annotations

import argparse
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
WEB_BUILD = FLUTTER / "build" / "web"
API_PORT = 8124
WEB_PORT = 8130
API_URL = f"http://127.0.0.1:{API_PORT}"
WEB_URL = f"http://127.0.0.1:{WEB_PORT}"
PUERTOS_PROHIBIDOS = {8000, 8010}


class ErrorEntorno(RuntimeError):
    """Falla controlada del entorno de pruebas."""


def _comando_ejecutable(nombre: str) -> str:
    ruta = shutil.which(nombre)
    if not ruta:
        raise ErrorEntorno(f"No se encontró {nombre} en PATH.")
    return ruta


def _puerto_libre(puerto: int) -> bool:
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as sock:
        sock.settimeout(0.4)
        return sock.connect_ex(("127.0.0.1", puerto)) != 0


def _esperar_url(url: str, *, timeout: float = 120) -> None:
    limite = time.monotonic() + timeout
    ultimo_error: Exception | None = None
    while time.monotonic() < limite:
        try:
            with urllib.request.urlopen(url, timeout=2) as respuesta:
                if respuesta.status < 500:
                    return
        except (urllib.error.URLError, TimeoutError, ConnectionError) as error:
            ultimo_error = error
        time.sleep(0.5)
    raise ErrorEntorno(f"El servidor {url} no respondió: {ultimo_error}")


def _detener(proceso: subprocess.Popen[str]) -> None:
    if proceso.poll() is not None:
        return
    if os.name == "nt":
        subprocess.run(
            ["taskkill", "/PID", str(proceso.pid), "/T", "/F"],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            check=False,
        )
    else:
        proceso.terminate()
    try:
        proceso.wait(timeout=10)
    except subprocess.TimeoutExpired:
        proceso.kill()


def _construir_web() -> None:
    flutter = _comando_ejecutable("flutter")
    api_url = f"{API_URL}/api/"
    comando = (
        f'"{flutter}" build web --release '
        f"--dart-define=APP_ENV=demo "
        f"--dart-define=API_BASE_URL={api_url}"
    )
    print(f"Compilando Flutter Web para {api_url} ...")
    resultado = subprocess.run(comando, cwd=FLUTTER, shell=True, check=False)
    if resultado.returncode:
        raise ErrorEntorno("Falló flutter build web.")
    if not (WEB_BUILD / "index.html").is_file():
        raise ErrorEntorno(f"No se generó {WEB_BUILD / 'index.html'}.")

    main_js = WEB_BUILD / "main.dart.js"
    contenido = main_js.read_text(encoding="utf-8", errors="ignore")
    if api_url not in contenido:
        print(
            "El build no incluyó API_BASE_URL; se limpia la caché y se reintenta.",
            file=sys.stderr,
        )
        subprocess.run(
            f'"{flutter}" clean', cwd=FLUTTER, shell=True, check=False
        )
        resultado = subprocess.run(comando, cwd=FLUTTER, shell=True, check=False)
        if resultado.returncode:
            raise ErrorEntorno("Falló flutter build web tras limpiar la caché.")
        contenido = main_js.read_text(encoding="utf-8", errors="ignore")
        if api_url not in contenido:
            raise ErrorEntorno(
                "El build de Flutter no incorporó API_BASE_URL. "
                "Verifique la versión de Flutter y la caché de compilación."
            )


def _arrancar_servicios(
    entorno: dict[str, str], base_temporal: Path
) -> tuple[subprocess.Popen[str], subprocess.Popen[str], Path, Path]:
    log_api = base_temporal / "django.log"
    log_web = base_temporal / "web.log"
    salida_api = log_api.open("w", encoding="utf-8")
    salida_web = log_web.open("w", encoding="utf-8")

    api = subprocess.Popen(
        [
            sys.executable,
            "manage.py",
            "runserver",
            f"127.0.0.1:{API_PORT}",
            "--noreload",
        ],
        cwd=BACKEND,
        env=entorno,
        stdout=salida_api,
        stderr=subprocess.STDOUT,
        text=True,
    )
    web = subprocess.Popen(
        [
            sys.executable,
            "-m",
            "http.server",
            str(WEB_PORT),
            "--bind",
            "127.0.0.1",
            "--directory",
            str(WEB_BUILD),
        ],
        cwd=ROOT,
        env=entorno,
        stdout=salida_web,
        stderr=subprocess.STDOUT,
        text=True,
    )
    return api, web, log_api, log_web


def _mostrar_log(ruta: Path, titulo: str) -> None:
    if not ruta.is_file():
        return
    contenido = ruta.read_text(encoding="utf-8", errors="replace").strip()
    if contenido:
        print(f"\n--- {titulo} (últimas líneas) ---", file=sys.stderr)
        print("\n".join(contenido.splitlines()[-80:]), file=sys.stderr)


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        description="Aceptación E2E de Flutter Web con backend aislado."
    )
    parser.add_argument(
        "--skip-build",
        action="store_true",
        help="Reutiliza flutter_prototipo/build/web ya compilado.",
    )
    parser.add_argument(
        "--headed",
        action="store_true",
        help="Muestra el navegador durante la ejecución.",
    )
    parser.add_argument(
        "playwright_args",
        nargs=argparse.REMAINDER,
        help="Argumentos adicionales para `playwright test` (tras --).",
    )
    args = parser.parse_args(argv)

    if not (ROOT / "node_modules").is_dir():
        print("Falta node_modules/. Ejecute npm ci antes de las E2E.", file=sys.stderr)
        return 2
    for puerto in (API_PORT, WEB_PORT):
        if puerto in PUERTOS_PROHIBIDOS:
            print(f"Puerto prohibido: {puerto}.", file=sys.stderr)
            return 2
        if not _puerto_libre(puerto):
            print(
                f"El puerto {puerto} está ocupado. Cierre el proceso que lo usa "
                "antes de ejecutar la aceptación Flutter.",
                file=sys.stderr,
            )
            return 2

    if not args.skip_build:
        try:
            _construir_web()
        except ErrorEntorno as error:
            print(error, file=sys.stderr)
            return 2
    elif not (WEB_BUILD / "index.html").is_file():
        print(
            f"No existe {WEB_BUILD / 'index.html'}; compile sin --skip-build.",
            file=sys.stderr,
        )
        return 2

    playwright_args = list(args.playwright_args)
    if playwright_args and playwright_args[0] == "--":
        playwright_args.pop(0)

    with tempfile.TemporaryDirectory(prefix="ticontrol-flutter-e2e-") as temporal:
        base_temporal = Path(temporal)
        database = base_temporal / "flutter-e2e.sqlite3"
        entorno = os.environ.copy()
        entorno.update(
            {
                "DATABASE_URL": f"sqlite:///{database.as_posix()}",
                "DJANGO_SETTINGS_MODULE": "config.settings",
                "DJANGO_DEBUG": "True",
                "DJANGO_TESTING": "True",
                "DJANGO_SECRET_KEY": "flutter-e2e-isolated-only-" + "b" * 48,
                "DJANGO_ALLOWED_HOSTS": "127.0.0.1,localhost,testserver",
                "DJANGO_CSRF_TRUSTED_ORIGINS": f"{WEB_URL},{API_URL}",
                "DJANGO_CORS_ALLOWED_ORIGINS": WEB_URL,
                "DJANGO_SERVE_API_DOCS": "False",
                "E2E_FLUTTER_BASE_URL": WEB_URL,
                "E2E_API_BASE_URL": API_URL,
                "E2E_HEADED": "1" if args.headed else "0",
            }
        )

        manage = [sys.executable, "manage.py"]
        for argumentos in (
            ["migrate", "--noinput", "--verbosity", "0"],
            ["seed_demo", "--reset", "--verbosity", "0"],
        ):
            resultado = subprocess.run(
                [*manage, *argumentos],
                cwd=BACKEND,
                env=entorno,
                check=False,
            )
            if resultado.returncode:
                return resultado.returncode

        api = web = None
        log_api = log_web = base_temporal / "sin-log.txt"
        try:
            api, web, log_api, log_web = _arrancar_servicios(
                entorno, base_temporal
            )
            _esperar_url(f"{API_URL}/health/")
            _esperar_url(f"{WEB_URL}/")
            print(
                f"Flutter Web: {WEB_URL} · API: {API_URL} · "
                "base temporal destruida al finalizar."
            )
            node = _comando_ejecutable("node")
            comando = [
                node,
                str(ROOT / "node_modules" / "@playwright" / "test" / "cli.js"),
                "test",
                "--config",
                "playwright.flutter.config.cjs",
                *playwright_args,
            ]
            resultado = subprocess.run(comando, cwd=ROOT, env=entorno, check=False)
            if resultado.returncode:
                _mostrar_log(log_api, "Django")
                _mostrar_log(log_web, "Servidor Web")
            return resultado.returncode
        finally:
            if web is not None:
                _detener(web)
            if api is not None:
                _detener(api)


if __name__ == "__main__":
    raise SystemExit(main())
