@echo off
chcp 65001 >nul
title Control TI - Prototipo Flutter
setlocal

REM ================================================================
REM  Prototipo Flutter de Control TI
REM  Requiere Flutter instalado (winget install --id Google.Flutter)
REM ================================================================

cd /d "%~dp0"

where flutter >nul 2>nul
if errorlevel 1 (
    echo [!] Flutter no esta instalado o no esta en el PATH.
    echo     Descarga el SDK oficial de Flutter:
    echo     https://docs.flutter.dev/get-started/install/windows
    echo     Descomprimelo y agrega flutter\bin al PATH.
    pause
    exit /b 1
)

if not exist "windows" (
    echo [1/2] Generando los archivos de plataforma (primera vez)...
    flutter create . --platforms=windows,android,web
    if errorlevel 1 goto :error
) else (
    echo [1/2] Archivos de plataforma ya generados.
)

echo [2/2] Ejecutando el prototipo en Windows...
echo        (tambien puedes usar: flutter run -d chrome)
flutter run -d windows

goto :eof

:error
echo.
echo Ocurrio un error. Revise los mensajes anteriores.
pause
exit /b 1
