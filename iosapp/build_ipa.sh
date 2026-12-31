#!/bin/bash
# Сборка PryanikQuestROOT.app для iPhone (arm64, iOS 16+) и упаковка в .ipa.
# Сборка идёт через xcodebuild: BoringSSL (vendor/CNIOBoringSSL) подключается
# как локальный Swift Package. Подпись ad-hoc: для установки на iPhone файл
# нужно переподписать своим Apple ID (Sideloadly / AltStore / Xcode)
# либо установить через TrollStore.
#
# Использование: ./iosapp/build_ipa.sh [папка_куда_положить_ipa]
set -euo pipefail

IOSAPP_DIR="$(cd "$(dirname "$0")" && pwd)"
OUT_DIR="${1:-$IOSAPP_DIR}"
mkdir -p "$OUT_DIR"
OUT_DIR="$(cd "$OUT_DIR" && pwd)"
BUILD_DIR="$IOSAPP_DIR/build"
DERIVED="$BUILD_DIR/DerivedData"
VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$IOSAPP_DIR/Info.plist")"
IPA_NAME="PryanikQuestROOT-${VERSION}-ios.ipa"
LOG="$BUILD_DIR/xcodebuild.log"

echo "==> Собираю PryanikQuestROOT.app (Release, iphoneos, arm64) через xcodebuild"
mkdir -p "$BUILD_DIR"
if ! (cd "$IOSAPP_DIR" && xcodebuild \
    -project PryanikQuestROOT.xcodeproj \
    -scheme PryanikQuestROOT \
    -configuration Release \
    -sdk iphoneos \
    -destination 'generic/platform=iOS' \
    -derivedDataPath "$DERIVED" \
    CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" \
    build > "$LOG" 2>&1); then
    echo "Ошибка сборки, хвост лога:" >&2
    tail -40 "$LOG" >&2
    exit 1
fi
grep -E "\*\* BUILD" "$LOG" | tail -1

APP_SRC="$DERIVED/Build/Products/Release-iphoneos/PryanikQuestROOT.app"
if [ ! -d "$APP_SRC" ]; then
    echo "Не найден собранный бандл: $APP_SRC" >&2
    exit 1
fi

echo "==> Собираю бандл PryanikQuestROOT.app"
rm -rf "$BUILD_DIR/Payload"
mkdir -p "$BUILD_DIR/Payload"
APP="$BUILD_DIR/Payload/PryanikQuestROOT.app"
cp -R "$APP_SRC" "$APP"
printf 'APPL????' > "$APP/PkgInfo"

echo "==> Подпись (ad-hoc)"
codesign --force --sign - --timestamp=none "$APP" >/dev/null
codesign --verify --deep --strict "$APP"

echo "==> Упаковываю IPA"
rm -f "$OUT_DIR/$IPA_NAME"
(cd "$BUILD_DIR" && zip -qry "$OUT_DIR/$IPA_NAME" Payload)
echo "==> Готово: $OUT_DIR/$IPA_NAME"
ls -la "$OUT_DIR/$IPA_NAME"
shasum -a 256 "$OUT_DIR/$IPA_NAME"
lipo -info "$APP/PryanikQuestROOT"
echo "payload files: $(ls "$APP/payload" | wc -l | tr -d ' ')"
