#!/bin/sh
# Сборки для страницы на itch.io — всё складывается в dist/itch/:
#   Pyatimirye-<версия>-web.zip      — браузерная версия (index.html в корне архива)
#   Pyatimirye-<версия>-windows.zip  — Windows (exe с иконкой)
#   Pyatimirye-<версия>-linux.tar.gz — Linux x86-64 (нужен cgo и dev-пакеты X11/GL)
#   Pyatimirye-<версия>-macos.zip    — macOS, универсальное приложение (Intel + Apple)
# Те же папки dist/itch/{web,windows,linux,mac} можно отправлять через butler.
set -e
cd "$(dirname "$0")/.."
V=$(sed -n 's/^const Version = "\(.*\)"/\1/p' internal/game/menu.go)
OUT=dist/itch
rm -rf "$OUT"
mkdir -p "$OUT/web" "$OUT/windows" "$OUT/linux" "$OUT/mac" dist/web

# Браузер
GOOS=js GOARCH=wasm go build -trimpath -ldflags "-s -w" -o dist/web/game.wasm ./cmd/pyatimirye
cp "$(go env GOROOT)/lib/wasm/wasm_exec.js" dist/web/
./scripts/make-pages.sh dist/web dist/site
cp dist/site/index.html dist/site/icon-256.png dist/site/manifest.webmanifest "$OUT/web/"
(cd "$OUT/web" && zip -q -9 "../Pyatimirye-$V-web.zip" *)

# Windows
GOOS=windows GOARCH=amd64 go build -trimpath -ldflags "-H=windowsgui" -o "$OUT/windows/Pyatimirye.exe" ./cmd/pyatimirye
(cd "$OUT/windows" && zip -q -9 "../Pyatimirye-$V-windows.zip" Pyatimirye.exe)

# Linux (собирается только на Linux)
if [ "$(go env GOHOSTOS)" = linux ]; then
	go build -trimpath -ldflags "-s -w" -o "$OUT/linux/pyatimirye" ./cmd/pyatimirye
	(cd "$OUT" && tar czf "Pyatimirye-$V-linux.tar.gz" -C linux pyatimirye)
fi

# macOS: два архитектурных бинарника склеиваются в один универсальный
APP="$OUT/mac/Pyatimirye.app/Contents"
mkdir -p "$APP/MacOS" "$APP/Resources"
for a in amd64 arm64; do
	CGO_ENABLED=0 GOOS=darwin GOARCH=$a go build -trimpath -ldflags "-s -w" -o "$OUT/mac-$a" ./cmd/pyatimirye
done
go run github.com/randall77/makefat@latest "$APP/MacOS/pyatimirye" "$OUT/mac-amd64" "$OUT/mac-arm64"
rm "$OUT/mac-amd64" "$OUT/mac-arm64"
python3 -c "from PIL import Image; Image.open('internal/assets/icon_256.png').save('$APP/Resources/icon.icns')" || true
cat > "$APP/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleName</key><string>Пятимирье</string>
<key>CFBundleDisplayName</key><string>Пятимирье</string>
<key>CFBundleIdentifier</key><string>io.github.brokendoto.pyatimirye</string>
<key>CFBundleVersion</key><string>$V</string>
<key>CFBundleShortVersionString</key><string>$V</string>
<key>CFBundleExecutable</key><string>pyatimirye</string>
<key>CFBundleIconFile</key><string>icon</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>LSMinimumSystemVersion</key><string>11.0</string>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST
(cd "$OUT/mac" && zip -q -9 -r -y "../Pyatimirye-$V-macos.zip" Pyatimirye.app)

ls -la "$OUT"
