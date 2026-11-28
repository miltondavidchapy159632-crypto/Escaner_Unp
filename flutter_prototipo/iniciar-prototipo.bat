@echo off
chcp 65001 >nul
title Control TI - Prototipo Flutter
setlocal

REM ================================================================
REM  Prototipo Flutter de Control TI
REM  Requiere Flutter 3.50+ (SDK oficial, no winget)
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
    echo [!] Faltan las carpetas de plataforma versionadas.
    echo     Restauralas desde git antes de continuar.
    pause
    exit /b 1
)

echo [1/1] Ejecutando el prototipo en Windows...
echo        (alternativa sin Visual Studio: flutter run -d edge)
flutter run -d windows

goto :eof

:error
echo.
echo Ocurrio un error. Revise los mensajes anteriores.
pause
exit /b 1
