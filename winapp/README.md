# PryanikQuestROOT — Windows-приложение (`PryanikQuestROOT-1.0.5.exe`)

Исходники и сборка автономного ПК-UI для **Meta Quest 3S** (`panther`).
Готовый exe — один файл для Windows x64: Python, Pillow, tkinter, `adb`, `root.ps1` и `payload/` уже внутри, устанавливать Python на ПК не нужно.

## Состав папки

| Файл | Назначение |
|---|---|
| `quest_ui.py` | Исходный код приложения (tkinter + Pillow): окно 960×564, карточка устройства (вкл. «Обновления ОС»), кнопки Root по USB / Wi-Fi, «Заблокировать обновление» / «Вернуть обновление ОС», «Проверить обновления» с окном «Отмена»/«Загрузить», живой лог, проверка и автообновление `PryanikQuestROOT.apk` на шлеме через GitHub Release |
| `build_exe.ps1` | Скрипт сборки exe через PyInstaller (собирает всё содержимое в один файл) |
| `version_info.txt` | Метаданные Windows для exe: `FileVersion 1.0.5.0`, `ProductVersion 1.0.5`, описание, имя |
| `ui_assets/` | Картинка передней части Quest 3S (`quest3s_front.png`), её генератор (`draw_quest3s_front.py`) и иконка приложения (`app_icon.ico`) |
| `requirements.txt` | Зависимости для сборки: `Pillow==13.0.0`, `pyinstaller==6.22.3` |

Ресурсы, которые берутся из корня репозитория (на уровень выше `winapp/`):
`root.ps1` и `payload/` (13 файлов эксплойта KukiMisu/BUFFTER).

## Чем собрано

- **ОС сборки:** Windows (10.0.28000), x64
- **Python:** 3.14.8 (tkinter — из стандартной поставки Python для Windows)
- **Pillow:** 13.0.0
- **PyInstaller:** 6.22.3 (`pyinstaller-hooks-contrib 2026.11`, `pywin32-ctypes 0.2.3`, `pefile 2024.8.26`, `altgraph 0.17.5`)
- **Android Platform Tools:** `adb` 1.0.51 (`Version 37.0.1-15733141`) — встраиваются `adb.exe`, `AdbWinApi.dll`, `AdbWinUsbApi.dll`
- **Версия приложения:** 1.0.5 (`APP_VERSION` в `quest_ui.py`, `version_info.txt`)

## Как собрать

```powershell
# из корня репозитория
python -m pip install -r .\winapp\requirements.txt
powershell -ExecutionPolicy Bypass -File .\winapp\build_exe.ps1
```

Скрипт:
1. берёт версию из `APP_VERSION` в `quest_ui.py`;
2. находит `adb.exe` в `PATH` или `C:\platform-tools`;
3. запускает PyInstaller с ключами `--onefile --windowed`, иконкой, `version_info.txt` и встроенными данными:
   - `ui_assets/` (картинка и иконка),
   - `root.ps1` и `payload/` из корня репозитория,
   - `adb.exe`, `AdbWinApi.dll`, `AdbWinUsbApi.dll`;
4. результат: `winapp\dist\PryanikQuestROOT-1.0.5.exe`.

При первом запуске exe распаковывает встроенные файлы во временную папку `_MEIPASS` (её путь приложение находит через `sys._MEIPASS`); кэш скачанного APK хранится в `%LOCALAPPDATA%\PryanikQuestROOT\cache`.

## Готовый exe

Бинарник в git не хранится — он лежит в релизе **v1.0.5**:

- страница релиза: https://github.com/pryanik-corp/PryanikQuestROOT/releases/tag/v1.0.5
- файл: https://github.com/pryanik-corp/PryanikQuestROOT/releases/download/v1.0.5/PryanikQuestROOT-1.0.5.exe
- размер: 35 151 349 байт
- SHA-256: `7bf8bccf9786726d385aac24185cd0a1dd56f1343a687c2b62a9bde9be4e99c8`

## Запуск из исходников

```powershell
python .\winapp\quest_ui.py
```

Нужны Python 3.9+ (tkinter), Pillow (`pip install pillow`) и `adb` в `PATH`. `root.ps1` ищется в `winapp/` и в корне репозитория.
