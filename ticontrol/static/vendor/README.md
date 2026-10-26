# Dependencias frontend locales

Estas copias permiten ejecutar la demo sin conexión a internet. No editar los archivos minificados.

| Librería | Versión | Archivo(s) | Origen |
|---|---|---|---|
| Bootstrap | 5.3.3 | `bootstrap/bootstrap.min.css`, `bootstrap/bootstrap.bundle.min.js` | https://cdn.jsdelivr.net/npm/bootstrap@5.3.3/ |
| Bootstrap Icons | 1.11.3 | `bootstrap-icons/bootstrap-icons.min.css`, `bootstrap-icons/fonts/*` | https://cdn.jsdelivr.net/npm/bootstrap-icons@1.11.3/ |
| jQuery | 3.7.1 | `jquery/jquery.min.js` | https://code.jquery.com/jquery-3.7.1.min.js |
| DataTables | 2.1.8 | `datatables/dataTables.min.js`, `datatables/dataTables.bootstrap5.min.js`, `datatables/dataTables.bootstrap5.min.css` | https://cdn.datatables.net/2.1.8/ |
| JsBarcode | 3.11.6 | `jsbarcode/JsBarcode.all.min.js`, `jsbarcode/LICENSE.txt` | https://github.com/lindell/JsBarcode |
| ZXing | 0.21.3 | `zxing/zxing-library.min.js`, `zxing/LICENSE.txt` | https://github.com/zxing-js/library |

## Cómo actualizar

1. Descargar la nueva versión desde los orígenes indicados.
2. Mantener la misma estructura de carpetas; Bootstrap Icons busca sus fuentes en `fonts/`.
3. Probar login, las tres tablas DataTables, el escáner y el layout responsive.
4. Imprimir una etiqueta Code128 y comprobar que se puede volver a escanear.
5. Actualizar la versión en este archivo y en `MANUAL-Frontend-TI.md`.

## Licencias

- Bootstrap: MIT — https://github.com/twbs/bootstrap/blob/main/LICENSE
- Bootstrap Icons: MIT — https://github.com/twbs/icons/blob/main/LICENSE
- jQuery: MIT — https://jquery.org/license/
- DataTables: MIT — https://datatables.net/license/mit
- JsBarcode: MIT — https://github.com/lindell/JsBarcode/blob/master/MIT-LICENSE.txt
- ZXing: MIT según metadatos npm; se conserva el `LICENSE.txt` Apache-2.0 incluido en la distribución — https://github.com/zxing-js/library

Las licencias pertenecen a sus autores originales. Estas copias se incluyen únicamente para el funcionamiento académico del proyecto.
