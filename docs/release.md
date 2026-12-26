# Releasing Stubespiel

The TV checks the public GitHub latest release endpoint once when the exported app opens. The check has a six-second timeout and never blocks joining. The lobby only shows a link if a newer stable three-part version has a complete package for the current OS. It constructs a link to this repository from the validated version. It never executes a downloaded file. Test this with `tests/updates.gd`.

## Deploy browser changes

Sign in to the Vercel CLI with access to both production projects. From the root, link each workspace once.

```sh
(cd controller && vercel link --project stubespiel)
(cd web && vercel link --project stubespiel-web)
npm ci
npm run check
npm run deploy -- web
npm run deploy -- controller
```

These are preview deployments. The deploy script copies only the files for each project into a temporary directory. It pins direct dependencies from the root lockfile, generates a standalone lock there and deletes the staging directory afterwards. Check the previews before promoting.

- `npm run deploy -- web --prod` updates [the website](https://stubespiel.ralfboltshauser.com).
- `npm run deploy -- controller --prod` updates [the controller](https://stubespiel.vercel.app) and its backup pairing endpoint. Keep older TV message formats working.
- `npm run deploy -- --prod` updates both in order. To roll one back, promote the last known working deployment in its Vercel project.

The public site sends code entry to the controller. The controller keeps the original QR URL. Its old `/landing/` path leads to the new site. Locale links such as `/es` work without JavaScript. The language picker remembers the website language in a cookie. The controller keeps its own browser preference. During play the TV controls the language.

## Build a desktop release

On a Mac, install Xcode command-line tools, the Godot 4.6.2 editor and matching Windows, Linux and macOS export templates. Install NSIS and ImageMagick (`brew install nsis imagemagick`). Run `npm run package:desktop` to build a per-user Windows installer, Linux archive, universal Mac disk image and a Mac ZIP for older updaters. Use the Developer ID Application identity for your team. If there is more than one identity, set `SIGN_IDENTITY` to the selected certificate fingerprint. Keep credentials outside the repository.

Set up the Apple Keychain profile once with `xcrun notarytool store-credentials Stubespiel`. Follow its private prompts. Export `NOTARY_PROFILE=Stubespiel` in your release shell. The packager signs the embedded WebRTC framework, signs the app with hardened runtime and a timestamp, verifies the signature and both architectures, submits the ZIP, staples the ticket and assesses the app with Gatekeeper. Missing credentials or a rejection stops a notarized release. Without the profile, `npm run package:mac` creates a signed-only test package. A Developer ID signature alone does not guarantee that macOS will open a downloaded build.

1. Start with the public main branch and a clean working directory. Confirm the GitHub CLI account has release access. Confirm the two Vercel links above.
2. Run `npm run version:game -- 1.2.1` with the next stable version. It updates the root package, npm lockfile and TV version. Refresh the catalogue and notices after changes to games, assets or dependencies.
3. Commit the reviewed changes. Run `npm run release` to reinstall dependencies, run the full suite, sign and notarize, push main, stage a draft with all four files and SHA-256 checksums, then test each platform on GitHub Actions. The workflow verifies checksums, opens the package, creates a WebRTC channel and finishes Gratwanderung headlessly. The script deploys the controller, publishes the release and then deploys the website. The explicit `-- --signed-only` option is for disclosed signed-only builds. Keep the download notice in all five languages accurate.
4. If verification or controller deployment fails, leave the draft unpublished. If only the website deployment fails, retry it separately. Correct the deployment, verify the exact commit and uploaded assets, then publish that draft. Never replace an existing version with different bytes.
5. From a fresh download, run `shasum -a 256 -c SHA256SUMS` in the directory containing all assets and the checksum file. After extracting the Mac ZIP, run `codesign --verify --deep --strict --verbose=2 Stubespiel.app`. Test two phones, motion permissions, both tilt directions, a reconnect and the score screen on the signed build.

For a bad desktop build, withdraw the release and publish a corrected higher version. Keep the previous ZIP available for manual recovery. Existing installs keep working offline for local bot play. No auto-install or mid-game reload is performed.
