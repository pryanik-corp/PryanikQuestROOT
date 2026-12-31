@echo off
chcp 65001 >nul
setlocal EnableExtensions EnableDelayedExpansion
cd /d "%~dp0"
title Блокировка обновлений Meta Quest

rem --- ищем adb: сначала в PATH, потом рядом со скриптом / в C:\platform-tools
where adb >nul 2>nul
if not errorlevel 1 goto ADB_OK
if exist "%~dp0platform-tools\adb.exe" set "PATH=%~dp0platform-tools;%PATH%"
if exist "%~dp0adb.exe" set "PATH=%~dp0;%PATH%"
if exist "C:\platform-tools\adb.exe" set "PATH=C:\platform-tools;%PATH%"
where adb >nul 2>nul
if errorlevel 1 goto NOADB
:ADB_OK

rem --- режим из командной строки: block | unblock | status | 1 | 2 | 3
set "ARG=%~1"
if /i "%ARG%"=="block" goto DO_BLOCK
if /i "%ARG%"=="1" goto DO_BLOCK
if /i "%ARG%"=="unblock" goto DO_UNBLOCK
if /i "%ARG%"=="2" goto DO_UNBLOCK
if /i "%ARG%"=="status" goto DO_STATUS
if /i "%ARG%"=="3" goto DO_STATUS

:MENU
cls
echo ============================================================
echo          Блокировка обновлений Meta Quest (через adb)
echo ============================================================
echo.
echo   [1] Заблокировать обновления
echo   [2] Разблокировать обновления
echo   [3] Проверить статус
echo   [0] Выход
echo.
echo   На прошивке v83+ com.oculus.updater защищён, поэтому блокировка
echo   идёт через persist.debug.oculus.disableota (нужен root, если флаги
echo   ещё не установлены).
echo.
set "CHOICE="
set /p "CHOICE=Выберите пункт и нажмите Enter: "
if "%CHOICE%"=="1" goto DO_BLOCK
if "%CHOICE%"=="2" goto DO_UNBLOCK
if "%CHOICE%"=="3" goto DO_STATUS
if "%CHOICE%"=="0" exit /b 0
echo.
echo Неверный выбор.
timeout /t 2 >nul
goto MENU

:DO_BLOCK
call :FIND_DEVICE || goto NO_DEVICE
echo.
echo [*] Шлем: %DEVICE%
call :CHECK_PROPS
if /i "!P_DISABLEOTA!"=="1" if /i "!P_ACTIVE!"=="true" (
  echo [i] OTA-флаги уже установлены: disableota=1, disable_active_ota_override=true.
  call :SHOW_STATUS
  echo.
  echo [ГОТОВО] Обновления уже заблокированы.
  goto END_OK
)
echo [*] Пробую отключить com.oculus.updater ^(способ для старых прошивок^)...
set "TMPOUT=%TEMP%\block_updates_pm.txt"
call adb -s %DEVICE% shell pm disable-user --user 0 com.oculus.updater > "%TMPOUT%" 2>&1
findstr /i /c:"new state: disabled" "%TMPOUT%" >nul
if not errorlevel 1 (
  for /f "usebackq delims=" %%L in ("%TMPOUT%") do echo     %%L
  call :SHOW_STATUS
  echo.
  echo [ГОТОВО] Обновления заблокированы ^(com.oculus.updater отключён^).
  goto END_OK
)
if exist "%TMPOUT%" (
  findstr /i /c:"protected package" "%TMPOUT%" >nul
  if not errorlevel 1 (
    echo [!] com.oculus.updater защищён ^(прошивка v83+^) - штатный способ не сработал.
  ) else (
    echo [!] Штатный способ не сработал:
    for /f "usebackq delims=" %%L in ("%TMPOUT%") do echo     %%L
  )
)
echo [*] Пробую через root ^(su^): setprop persist.debug.oculus.* ...
set "TMPOUT2=%TEMP%\block_updates_su.txt"
call adb -s %DEVICE% shell "su -c 'setprop persist.debug.oculus.disableota 1; setprop persist.debug.oculus.disable_active_ota_override true'" > "%TMPOUT2%" 2>&1
if exist "%TMPOUT2%" for /f "usebackq delims=" %%L in ("%TMPOUT2%") do echo     %%L
call :CHECK_PROPS
if /i "!P_DISABLEOTA!"=="1" if /i "!P_ACTIVE!"=="true" (
  call :SHOW_STATUS
  echo.
  echo [ГОТОВО] Обновления заблокированы ^(persist.debug.oculus.* установлены^).
  goto END_OK
)
echo.
echo [ОШИБКА] Не удалось заблокировать обновления.
echo На прошивке v83+ пакет com.oculus.updater защищён, а persist-свойства
echo меняются только из root. Варианты:
echo   1^) получить root ^(PryanikQuestROOT^) и снова выбрать [1];
echo   2^) выключить автообновление в шлеме: Настройки - Система - Обновление ПО;
echo   3^) заблокировать серверы обновлений на роутере/DNS.
goto END_FAIL

:DO_UNBLOCK
call :FIND_DEVICE || goto NO_DEVICE
echo.
echo [*] Шлем: %DEVICE%
call :CHECK_PROPS
if defined PROPS_BLOCKED (
  echo [*] Сбрасываю OTA-флаги через root ^(su^)...
  set "TMPOUT=%TEMP%\block_updates_su.txt"
  call adb -s %DEVICE% shell "su -c 'setprop persist.debug.oculus.disableota 0; setprop persist.debug.oculus.disable_active_ota_override false'" > "%TMPOUT%" 2>&1
  if exist "%TMPOUT%" for /f "usebackq delims=" %%L in ("%TMPOUT%") do echo     %%L
  call :CHECK_PROPS
  if defined PROPS_BLOCKED (
    echo.
    echo [ОШИБКА] Не удалось сбросить persist.debug.oculus.* - нужен root ^(su^).
    goto END_FAIL
  )
)
echo [*] Включаю com.oculus.updater...
for /f "delims=" %%L in ('adb -s %DEVICE% shell pm enable --user 0 com.oculus.updater 2^>^&1') do echo     %%L
call :SHOW_STATUS
echo.
echo [ГОТОВО] Обновления снова разрешены.
goto END_OK

:DO_STATUS
call :FIND_DEVICE || goto NO_DEVICE
echo.
echo [*] Шлем: %DEVICE%
call :SHOW_STATUS
echo.
if "%~1"=="" pause
exit /b 0

rem ---------------------------------------------------------------- подпрограммы
:FIND_DEVICE
set "DEVICE="
set "ANYDEV="
for /f "skip=1 tokens=1,2" %%a in ('adb devices 2^>nul') do (
  if "%%b"=="device" (
    if not defined ANYDEV set "ANYDEV=%%a"
    echo %%a | findstr /i "_adb-tls-connect" >nul
    if errorlevel 1 if not defined DEVICE set "DEVICE=%%a"
  )
)
if not defined DEVICE if defined ANYDEV set "DEVICE=!ANYDEV!"
if not defined DEVICE exit /b 1
exit /b 0

:CHECK_PROPS
set "RET="
for /f "delims=" %%L in ('adb -s %DEVICE% shell getprop persist.debug.oculus.disableota 2^>nul') do set "RET=%%L"
set "P_DISABLEOTA=!RET!"
set "RET="
for /f "delims=" %%L in ('adb -s %DEVICE% shell getprop persist.debug.oculus.disable_active_ota_override 2^>nul') do set "RET=%%L"
set "P_ACTIVE=!RET!"
set "PROPS_BLOCKED="
if /i "!P_DISABLEOTA!"=="1" set "PROPS_BLOCKED=1"
if /i "!P_ACTIVE!"=="true" set "PROPS_BLOCKED=1"
exit /b 0

:SHOW_STATUS
call :CHECK_PROPS
set "PKG_DISABLED="
for /f "delims=" %%L in ('adb -s %DEVICE% shell "pm list packages -d" 2^>nul') do (
  echo %%L | findstr /i "com.oculus.updater" >nul
  if not errorlevel 1 set "PKG_DISABLED=1"
)
set "BLOCKED="
if defined PROPS_BLOCKED set "BLOCKED=1"
if defined PKG_DISABLED set "BLOCKED=1"
if defined BLOCKED (
  echo [*] Статус: обновления ЗАБЛОКИРОВАНЫ
) else (
  echo [*] Статус: обновления ВКЛЮЧЕНЫ
)
set "PD=!P_DISABLEOTA!"
set "PA=!P_ACTIVE!"
if "!PD!"=="" set "PD=(не задано)"
if "!PA!"=="" set "PA=(не задано)"
echo     persist.debug.oculus.disableota = !PD!
echo     persist.debug.oculus.disable_active_ota_override = !PA!
if defined PKG_DISABLED (
  echo     com.oculus.updater: отключён
) else (
  echo     com.oculus.updater: активен
)
exit /b 0

rem ---------------------------------------------------------------- ошибки/выход
:NOADB
echo.
echo [ОШИБКА] adb.exe не найден.
echo Установите Android Platform Tools и добавьте adb в PATH,
echo либо положите папку platform-tools (с adb.exe) рядом с этим файлом.
echo.
if "%~1"=="" pause
exit /b 1

:NO_DEVICE
echo.
echo [ОШИБКА] Шлем не найден (нет adb-устройства в состоянии "device").
echo.
echo   1) Подключите шлем по USB и разрешите отладку на шлеме,
echo      либо включите «Беспроводную отладку» и выполните: adb connect IP:5555
echo   2) Проверьте список устройств: adb devices
echo   3) Если статус unauthorized - подтвердите запрос на шлеме.
echo.
if "%~1"=="" pause
exit /b 1

:END_OK
echo.
if "%~1"=="" pause
exit /b 0

:END_FAIL
echo.
if "%~1"=="" pause
exit /b 1
