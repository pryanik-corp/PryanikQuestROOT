@echo off
chcp 65001 >nul
setlocal EnableExtensions
cd /d "%~dp0"
title PryanikQuestROOT - Meta Quest 3S

if exist "%~dp0platform-tools\adb.exe" set "PATH=%~dp0platform-tools;%PATH%"
if exist "%~dp0adb.exe" set "PATH=%~dp0;%PATH%"

where adb >nul 2>nul
if errorlevel 1 goto NOADB
goto MENU

:NOADB
echo.
echo [ОШИБКА] adb.exe не найден.
echo Установите Android Platform Tools и добавьте adb в PATH,
echo либо положите папку platform-tools (с adb.exe) рядом с root.bat.
echo.
pause
exit /b 1

:MENU
cls
echo ============================================================
echo            PryanikQuestROOT - root для Meta Quest 3S
echo ============================================================
echo  Поддерживается ТОЛЬКО: Meta Quest 3S (panther)
echo  Сборка: 4183210031400610   Ядро: 5.10.252-ge3ce31dc3774
echo  Перед запуском скрипт проверит версию шлема.
echo ============================================================
echo.
echo   [1] Root по проводу (USB)
echo   [2] Root по Wi-Fi (ввод IP шлема)
echo   [0] Выход
echo.
set "CHOICE="
set /p "CHOICE=Выберите 1 или 2 и нажмите Enter: "
if "%CHOICE%"=="1" goto USB
if "%CHOICE%"=="2" goto WIFI
if "%CHOICE%"=="0" exit /b 0
echo.
echo Неверный выбор.
timeout /t 2 >nul
goto MENU

:USB
echo.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0root.ps1" -Mode usb
set "RC=%ERRORLEVEL%"
goto END

:WIFI
echo.
set "QUESTIP="
set /p "QUESTIP=Введите IP шлема (например 192.168.1.50): "
if "%QUESTIP%"=="" goto WIFIEMPTY
echo.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0root.ps1" -Mode wifi -Ip "%QUESTIP%"
set "RC=%ERRORLEVEL%"
goto END

:WIFIEMPTY
echo IP не введён.
timeout /t 2 >nul
goto MENU

:END
echo.
if "%RC%"=="0" (echo Готово.) else (echo Завершено с ошибкой. Код: %RC%)
echo Нажмите любую клавишу для выхода...
pause >nul
exit /b %RC%
