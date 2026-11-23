@echo off
chcp 65001 >nul
title Control TI - Detener servidor
setlocal

REM ================================================================
REM  Sistema de Control TI - detiene el servidor de desarrollo
REM  (solo el proceso manage.py runserver; los datos se conservan)
REM ================================================================

echo Deteniendo el servidor de Control TI...

powershell -NoProfile -Command "Get-CimInstance Win32_Process | Where-Object { $_.Name -eq 'python.exe' -and $_.CommandLine -like '*manage.py*runserver*' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }"

echo.
echo Servidor detenido. La base de datos conserva todos los datos.
echo (Si usas Docker, deten los contenedores con: docker compose down)
echo.
pause
