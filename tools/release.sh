#!/usr/bin/env bash
# Export from a clean copy so development captures and local saves stay out of the builds.
set -euo pipefail
cd "$(dirname "$0")/.."
version=$(sed -n 's/^config\/version="\(.*\)"/\1/p' project.godot)
out="$PWD/build/release-$version"
mkdir -p "$out" build/windows-icon
if [[ ! -d build/windows-icon/node_modules/resedit ]]; then
  npm install --prefix build/windows-icon --ignore-scripts --no-fund --no-audit resedit@2.0.3
fi
magick -background none art/passport.svg -define icon:auto-resize=256,128,64,48,32,16 build/windows-icon/passport.ico
node tools/windows_icon.mjs "$version"
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
cp -r game data art main.tscn project.godot NOTICE.md export_presets.cfg "$stage/"
mkdir -p "$stage/build/templates"
touch "$stage/build/.gdignore"
cp build/templates/{linux_release.x86_64,macos.zip} "$stage/build/templates/"
cp build/windows-icon/goh.exe "$stage/build/templates/windows_release_x86_64.exe"
godot --headless --path "$stage" --import
for platform in Linux Windows macOS; do
  godot --headless --path "$stage" --export-release "$platform"
done
cp "$stage"/build/GohEducateYourself* "$out/"
(cd "$out" && sha256sum GohEducateYourself* > SHA256SUMS)
