#!/bin/bash
# ChristmasTree'u Apple Silicon + Intel (universal) olarak derler ve ChristmasTree.app paketini oluşturur.
set -euo pipefail
cd "$(dirname "$0")"

APP="build/ChristmasTree.app"
rm -rf build
mkdir -p "$APP/Contents/MacOS"
cp Resources/Info.plist "$APP/Contents/Info.plist"

for ARCH in arm64 x86_64; do
  swiftc -O -swift-version 5 -target "$ARCH-apple-macos11" Sources/main.swift -o "build/ChristmasTree-$ARCH"
done
lipo -create build/ChristmasTree-arm64 build/ChristmasTree-x86_64 -output "$APP/Contents/MacOS/ChristmasTree"
rm build/ChristmasTree-arm64 build/ChristmasTree-x86_64

# Yerel (ad-hoc) imza. Başkalarına dağıtırken Developer ID ile imzalanıp notarize edilmeli.
codesign -s - --force "$APP"
echo "Hazır: $APP"
