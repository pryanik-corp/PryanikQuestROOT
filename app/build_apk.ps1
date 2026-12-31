# Сборка PryanikQuestROOT.apk без Android Studio (только JDK 17+ и Android SDK build-tools).
# Требуемые файлы в $Sdk (по умолчанию %LOCALAPPDATA%\Temp\gigatool\sdk):
#   android-34\android.jar
#   android-14\aapt2.exe, zipalign.exe, apksigner.bat (build-tools 34)
#   kotlin-stdlib-2.2.10.jar
#   r8-9.6.3.jar  (старый d8 из build-tools 34 падает на классах от новых javac)
param(
    [string]$Sdk = "$env:LOCALAPPDATA\Temp\gigatool\sdk",
    [string]$OutApk = ""
)
$ErrorActionPreference = "Stop"
$app = Split-Path -Parent $MyInvocation.MyCommand.Path
$repo = Split-Path -Parent $app
if (-not $OutApk) { $OutApk = Join-Path $repo "PryanikQuestROOT.apk" }

$androidJar = Join-Path $Sdk "android-34\android.jar"
$bt = Join-Path $Sdk "android-14"
$kotlin = Join-Path $Sdk "kotlin-stdlib-2.2.10.jar"
$r8 = Join-Path $Sdk "r8-9.6.3.jar"
$ks = Join-Path $app "pryanik.keystore"
$build = Join-Path $app "build"

foreach ($f in @($androidJar, "$bt\aapt2.exe", "$bt\zipalign.exe", "$bt\apksigner.bat", $kotlin, $r8, $ks)) {
    if (-not (Test-Path $f)) { throw "Не найден $f" }
}

if (Test-Path $build) { Remove-Item -Recurse -Force $build }
New-Item -ItemType Directory -Force -Path "$build\classes", "$build\gen", "$build\dex", "$app\assets\payload" | Out-Null

# 1) payload из корня репозитория -> assets
Copy-Item -Force "$repo\payload\*" "$app\assets\payload\"

# 2) ресурсы
& "$bt\aapt2.exe" compile --dir "$app\res" -o "$build\res.zip"
& "$bt\aapt2.exe" link -o "$build\base.apk" -I $androidJar --manifest "$app\AndroidManifest.xml" -R "$build\res.zip" -A "$app\assets" --java "$build\gen" --min-sdk-version 31 --target-sdk-version 34 --version-code 10 --version-name "1.0.5"

# 3) компиляция Java
$files = @()
$files += Get-ChildItem "$app\src" -Recurse -Filter *.java | ForEach-Object { $_.FullName }
$files += Get-ChildItem "$build\gen" -Recurse -Filter *.java | ForEach-Object { $_.FullName }
[System.IO.File]::WriteAllLines("$build\sources.txt", [string[]]$files)
& javac -encoding UTF-8 --release 11 -nowarn -cp "$androidJar;$kotlin" -d "$build\classes" "@$build\sources.txt"

# 4) dex через R8/D8
& jar cf "$build\app-classes.jar" -C "$build\classes" .
& java -cp $r8 com.android.tools.r8.D8 --release --lib $androidJar --min-api 31 --output "$build\dex" "$build\app-classes.jar" $kotlin

# 5) упаковка dex в apk
python -c "import zipfile,sys; z=zipfile.ZipFile(sys.argv[1],'a',zipfile.ZIP_DEFLATED); z.write(sys.argv[2],'classes.dex'); z.close()" "$build\base.apk" "$build\dex\classes.dex"

# 6) выравнивание и подпись
& "$bt\zipalign.exe" -f 4 "$build\base.apk" "$build\aligned.apk"
& "$bt\apksigner.bat" sign --ks $ks --ks-pass pass:pryanik123 --key-pass pass:pryanik123 --out $OutApk "$build\aligned.apk"

Write-Host ("Готово: " + $OutApk + " (" + (Get-Item $OutApk).Length + " байт)")
