# Guía de instalación, compilación y distribución

**Versión:** 3.0.0+3  
**Fecha:** 02/12/2026  
**Estado:** Web compilada en local; Android y Windows requieren completar requisitos externos.

## 1. Requisitos

- Repositorio completo en una carpeta local con permisos de lectura/escritura.
- Flutter 3.50.1 y su SDK configurado.
- Python 3.13 y Docker Compose para el backend local.
- Android Studio/SDK y JDK para Android; los paquetes se descargan solo desde repositorios oficiales.
- Visual Studio con **Desarrollo de C++ para escritorio** para Windows.
- Windows: **Modo de desarrollador** habilitado para que Flutter pueda crear enlaces simbólicos. No se modificó esa configuración del sistema en esta entrega.
- Una API HTTPS accesible para producción y certificados válidos.

Verificar herramientas:

```bash
flutter doctor -v
python --version
docker compose version
```

## 2. Configuración de la API

El cliente se compila con `APP_ENV` y, opcionalmente, `API_BASE_URL`:

| Ambiente | Comportamiento sin `API_BASE_URL` |
|---|---|
| `dev` | `http://127.0.0.1:8000/api/` |
| `demo` | `http://127.0.0.1:8010/api/`; Android usa `10.0.2.2` para el emulador |
| `prod` | Falla si no se define `API_BASE_URL`; exige HTTPS |

La URL de producción debe terminar en `/api/` o el código agregará la barra final. No incluya credenciales en la URL.

```bash
flutter build web --release \
  --dart-define=APP_ENV=prod \
  --dart-define=API_BASE_URL=https://<servidor-aprobado>/api/
```

El refresco automático queda en 10 segundos. No usar `AUTO_REFRESH_SECONDS` para aumentarlo sin aprobación.

### Aislamiento de ambientes

- **8000:** entorno de datos reales; no ejecutar pruebas destructivas.
- **8010:** demo persistente de 140 dispositivos.
- **8123:** servidor temporal de E2E web con SQLite, destruido al finalizar.
- **8124:** API temporal de la aceptación Flutter Web, destruida al finalizar.
- **8130:** build estático temporal de Flutter Web para la aceptación Playwright.
- **4444:** WebDriver opcional para `flutter drive`; no lo usa la aceptación Playwright.
- Las credenciales demo (`admin123`, `tec123`, `sol123`) están bloqueadas por `check_production` en producción.
- No ejecutar `seed_demo` en producción.

## 3. Compilación Web

```bash
cd flutter_prototipo
flutter pub get
flutter analyze
flutter test
flutter build web --release \
  --dart-define=APP_ENV=prod \
  --dart-define=API_BASE_URL=https://<servidor-aprobado>/api/
```

Salida: `flutter_prototipo/build/web/`.

La compilación local de referencia usó `APP_ENV=demo` y finalizó correctamente. No equivale a una publicación productiva.

La aceptación automatizada de Flutter Web se ejecuta desde la raíz del repositorio:

```bash
python ticontrol/scripts/run_flutter_e2e.py
```

Crea SQLite temporal, sirve la API en `127.0.0.1:8124`, publica el build en `127.0.0.1:8130`, ejecuta 11 recorridos Playwright con Edge y guarda capturas en `DOCUMENTOS/capturas/flutter/`. El runner verifica que `API_BASE_URL` esté embebida en `main.dart.js`; `--skip-build` reutiliza el build existente. No usa los puertos 8000 ni 8010.

### Publicación de estáticos

1. Publique el contenido de `build/web/` en un proveedor HTTPS.
2. Configure todas las rutas de navegación para servir `index.html` sin cambiar su estado HTTP 200. `web/_redirects` contiene la regla para proveedores compatibles; valide la sintaxis del proveedor elegido.
3. Aplique `web/_headers` si el proveedor lo admite. Incluye `nosniff`, `X-Frame-Options: DENY`, `Referrer-Policy`, política de permisos y HSTS.
4. Configure caché inmutable de un año para `/assets/*` y sin caché para `index.html`, `flutter_bootstrap.js` y `flutter_service_worker.js`.
5. Si la Web y la API están en dominios distintos, añada únicamente el origen Web exacto a la configuración CORS del backend. No use `*` con credenciales.
6. Verifique HTTPS, login, renovación de token, rutas directas, consola, service worker y actualización de una versión anterior.

HSTS solo debe activarse después de confirmar que todos los subdominios afectados sirven HTTPS. La entrega no incluye una política CSP; debe evaluarse y probarse antes de añadirla.

## 4. Compilación Android

### APK de prueba sin Android Studio

El workflow `.github/workflows/ci.yml` incluye el job `android-debug`, que
compila `app-debug.apk` en un runner de GitHub cuando se hace push a `main` o
se ejecuta manualmente con `workflow_dispatch`. Para que el APK pueda acceder a
la API desde un teléfono, configure la variable de repositorio
`DEMO_API_BASE_URL` con una URL alcanzable y terminada en `/api/`, por ejemplo
`https://<servidor-aprobado>/api/` o `http://192.168.100.10:8010/api/`.
También puede ejecutarse manualmente con el input `api_base_url` para usar una
URL distinta sin editar el repositorio.

Sin esa variable ni el input, el workflow usa `http://10.0.2.2:8000/api/`, que
solo sirve para el emulador Android y no para un dispositivo físico. El artefacto se
descarga desde la ejecución del workflow en GitHub Actions y es un APK de
depuración: no sustituye la firma release ni las pruebas físicas.

Configurar la variable no recompila el APK por sí solo: después de guardarla hay
que ejecutar el workflow o hacer un push a `main`. Descargue el artefacto de la
ejecución nueva, no el de una ejecución anterior. Si Android rechaza la
instalación por diferencia de firma, desinstale primero la app de depuración
anterior e instale el APK nuevo.

La URL compilada es solo el valor inicial. Desde esta versión, el APK conserva
la dirección del servidor en el dispositivo y permite cambiarla desde la
pantalla de acceso con el botón **Servidor: … → Cambiar**. Al arrancar, si la
dirección local guardada no responde, la app busca automáticamente el servidor
en la red privada; el diálogo también incluye **Buscar automáticamente**. La
búsqueda explora el puerto 8010 y consulta únicamente `/health/`. Por eso,
después de instalar esta versión, un cambio de red o de IP no exige recompilar:
basta con abrir la app y dejar que detecte la nueva dirección.

### Demo en la misma Wi-Fi

Para probar un teléfono físico sin depender de un servidor público:

1. En el PC ejecute `iniciar-sistema.bat 8010 wifi`. El script detecta la IPv4
   de Wi-Fi, publica Django en `0.0.0.0:8010` y agrega esa IP a
   `DJANGO_ALLOWED_HOSTS`. Use solo una red de confianza: la demo tiene
   credenciales conocidas.
2. Desde el teléfono abra `http://<IP-del-PC>:8010/health/`. Si no responde,
   permita Python en el firewall de Windows para la red actual y confirme que
   ambos equipos están en la misma Wi-Fi.
3. Compile el APK con `http://<IP-del-PC>:8010/api/` (con `/api/` final),
   usando `DEMO_API_BASE_URL` o el input `api_base_url`, solo para dejar esa
   dirección como valor inicial. La IP puede cambiar; consulte la IPv4 actual
   con `ipconfig`.
4. Instale el APK. Si la conexión falla porque cambió la IP, al abrir la app
   se buscará automáticamente el servidor en la red local; si no lo encuentra,
   abra **Cambiar** junto a **Servidor** y use **Buscar automáticamente** o
   escriba la nueva dirección. La elección queda guardada para los próximos
   arranques.

No es necesario abrir el puerto 8010 en el router; basta con que el teléfono y
el PC estén en la misma red local. El APK que se haya descargado con la URL por
defecto apunta a `10.0.2.2:8000`, que solo funciona en el emulador; en ese caso
configure la dirección una vez desde la app.

### Preparación de firma

No existe firma de depuración para release ni credenciales organizacionales incluidas. La organización debe generar y custodiar su propio keystore.

Ejemplo en una estación segura, sustituyendo los valores:

```bash
keytool -genkeypair -v \
  -keystore ticontrol-release.jks \
  -alias ticontrol \
  -keyalg RSA -keysize 2048 -validity 10000
```

Cree `flutter_prototipo/android/key.properties` con la ruta absoluta del archivo y los secretos reales. El archivo está ignorado por Git:

```properties
storeFile=C:/ruta/segura/ticontrol-release.jks
storePassword=<secreto>
keyAlias=ticontrol
keyPassword=<secreto>
```

- Guarde el keystore y sus contraseñas en un gestor aprobado, con respaldo y dos custodios cuando sea posible.
- No los adjunte al repositorio, al paquete, al inventario público ni a una incidencia.
- Una pérdida del keystore impide actualizar una aplicación publicada con esa clave; siga la política de la tienda y conserve el historial de certificados.

### Compilar

```bash
cd flutter_prototipo
flutter build appbundle --release \
  --dart-define=APP_ENV=prod \
  --dart-define=API_BASE_URL=https://<servidor-aprobado>/api/
```

Salida prevista: `build/app/outputs/bundle/release/app-release.aab`.

También se puede generar un APK de distribución interna con `flutter build apk --release` si la organización no usa Play Store. Un AAB no se instala directamente como APK.

Configuración incluida:

- `applicationId`: `pe.edu.unp.ticontrol`.
- Nombre visible: `Control TI UNP`.
- Permiso de cámara y fallback manual.
- Cámara declarada como opcional para no excluir dispositivos sin ella.
- Tráfico cleartext deshabilitado en release; habilitado solo en debug.
- Copias de seguridad automáticas de Android deshabilitadas.
- Firma release condicionada a `key.properties`, sin fallback a la clave debug.

### Descarga desde el inicio de sesión

Para la demo en Render, genere el APK firmado con `--dart-define=APP_ENV=prod`
y `--dart-define=API_BASE_URL=https://ticontrol.onrender.com/api/`. Publique
el APK en una ubicación HTTPS de descarga directa, por ejemplo en una
versión de GitHub Releases. En `ticontrol.onrender.com`, el botón
**Descargar APK para Android** usa el APK de demo publicado por defecto.
Configure `DJANGO_ANDROID_APK_URL` para cambiar la URL o defina un valor
vacío explícito para ocultar el botón.

### Pruebas previas a distribución

- [ ] Compilar con SDK y firma real.
- [ ] Instalar en Android limpio y actualizar sobre la versión anterior.
- [ ] Probar cámara Code128, permiso denegado, cámara ausente y entrada manual.
- [ ] Probar los recorridos de los tres roles.
- [ ] Revisar versión, icono, nombre, orientación, teclado y red lenta.
- [ ] Registrar SHA-256 del AAB/APK y resultado.
- [ ] Completar ficha de tienda, clasificación de contenido y política de privacidad si se publica.

El 13/12/2026 se verificó el APK 3.0.0 de demo con su firma y la URL de la API
de Render. El SHA-256 del archivo `Control-TI-UNP-3.0.0-demo.apk` es
`7c815c991c82ec399be3572de141685d66fd7031fb8520542ac64a3c90bfd381`.
Quedan pendientes la instalación y la prueba de cámara en un teléfono.

## 5. Compilación Windows

Habilite el Modo de desarrollador y confirme `flutter doctor`.

```bash
cd flutter_prototipo
flutter build windows --release \
  --dart-define=APP_ENV=prod \
  --dart-define=API_BASE_URL=https://<servidor-aprobado>/api/
```

Salida prevista: `build/windows/x64/runner/Release/`, con `ticontrol.exe` y sus DLL/recursos.

Metadatos incluidos: nombre **Control TI**, compañía **Universidad Nacional de Piura**, versión derivada de `pubspec.yaml` y copyright 2026.

- No hay certificado de firma de código ni paquete MSIX configurado.
- Si la organización exige firma, use su certificado y proceso aprobado después de compilar.
- Windows puede mostrar SmartScreen para un binario sin firma; no eluda esa protección.
- Distribuya la carpeta completa. No copie únicamente `ticontrol.exe`.
- Pruebe instalación/ejecución en Windows limpio, actualización, lector USB, entrada manual, permisos de red y desinstalación.
- Registre versión y SHA-256 de los archivos distribuidos.

La compilación local quedó bloqueada por la falta de Modo de desarrollador; no se declara un ejecutable release aprobado.

## 6. Backend

El Blueprint [`render.yaml`](../render.yaml) prepara una demo pública con
PostgreSQL 16 en la misma región que Django. La API y el panel web salen por
HTTPS. El servicio se conecta a PostgreSQL por la red privada de Render.

### Primer despliegue en Render

1. Confirmar que la revisión a publicar pasó CI. En la cuenta de Render del
   equipo, elegir **New → Blueprint**, conectar el repositorio y seleccionar
   la rama base con los cambios aprobados.
2. Generar un secreto para Django en PowerShell con
   `python -c "import secrets; print(secrets.token_urlsafe(64))"`. Pegar el
   valor de al menos 50 caracteres en `DJANGO_SECRET_KEY` en el panel de
   Render. Conservar ese valor para los siguientes despliegues.
3. Completar `DJANGO_SUPERUSER_USERNAME`, `DJANGO_SUPERUSER_EMAIL` y
   `DJANGO_SUPERUSER_PASSWORD` en Render con la cuenta del responsable y una
   contraseña única. Render solicita esos valores al crear el Blueprint. Para
   un servicio existente, cargarlos desde **Environment**. [Variables del Blueprint](https://render.com/docs/blueprint-spec#prompting-for-secret-values)
4. Aplicar el Blueprint y revisar el log. El build reúne los estáticos. El
   inicio aplica migraciones, verifica producción y ejecuta `bootstrap_admin`
   antes de Gunicorn. En una base vacía, el comando crea el administrador. Si
   ya existen cuentas, el comando termina sin escribir en la base.
5. Verificar la URL pública y entrar al panel con el administrador. Después
   del primer acceso, retirar las tres variables `DJANGO_SUPERUSER_*` del
   servicio. Mantener `DJANGO_SECRET_KEY` y el enlace `DATABASE_URL`.
6. Registrar la URL, la revisión desplegada y la evidencia en el
   [inventario](INVENTARIO-ENTREGA.md) y el [acta](ACTA-ACEPTACION.md).

En el nivel gratuito, el servicio puede suspenderse por inactividad y
PostgreSQL vence a los 30 días. Para el uso institucional, acordar con los
responsables la retención de datos y los respaldos antes de cargar el inventario
real. [Límites de Render Free](https://render.com/docs/free)

### Comprobación pública

Desde PowerShell, reemplazar el dominio por el que muestre el servicio.

```powershell
$base = 'https://<servicio>.onrender.com'
Invoke-RestMethod "$base/health/"
curl.exe -I "$base/"
curl.exe -I "$base/api/docs/"
```

`/health/` debe devolver `status=ok` y `database=ok`. La página de inicio debe
responder por HTTPS y servir el CSS local. `/api/docs/`, `/api/schema/` y
`/api/redoc/` deben responder `404` con el Blueprint actual. Probar en el panel
el inicio y cierre de sesión, permisos por rol, una operación de inventario y
una de mantenimiento. Reservar `seed_demo` y los SQL de ejemplo para las pruebas
aisladas.

Si se publica Flutter Web por separado, compilar apuntando al backend HTTPS
verificado y agregar el origen exacto del cliente a CORS. Usar las instrucciones
de [configuración de la API](#2-configuración-de-la-api).

Para actualizar una base con datos, verificar antes la compatibilidad de las
migraciones con los clientes, tomar un respaldo y ensayar la restauración.
[Procedimiento de recuperación](PLAN-SOPORTE-REVERSION.md)

### Mantenimiento y monitoreo

- El arranque productivo ejecuta `python manage.py flushexpiredtokens` antes de Gunicorn.
- Para programar la limpieza diaria sin depender de despliegues, usar el programador del servidor con `docker compose run --rm -T web python manage.py flushexpiredtokens`.
- [`render.cron.example.yaml`](../render.cron.example.yaml) es una alternativa opcional para Render con costo; no se aplica con el blueprint gratuito y requiere aprobación explícita.
- Configurar un monitor HTTPS externo sobre `/health/` y alertas para fallos de respaldo, restauración, espacio de base y certificado TLS. Registrar responsable, umbral y canal de aviso.
- El procedimiento y los umbrales propuestos están en [PLAN-SOPORTE-REVERSION.md](PLAN-SOPORTE-REVERSION.md).

## 7. Evidencia que debe conservarse

| Artefacto | Evidencia mínima |
|---|---|
| Backend | Commit/release, migraciones, checks, URL, fecha y responsable |
| Web | Versión, hash del build, URL HTTPS y pruebas de navegador |
| Android | Versión, AAB/APK, SHA-256, certificado y matriz de dispositivos |
| Windows | Versión, carpeta/instalador, SHA-256, firma y equipo de prueba |
| Base | Fecha del último respaldo, restauración ensayada, RPO/RTO aprobados |
| Aceptación | Acta firmada e incidencias pendientes |

No almacenar secretos en esta evidencia. Use el inventario de custodios y ubicaciones aprobadas.
