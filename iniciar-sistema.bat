@echo off
chcp 65001 >nul
title Control TI - Servidor
setlocal EnableDelayedExpansion

REM ================================================================
REM  Sistema de Control TI - arranque local y Wi-Fi (Django + demo)
REM  Uso:    iniciar-sistema.bat [puerto] [wifi|local]
REM  Ej.:    iniciar-sistema.bat              (puerto 8010 en modo wifi)
REM          iniciar-sistema.bat 8010 local   (solo en esta PC)
REM  Modo Docker: ver ticontrol/README.md (docker compose up)
REM ================================================================

set PUERTO=8010
set MODO=wifi

if /I "%~1"=="local" (
    set MODO=local
) else if /I "%~1"=="wifi" (
    set MODO=wifi
) else if /I "%~1"=="lan" (
    set MODO=wifi
) else if not "%~1"=="" (
    set PUERTO=%~1
    if /I "%~2"=="local" set MODO=local
    if /I "%~2"=="wifi" set MODO=wifi
    if /I "%~2"=="lan" set MODO=wifi
)

set BIND=127.0.0.1
set IP=127.0.0.1
if /I "%MODO%"=="local" goto :config_listo

:detectar_wifi
set IP=
for /f "usebackq delims=" %%i in (`powershell -NoProfile -Command "$ip=(Get-NetIPAddress -AddressFamily IPv4 -InterfaceAlias 'Wi-Fi*' -ErrorAction SilentlyContinue | Where-Object { $_.IPAddress -notlike '127.*' -and $_.IPAddress -notlike '169.254.*' } | Select-Object -First 1 -ExpandProperty IPAddress); if(-not $ip){$ip=(Get-NetIPAddress -AddressFamily IPv4 | Where-Object { $_.IPAddress -notlike '127.*' -and $_.IPAddress -notlike '169.254.*' -and $_.InterfaceAlias -notlike '*Virtual*' -and $_.InterfaceAlias -notlike '*vEthernet*' -and $_.InterfaceAlias -notlike '*WSL*' -and $_.InterfaceAlias -notlike '*Loopback*' } | Select-Object -First 1 -ExpandProperty IPAddress)}; $ip"`) do set IP=%%i
if "!IP!"=="" (
    echo [AVISO] No se detecto una IP Wi-Fi/LAN. Se iniciara solo en modo local.
    set MODO=local
    set BIND=127.0.0.1
    set IP=127.0.0.1
    goto :config_listo
)
set MODO=wifi
set BIND=0.0.0.0
set DJANGO_ALLOWED_HOSTS=localhost,127.0.0.1,!IP!

:config_listo

cd /d "%~dp0ticontrol"

REM La demo usa una base independiente; la base real nunca se modifica.
set DATABASE_URL=sqlite:///demo.sqlite3

REM Usa el entorno virtual si existe; si no, el Python del sistema.
set PY=python
if exist ".venv\Scripts\python.exe" set PY=.venv\Scripts\python.exe
if exist "..\.venv\Scripts\python.exe" set PY=..\.venv\Scripts\python.exe

echo ================================================================
echo  Sistema de Control TI
echo ================================================================
echo [1/4] Aplicando migraciones...
%PY% manage.py migrate
if errorlevel 1 goto :error

echo [2/4] Verificando datos de demostracion...
%PY% manage.py shell -c "from apps.usuarios.models import Usuario; import sys; sys.exit(0 if Usuario.objects.exists() else 1)"
if errorlevel 1 (
    echo [3/4] Primera ejecucion: cargando datos de demostracion...
    %PY% manage.py seed_demo
    if errorlevel 1 goto :error
) else (
    echo [3/4] La base ya tiene datos: se conservan usuarios y cambios.
)

if /I "%MODO%"=="wifi" (
    echo [4/4] Demo accesible en la red local: http://!IP!:%PUERTO%/
    echo       Desde el celular abra exactamente esa URL.
    echo       En la app: toque Servidor ^> Buscar automaticamente.
    echo       Use solo una red de confianza: la demo tiene credenciales conocidas.
    echo       Si no conecta, permita Python en el firewall para la red actual.
) else (
    echo [4/4] Iniciando la demo en http://127.0.0.1:%PUERTO%/
)
echo  Base demo: ticontrol\demo.sqlite3
echo.
echo  Credenciales de demostracion:
echo    admin@ticontrol.local    / admin123   (Administrador)
echo    luis.garcia@ticontrol.local / tec123     (Tecnico)
echo    pedro.sanchez@ticontrol.local / tec123   (Tecnico)
echo    rosa.diaz@ticontrol.local / tec123      (Tecnico)
echo.
echo  Se abrira el navegador automaticamente.
echo  Para detener el sistema, cierre esta ventana (o Ctrl+C),
echo  o ejecute detener-sistema.bat
echo ================================================================

if /I "%MODO%"=="wifi" (
    start "" /min powershell -NoProfile -Command "Start-Sleep -Seconds 4; Start-Process 'http://!IP!:%PUERTO%/'"
) else (
    start "" /min powershell -NoProfile -Command "Start-Sleep -Seconds 4; Start-Process 'http://127.0.0.1:%PUERTO%/'"
)

%PY% manage.py runserver %BIND%:%PUERTO%

goto :eof

:error
echo.
echo Ocurrio un error. Revise los mensajes anteriores.
pause
exit /b 1
