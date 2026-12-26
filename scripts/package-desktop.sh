#!/bin/bash
# Build all desktop packages on the signing Mac. Stage them before replacing release files.
set -euo pipefail
cd "$(dirname "$0")/.."
engine="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
for tool in makensis magick hdiutil; do command -v "$tool" >/dev/null || { echo "Missing $tool"; exit 1; }; done
version=$(node -p 'require("./package.json").version')
out="$PWD/release"
mkdir -p "$out"
work=$(mktemp -d "$out/packages.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
win="$work/windows"
linux="$work/linux/Stubespiel"
mkdir -p "$win" "$linux"
MAC_OUTPUT="$work" bash scripts/package-mac.sh
export_game() {
  local log="$work/$1.log"
  if ! "$engine" --headless --path godot --export-release "$1" "$2" >"$log" 2>&1 || grep -Eq '^ERROR:|SCRIPT ERROR|Export failed' "$log"; then
    tail -80 "$log" >&2
    exit 1
  fi
}
export_game Windows "$win/Stubespiel.exe"
export_game Linux "$linux/Stubespiel"
for folder in "$win" "$linux"; do python3 scripts/notices.py --desktop "$folder/Licenses"; done
test -s "$win/Stubespiel.exe" && test -s "$win/Stubespiel.pck" || exit 1
test -s "$win/libwebrtc_native.windows.template_release.x86_64.dll"
test -s "$linux/libwebrtc_native.linux.template_release.x86_64.so"
chmod 755 "$linux/Stubespiel"
# Keep the Linux execute bit when extracting through a desktop file manager.
COPYFILE_DISABLE=1 tar -czf "$work/Stubespiel-Linux-x86_64.tar.gz" -C "$work/linux" Stubespiel
magick godot/icon.png -depth 8 -define icon:auto-resize=256,128,64,48,32,16 "$work/icon.ico"
makensis -V2 "-DSOURCE=$win" "-DICON=$work/icon.ico" "-DVERSION=$version" \
  "-DDEST=$work/Stubespiel-Windows-Setup.exe" scripts/windows.nsi
# Older Macs look for the ZIP before showing the update link.
files=(Stubespiel-macOS.zip Stubespiel-macOS.dmg Stubespiel-Windows-Setup.exe Stubespiel-Linux-x86_64.tar.gz)
(cd "$work" && shasum -a 256 "${files[@]}" >SHA256SUMS)
for name in "${files[@]}" SHA256SUMS; do mv "$work/$name" "$out/$name"; done
