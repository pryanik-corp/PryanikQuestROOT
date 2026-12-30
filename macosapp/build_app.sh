#!/bin/bash
# Сборка PryanikQuestROOT.app (macOS, универсальный бинарник arm64 + x86_64).
# Использование: ./macosapp/build_app.sh [папка_куда_положить_приложение]
#   по умолчанию приложение кладётся в корень репозитория.
# Внутрь бандла встраиваются: adb (если найден в системе), payload/ и картинка шлема.
set -euo pipefail

MACAPP_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_DIR="$(cd "$MACAPP_DIR/.." && pwd)"
OUT_DIR="${1:-$REPO_DIR}"
APP_NAME="PryanikQuestROOT"
APP="$OUT_DIR/$APP_NAME.app"
BUILD_DIR="$MACAPP_DIR/build"
MIN_OS="14.0"
VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$MACAPP_DIR/Info.plist")"

echo "==> Компилирую Swift (arm64)"
rm -rf "$BUILD_DIR"
mkdir -p "$BUILD_DIR"
(cd "$MACAPP_DIR" && swiftc -O -swift-version 5 -target "arm64-apple-macosx$MIN_OS" Sources/*.swift -o "$BUILD_DIR/PryanikQuestROOT-arm64")

BINARIES=("$BUILD_DIR/PryanikQuestROOT-arm64")
if (cd "$MACAPP_DIR" && swiftc -O -swift-version 5 -target "x86_64-apple-macosx$MIN_OS" Sources/*.swift -o "$BUILD_DIR/PryanikQuestROOT-x86_64") 2>/dev/null; then
    echo "==> Компилирую Swift (x86_64)"
    BINARIES+=("$BUILD_DIR/PryanikQuestROOT-x86_64")
else
    echo "!! Не удалось собрать x86_64 — собираю только arm64"
fi

echo "==> Собираю универсальный бинарник"
lipo -create "${BINARIES[@]}" -output "$BUILD_DIR/PryanikQuestROOT"

echo "==> Собираю бандл $APP"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources/payload"
cp "$BUILD_DIR/PryanikQuestROOT" "$APP/Contents/MacOS/PryanikQuestROOT"
cp "$MACAPP_DIR/Info.plist" "$APP/Contents/Info.plist"
cp "$REPO_DIR"/payload/* "$APP/Contents/Resources/payload/"
cp "$REPO_DIR/winapp/ui_assets/quest3s_front.png" "$APP/Contents/Resources/quest3s_front.png"
if [ -f "$MACAPP_DIR/Resources/AppIcon.icns" ]; then
    cp "$MACAPP_DIR/Resources/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"
fi

# adb: встраиваем системный, если он есть (приоритет: встроенный → PATH → стандартные места)
ADB_SRC="${ADB_SRC:-$(command -v adb || true)}"
if [ -z "$ADB_SRC" ] && [ -x /opt/homebrew/bin/adb ]; then ADB_SRC=/opt/homebrew/bin/adb; fi
if [ -n "$ADB_SRC" ]; then
    ADB_REAL="$(readlink -f "$ADB_SRC" 2>/dev/null || echo "$ADB_SRC")"
    if [ -x "$ADB_REAL" ]; then
        cp "$ADB_REAL" "$APP/Contents/Resources/adb"
        chmod 755 "$APP/Contents/Resources/adb"
        echo "==> adb встроен: $ADB_REAL"
    fi
else
    echo "!! adb не найден — приложение будет искать его в системе (PATH, /opt/homebrew/bin, ~/Library/Android/sdk)"
fi

echo "==> Подпись (ad-hoc)"
codesign --force --sign - --timestamp=none "$APP" >/dev/null

echo "==> Готово: $APP (v$VERSION)"
lipo -info "$APP/Contents/MacOS/PryanikQuestROOT"
