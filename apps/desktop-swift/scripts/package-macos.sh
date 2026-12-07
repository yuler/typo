#!/bin/bash
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$root"
version="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' Resources/Info.plist)"
arch="$(uname -m)"
case "$arch" in
  arm64|aarch64) arch_key=aarch64 ;;
  x86_64) arch_key=x64 ;;
  *) arch_key="$arch" ;;
esac

xcodebuild -project Typo.xcodeproj -scheme Typo -configuration Release \
  -derivedDataPath "$root/build/DerivedData" \
  CODE_SIGN_IDENTITY="-" CODE_SIGNING_ALLOWED=NO build

app="$root/build/DerivedData/Build/Products/Release/Typo.app"
test -d "$app"
stage="$root/build/package"
rm -rf "$stage"
mkdir -p "$stage"
cp -R "$app" "$stage/Typo.app"
zip_path="$root/build/typo-swift_${version}_${arch_key}.zip"
rm -f "$zip_path"
(
  cd "$stage"
  zip -qry "$zip_path" Typo.app
)
echo "Wrote $zip_path"
