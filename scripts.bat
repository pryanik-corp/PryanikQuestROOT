@echo off
chcp 65001 >nul
setlocal EnableExtensions EnableDelayedExpansion
cd /d "%~dp0"
title PryanikQuestROOT - scripts

if exist "%~dp0platform-tools\adb.exe" set "PATH=%~dp0platform-tools;%PATH%"
if exist "%~dp0adb.exe" set "PATH=%~dp0;%PATH%"

where adb >nul 2>nul
if errorlevel 1 goto NOADB
goto MENU

:NOADB
echo.
echo [ОШИБКА] adb.exe не найден.
echo Установите Android Platform Tools и добавьте adb в PATH,
echo либо положите папку platform-tools (с adb.exe) рядом с scripts.bat.
echo.
pause
exit /b 1

:MENU
cls
echo ============================================================
echo          PryanikQuestROOT - скрипты для Meta Quest 3S
echo ============================================================
echo  Скрипты берутся из папки scripts\
echo ============================================================
echo.
set "COUNT=0"
for %%F in ("%~dp0scripts\*.sh") do (
    set /a COUNT+=1
    set "SCRIPT_!COUNT!=%%~fF"
    set "SNAME_!COUNT!=%%~nxF"
    echo   [!COUNT!] %%~nxF
)
if "!COUNT!"=="0" (
    echo   В папке scripts нет скриптов .sh
    echo.
    pause
    exit /b 1
)
echo.
echo   [0] Выход
echo.
set "CHOICE="
set /p "CHOICE=Выберите скрипт и нажмите Enter: "
if "%CHOICE%"=="0" exit /b 0
if "%CHOICE%"=="" goto MENU
set "PICK="
for /l %%I in (1,1,!COUNT!) do (
    if "!CHOICE!"=="%%I" set "PICK=%%I"
)
if not defined PICK goto BAD
call set "SELECTED=%%SCRIPT_%PICK%%%"
call set "SNAME=%%SNAME_%PICK%%%"
goto RUN

:BAD
echo.
echo Неверный выбор.
timeout /t 2 >nul
goto MENU

:RUN
echo.
echo Поиск подключённого шлема...
set "SERIAL="
for /f "skip=1 tokens=1,2" %%A in ('adb devices 2^>nul') do (
    if "%%B"=="device" if not defined SERIAL set "SERIAL=%%A"
)
if not defined SERIAL goto NODEV

echo Шлем найден: %SERIAL%
echo Копирую %SNAME% в /data/local/tmp/ ...
adb -s %SERIAL% push "%SELECTED%" "/data/local/tmp/%SNAME%" >nul
if errorlevel 1 goto PUSHFAIL

set "SUOUT="
for /f "delims=" %%R in ('adb -s %SERIAL% shell "su -c id" 2^>nul') do set "SUOUT=%%R"
set "HASROOT="
echo !SUOUT! | findstr /c:"uid=0" >nul && set "HASROOT=1"
echo.
if defined HASROOT (
    echo Запуск от root: %SNAME%
    echo Для остановки нажмите Ctrl+C.
    echo.
    adb -s %SERIAL% shell "su -c 'sh /data/local/tmp/%SNAME%'"
) else (
    echo su недоступен - пробую запустить от adb shell: %SNAME%
    echo Для остановки нажмите Ctrl+C.
    echo.
    adb -s %SERIAL% shell "sh /data/local/tmp/%SNAME%"
)
goto END

:NODEV
echo.
echo [ОШИБКА] Шлем не найден по adb.
echo Подключите шлем по USB (с разрешённой отладкой) или по Wi-Fi ADB.
echo.
pause
exit /b 1

:PUSHFAIL
echo.
echo [ОШИБКА] Не удалось скопировать скрипт на шлем.
echo.
pause
exit /b 1

:END
echo.
echo Готово.
echo Нажмите любую клавишу для выхода...
pause >nul
exit /b 0
