# Сборка PryanikQuestROOT UI в один .exe со встроенным Python и зависимостями.
# Запуск: powershell -ExecutionPolicy Bypass -File .\winapp\build_exe.ps1
# Требует: Python 3.9+ (с tkinter), Pillow, PyInstaller (см. requirements.txt);
#          platform-tools (adb.exe + AdbWinApi.dll + AdbWinUsbApi.dll).
# root.ps1 и payload/ берутся из корня репозитория (на уровень выше winapp).
$ErrorActionPreference = 'Stop'
$here = $PSScriptRoot
$repo = Split-Path -Parent $here
Set-Location -LiteralPath $here

# --- версия берётся из APP_VERSION в quest_ui.py
$verLine = Select-String -Path (Join-Path $here 'quest_ui.py') -Pattern '^APP_VERSION\s*=\s*"([^"]+)"' | Select-Object -First 1
$version = if ($verLine) { $verLine.Matches[0].Groups[1].Value } else { '1.0.3' }
$outName = "PryanikQuestROOT-$version"

# --- проверяем общие ресурсы из корня репозитория
foreach ($p in @((Join-Path $repo 'root.ps1'), (Join-Path $repo 'payload'))) {
    if (-not (Test-Path -LiteralPath $p)) { throw "Не найден обязательный ресурс: $p" }
}

# --- ищем platform-tools с adb
$adbCmd = Get-Command adb.exe -ErrorAction SilentlyContinue
if ($adbCmd) {
    $adbDir = Split-Path -Parent $adbCmd.Source
} elseif (Test-Path 'C:\platform-tools\adb.exe') {
    $adbDir = 'C:\platform-tools'
} else {
    throw 'Не найден adb.exe (нужен platform-tools) для встраивания в exe.'
}
$adbFiles = @('adb.exe', 'AdbWinApi.dll', 'AdbWinUsbApi.dll')
foreach ($f in $adbFiles) {
    if (-not (Test-Path -LiteralPath (Join-Path $adbDir $f))) {
        throw "В $adbDir отсутствует $f"
    }
}

# --- ресурсы для --add-data
$argsList = @(
    '-m', 'PyInstaller',
    '--noconfirm', '--clean',
    '--onefile', '--windowed',
    '--name', $outName,
    '--icon', (Join-Path $here 'ui_assets\app_icon.ico'),
    '--version-file', (Join-Path $here 'version_info.txt'),
    "--add-data=$(Join-Path $here 'ui_assets'):ui_assets",
    "--add-data=$(Join-Path $repo 'root.ps1'):.",
    "--add-data=$(Join-Path $repo 'payload'):payload",
    '--hidden-import=PIL.ImageGrab',
    '--hidden-import=PIL.ImageTk'
)
foreach ($f in $adbFiles) {
    $argsList += "--add-data=$(Join-Path $adbDir $f):."
}
$argsList += (Join-Path $here 'quest_ui.py')

Write-Host "[*] Версия: $version"
Write-Host '[*] PyInstaller:'
& python @argsList
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

$exe = Join-Path $here "dist\$outName.exe"
if (-not (Test-Path -LiteralPath $exe)) { throw "Не найден результат сборки: $exe" }
$item = Get-Item -LiteralPath $exe
$sha = (Get-FileHash -LiteralPath $exe -Algorithm SHA256).Hash.ToLower()
Write-Host ("[OK] " + $item.FullName + "  (" + $item.Length + " байт)")
Write-Host ("SHA-256: " + $sha)
