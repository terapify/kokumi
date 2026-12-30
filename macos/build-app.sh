#!/bin/zsh
# Builds build/Kokumi.app. Set KOKUMI_SIGN to a signing identity; the default signs for this Mac only.
set -eu
cd "${0:h}/.."
export PATH="$HOME/.blood/bin:$PATH"
version=$(sed -n 's/^ *version: "\([^"]*\)".*/\1/p' package.blood | head -1)
[[ -n $version ]] || { echo "No encontré la versión en package.blood." >&2; exit 1; }
app=build/Kokumi.app
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
blood build --release -o "$app/Contents/MacOS/kokumi"
swift macos/icon.swift build/Kokumi.iconset
iconutil -c icns -o "$app/Contents/Resources/Kokumi.icns" build/Kokumi.iconset
cat > "$app/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleIdentifier</key><string>app.kokumi.mac</string>
  <key>CFBundleName</key><string>Kokumi</string>
  <key>CFBundleExecutable</key><string>kokumi</string>
  <key>CFBundleIconFile</key><string>Kokumi</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$version</string>
  <key>CFBundleVersion</key><string>$version</string>
  <key>CFBundleDevelopmentRegion</key><string>es</string>
  <key>LSMinimumSystemVersion</key><string>15.0</string>
  <key>LSApplicationCategoryType</key><string>public.app-category.developer-tools</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSDocumentsFolderUsageDescription</key><string>Kokumi lee los CLAUDE.md y AGENTS.md de los repos que tengas en Documentos.</string>
  <key>NSDesktopFolderUsageDescription</key><string>Kokumi lee los CLAUDE.md y AGENTS.md de los repos que tengas en el Escritorio.</string>
</dict></plist>
PLIST
# Notarizing needs the time from Apple. `release.sh` asks for it; the rest works without internet.
stamp=--timestamp=none
[[ -n ${KOKUMI_RELEASE:-} ]] && stamp=--timestamp
codesign --force --options runtime $stamp --sign "${KOKUMI_SIGN:--}" "$app"
codesign --verify --strict "$app"
echo "Listo: $PWD/$app"
