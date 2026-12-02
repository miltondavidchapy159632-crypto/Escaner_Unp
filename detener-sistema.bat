@echo off
chcp 65001 >nul
title Control TI - Detener servidor
setlocal

REM ================================================================
REM  Sistema de Control TI - detiene el servidor de demostracion
REM  Uso:    detener-sistema.bat [puerto]
REM  Ej.:    detener-sistema.bat 8010
REM  Solo detiene el puerto indicado; los datos se conservan.
REM ================================================================

if "%~1"=="" (set PUERTO=8010) else (set PUERTO=%~1)

echo Deteniendo el servidor demo del puerto %PUERTO%...

powershell -NoProfile -Command "$puerto='%PUERTO%'; $procesos=@(Get-CimInstance Win32_Process | Where-Object { $_.Name -eq 'python.exe' -and $_.CommandLine -like '*manage.py*runserver*' -and ($_.CommandLine -like ('*127.0.0.1:'+$puerto+'*') -or $_.CommandLine -like ('*0.0.0.0:'+$puerto+'*')) }); if ($procesos.Count -eq 0) { Write-Host 'No habia un servidor demo activo en ese puerto.' } else { $procesos | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue; Write-Host ('Servidor detenido: PID '+$_.ProcessId) } }"

echo.
echo Servidor demo detenido. Las bases de datos conservan todos los datos.
echo (Si usas Docker, deten los contenedores con: docker compose down)
echo.
pause
