#!/usr/bin/env python
"""Valida OpenAPI y comprueba la paridad de rutas del cliente Flutter.

El esquema se genera y valida con ``manage.py spectacular``. Después se leen
las llamadas a la API declaradas en los repositorios Flutter y se verifica que
cada método y ruta exista en el esquema. Falla con código distinto de cero si
hay rutas sin documentar, de modo que CI detecte la deriva entre backend y
cliente.
"""

from __future__ import annotations

import argparse
import re
import subprocess
import sys
import tempfile
from pathlib import Path

import yaml


RAIZ = Path(__file__).resolve().parents[2]
FLUTTER_LIB = RAIZ / "flutter_prototipo" / "lib"
MANAGE = RAIZ / "ticontrol" / "manage.py"
LLAMADA_API = re.compile(
    r"\.(get|post|patch|put|delete)(?:<[^(]*>)?\s*\(\s*'([^']+)'",
    re.MULTILINE,
)
ARCHIVOS_CLIENTE = [
    *sorted((FLUTTER_LIB / "features").glob("*/data/*_repository.dart")),
    FLUTTER_LIB / "core" / "network" / "token_refresher.dart",
]


def normalizar_ruta(ruta: str) -> str | None:
    """Convierte una ruta relativa de Dio en una ruta OpenAPI normalizada."""
    ruta = ruta.strip()
    if not ruta or ruta.startswith(("http://", "https://")):
        return None
    if ruta.startswith("/api/"):
        ruta = ruta[5:]
    elif ruta.startswith("/"):
        return None
    ruta = ruta.split("?", 1)[0].split("#", 1)[0]
    ruta = re.sub(r"\$\{[^}]+\}", "{param}", ruta)
    ruta = re.sub(r"\$[A-Za-z_][A-Za-z0-9_]*", "{param}", ruta)
    if not ruta.endswith("/"):
        ruta += "/"
    return f"/api/{ruta}"


def clave_ruta(ruta: str) -> str:
    """Ignora el nombre del parámetro al comparar rutas."""
    return re.sub(r"\{[^}]+\}", "{}", ruta)


def extraer_rutas_flutter() -> dict[tuple[str, str], set[str]]:
    encontradas: dict[tuple[str, str], set[str]] = {}
    for archivo in ARCHIVOS_CLIENTE:
        texto = archivo.read_text(encoding="utf-8", errors="ignore")
        for coincidencia in LLAMADA_API.finditer(texto):
            metodo = coincidencia.group(1).upper()
            ruta = normalizar_ruta(coincidencia.group(2))
            if ruta is None:
                continue
            origen = str(archivo.relative_to(RAIZ))
            encontradas.setdefault((metodo, clave_ruta(ruta)), set()).add(origen)
    return encontradas


def generar_esquema(destino: Path) -> dict:
    comando = [
        sys.executable,
        str(MANAGE),
        "spectacular",
        "--file",
        str(destino),
        "--validate",
    ]
    resultado = subprocess.run(
        comando,
        cwd=MANAGE.parent,
        check=False,
        capture_output=True,
        text=True,
    )
    if resultado.returncode:
        sys.stderr.write(resultado.stdout)
        sys.stderr.write(resultado.stderr)
        raise SystemExit("El esquema OpenAPI no pasó la validación.")
    return yaml.safe_load(destino.read_text(encoding="utf-8"))


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--mostrar-rutas",
        action="store_true",
        help="Imprime cada método y ruta Flutter verificados.",
    )
    args = parser.parse_args()

    with tempfile.TemporaryDirectory() as temporal:
        esquema = generar_esquema(Path(temporal) / "schema.yaml")

    rutas_esquema = {
        clave_ruta(ruta): {metodo.lower() for metodo in operaciones}
        for ruta, operaciones in (esquema.get("paths") or {}).items()
    }
    rutas_flutter = extraer_rutas_flutter()

    faltantes: list[tuple[str, str, set[str]]] = []
    for (metodo, ruta), origenes in sorted(rutas_flutter.items()):
        if metodo.lower() not in rutas_esquema.get(ruta, set()):
            faltantes.append((metodo, ruta, origenes))

    if args.mostrar_rutas:
        for (metodo, ruta), origenes in sorted(rutas_flutter.items()):
            print(f"{metodo:6} {ruta}  ({', '.join(sorted(origenes))})")

    if faltantes:
        print("Rutas de Flutter ausentes en OpenAPI:", file=sys.stderr)
        for metodo, ruta, origenes in faltantes:
            print(
                f"  {metodo} {ruta} usada en {', '.join(sorted(origenes))}",
                file=sys.stderr,
            )
        return 1

    print(
        "OpenAPI válido y paridad Flutter correcta: "
        f"{len(rutas_flutter)} métodos/rutas verificados."
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
