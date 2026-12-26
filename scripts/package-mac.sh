#!/bin/bash
# Package and sign an Apple silicon + Intel build. Use only a Developer ID application certificate.
set -euo pipefail
cd "$(dirname "$0")/.."
engine="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
version=$(node -p 'require("./package.json").version')
grep -Fqx "config/version=\"$version\"" godot/project.godot || { echo "TV and package versions differ"; exit 1; }
identity=${SIGN_IDENTITY:-$(security find-identity -v -p codesigning | awk '/Developer ID Application:/ {print $2; exit}')}
[[ -n "$identity" ]] || { echo "No Developer ID Application identity found"; exit 1; }
out="${MAC_OUTPUT:-$PWD/release}"
mkdir -p "$out"
work=$(mktemp -d "$out/build.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
app="$work/Stubespiel.app"
zip="$out/Stubespiel-macOS.zip"
bash scripts/godot.sh import
"$engine" --headless --path godot --export-release macOS "$app"
python3 scripts/notices.py --mac "$app/Contents/Resources/Licenses"
sign() { codesign --force --timestamp --options runtime --sign "$identity" "$1"; }
for framework in "$app"/Contents/Frameworks/*.framework; do
  sign "$framework"
done
sign "$app"
codesign --verify --strict --deep --verbose=2 "$app"
archs=" $(lipo -archs "$app/Contents/MacOS/Stubespiel") "
[[ "$archs" == *" arm64 "* && "$archs" == *" x86_64 "* ]] || { echo "Not a universal app"; exit 1; }
ditto -c -k --sequesterRsrc --keepParent "$app" "$work/build.zip"
if [[ -n "${NOTARY_PROFILE:-}" ]]; then
  xcrun notarytool submit "$work/build.zip" --keychain-profile "$NOTARY_PROFILE" --wait
  xcrun stapler staple "$app"
  xcrun stapler validate "$app"
  spctl --assess --type execute --verbose "$app"
  ditto -c -k --sequesterRsrc --keepParent "$app" "$work/stapled.zip"
  mv "$work/stapled.zip" "$work/build.zip"
else
  echo "Developer ID signed only. Set NOTARY_PROFILE to notarize and staple." >&2
fi
mkdir "$work/disk"
ditto "$app" "$work/disk/Stubespiel.app"
ln -s /Applications "$work/disk/Applications"
dmg="$work/Stubespiel-macOS.dmg"
hdiutil create -quiet -volname Stubespiel -srcfolder "$work/disk" -format UDZO "$dmg"
codesign --force --timestamp --sign "$identity" "$dmg"
codesign --verify --strict "$dmg"
if [[ -n "${NOTARY_PROFILE:-}" ]]; then
  xcrun notarytool submit "$dmg" --keychain-profile "$NOTARY_PROFILE" --wait
  xcrun stapler staple "$dmg"
  xcrun stapler validate "$dmg"
fi
mv "$dmg" "$out/"
mv "$work/build.zip" "$zip"
(cd "$out" && shasum -a 256 Stubespiel-macOS.zip Stubespiel-macOS.dmg > SHA256SUMS)
echo "$zip"
