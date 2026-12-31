@echo off
chcp 65001 >nul
cd /d "%~dp0"
title PryanikQuestROOT - UI

where python >nul 2>nul
if errorlevel 1 goto NOPY

where pythonw >nul 2>nul
if not errorlevel 1 (
  start "" pythonw "%~dp0winapp\quest_ui.py"
  exit /b 0
)
python "%~dp0winapp\quest_ui.py"
set "RC=%ERRORLEVEL%"
if not "%RC%"=="0" pause
exit /b %RC%

:NOPY
echo Python не найден. Установите Python 3 с python.org или используйте PryanikQuestROOT-1.0.2.exe из релиза.
pause
exit /b 1
