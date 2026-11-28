@echo off
chcp 65001 >nul
title Control TI - Servidor
setlocal

REM ================================================================
REM  Sistema de Control TI - arranque local (Django + base demo)
REM  Uso:    iniciar-sistema.bat [puerto]
REM  Ej.:    iniciar-sistema.bat 8010
REM  Modo Docker: ver ticontrol/README.md (docker compose up)
REM ================================================================

if "%~1"=="" (set PUERTO=8010) else (set PUERTO=%~1)

cd /d "%~dp0ticontrol"

REM La demo usa una base independiente; la base real nunca se modifica.
set DATABASE_URL=sqlite:///demo.sqlite3

REM Usa el entorno virtual si existe; si no, el Python del sistema.
set PY=python
if exist ".venv\Scripts\python.exe" set PY=.venv\Scripts\python.exe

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

echo [4/4] Iniciando la demo en http://127.0.0.1:%PUERTO%/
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

start "" /min powershell -NoProfile -Command "Start-Sleep -Seconds 4; Start-Process 'http://127.0.0.1:%PUERTO%/'"

%PY% manage.py runserver 127.0.0.1:%PUERTO%

goto :eof

:error
echo.
echo Ocurrio un error. Revise los mensajes anteriores.
pause
exit /b 1
