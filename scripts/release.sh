#!/bin/bash
# Publish one reviewed version. The GitHub release stays a draft until all assets
# and backwards-compatible controller files are live.
set -euo pipefail
cd "$(dirname "$0")/.."
repo=ralfboltshauser/stubespiel
tag="v$(node -p 'require("./package.json").version')"
commit=$(git rev-parse HEAD)
[[ -z "$(git status --porcelain)" ]] || { echo 'Commit changes first.'; exit 1; }
[[ "$(git branch --show-current)" == main ]] || { echo 'Release from main.'; exit 1; }
[[ -n "${NOTARY_PROFILE:-}" || "${1:-}" == --signed-only ]] || {
  echo 'Set NOTARY_PROFILE for Apple notarization. See docs/release.md.'; exit 1;
}
if gh release view "$tag" --repo "$repo" >/dev/null 2>&1; then
  echo "$tag already exists. Inspect the existing release before retrying."
  exit 1
fi
npm ci
npm run check
npm run package:desktop
[[ -z "$(git status --porcelain)" ]] || { echo 'Build changed tracked files. Inspect them first.'; exit 1; }
git push --no-follow-tags origin HEAD:refs/heads/main
notes=$(cat scripts/release-notes.md)
if [[ -z "${NOTARY_PROFILE:-}" ]]; then
  notes="$notes

The Mac app is Developer ID signed but not notarized. macOS may block launch."
fi
gh release create "$tag" --repo "$repo" --target "$commit" --draft --title "Stubespiel $tag" --notes "$notes" \
  release/Stubespiel-{macOS.zip,macOS.dmg,Windows-Setup.exe,Linux-x86_64.tar.gz} release/SHA256SUMS
digest=$(shasum -a 256 release/SHA256SUMS | awk '{print $1}')
url=$(gh workflow run desktop.yml --repo "$repo" --ref main -f tag="$tag" -f checksum="$digest")
echo "$url"
run_id=${url##*/}
[[ "$run_id" =~ ^[0-9]+$ ]] || { echo "Could not identify verification run. Draft retained."; exit 1; }
gh run watch "$run_id" --repo "$repo" --exit-status
[[ "$(gh run view "$run_id" --repo "$repo" --json headSha --jq .headSha)" == "$commit" ]] || exit 1
npm run deploy -- controller --prod
gh release edit "$tag" --repo "$repo" --draft=false --latest
npm run deploy -- web --prod
