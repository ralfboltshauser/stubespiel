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
npm run package:mac
[[ -z "$(git status --porcelain)" ]] || { echo 'Build changed tracked files. Inspect them first.'; exit 1; }
git push --no-follow-tags origin HEAD:refs/heads/main
notes="Universal Mac build for Apple silicon and Intel. Install the new app between games. Keep the previous copy until you have tested the new one."
if [[ -z "${NOTARY_PROFILE:-}" ]]; then
  notes="$notes Signed with Developer ID. Apple notarization is pending and macOS may block launch."
fi
gh release create "$tag" --repo "$repo" --target "$commit" --draft --title "Stubespiel $tag" --notes "$notes" release/Stubespiel-macOS.zip release/SHA256SUMS
npm run deploy -- --prod
gh release edit "$tag" --repo "$repo" --draft=false --latest
