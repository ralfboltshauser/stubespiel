# Assets and distribution

The repository contains all runtime assets. A clean checkout needs Godot 4.6.2 and the normal import step, `bash scripts/godot.sh import`. The phone controller and website serve their own copies. The TV loads its media locally. No Blender, voice model or sample library is required to play.

[CREDITS.md](../CREDITS.md) identifies the creators, source pages and licence terms. The paths below are relative to the project root.

## What ships

| Location | Contents | Source or preparation |
| --- | --- | --- |
| `godot/assets/covers/` | 21 JPEG covers | Original Blender scenes in `_src/covers.py` |
| `godot/assets/faces/` | 25 PNG avatars and reactions | Blender renders and Pillow crops from `_src/` |
| `godot/assets/winter/` | 27 GLB files, seven glTF source models with textures and buffers, terrain maps, sky, shaders | Project generators, Poly Haven and ambientCG |
| `godot/assets/fonts/` | Fredoka and Nunito TTF | OFL 1.1, with WOFF2 versions in `controller/src/fonts/` and `web/public/fonts/` |
| `godot/assets/music/` | Five project arrangements and five levelled OpenGameArt tracks | See the track list and source links in the credits |
| `godot/assets/sfx/`, `godot/assets/winter/audio/` | Short effects and ambience | VSCO 2 CE, Freesound and BigSoundBank |
| `godot/games/rueckwaerts/` | 21 cards and 42 Ogg Vorbis files | One forward and one reversed recording per card |
| `godot/games/*/*.json`, `godot/i18n/` | Prompts, facts, source links, translations | Shared German source decks and language-specific text |
| `controller/public/` | Covers, faces, nine MP3 effects, app icons | Web versions of project assets |
| `web/public/` | Covers, screenshots, icons, fonts and the sled illustration | Project assets, including captures from `docs/images/` |

## Release checklist

1. Windows and Linux include a `Licenses` folder next to the executable. The Mac packaging script collects the files below in `Stubespiel.app/Contents/Resources/Licenses` before signing. In Finder, choose **Show Package Contents** to read them. For a separate copy run `python3 scripts/notices.py --desktop release/Notices`.
   - `CREDITS.md` and `docs/assets.md`
   - `godot/addons/godot/LICENSE.txt` and `godot/addons/godot/COPYRIGHT.txt`
   - `godot/addons/kenyoni/qr_code/LICENSE.md`
   - `godot/addons/webrtc_native/NOTICE.md` and all adjacent `LICENSE.*` files
   - `godot/assets/fonts/OFL-Fredoka.txt` and `godot/assets/fonts/OFL-Nunito.txt`
2. If the export template changes, update both Godot texts from the matching [engine tag](https://github.com/godotengine/godot/tree/4.6.2-stable). See [Godot's distribution guidance](https://docs.godotengine.org/en/stable/about/complying_with_licenses.html).
3. The WebRTC desktop libraries match the [1.2.2-stable release](https://github.com/godotengine/webrtc-native/releases/tag/1.2.2-stable) byte for byte before signing. The [notice](../godot/addons/webrtc_native/NOTICE.md) records the archive checksum and exact source commits. When updating the binaries, update the source links and licences too. If you change the MPL libraries, make the corresponding modified source available to recipients under [MPL 2.0](https://www.mozilla.org/en-US/MPL/2.0/FAQ/).
4. After changing JavaScript dependencies or fonts, run `npm ci` and then `python3 scripts/notices.py`. Commit both generated `public/THIRD_PARTY.txt` files. Each site serves its copy at `/THIRD_PARTY.txt`, including both OFL texts. The generator covers direct packages, selected runtime dependencies and Next.js vendored notices. Check whether new dependencies bundle additional third-party code.
5. Run `python3 tests/catalogs.py`, import from a clean tree and test the exported app. Keep the JSON decks and the source references in the export. Check that each song ID in `songs.json` has both `songs/<id>.ogg` and `songs/<id>_r.ogg`, and each track listed in `godot/core/sfx.gd` is present in `godot/assets/music/`.

## Provenance and limits

- The OpenGameArt, Freesound and BigSoundBank source pages in the credits list CC0. The project records the original filenames or recording IDs and the editing scripts. The original downloads and their checksums are absent, so those source pages establish the published terms without proving each edit's exact input bytes.
- The instrumental and vocal generators describe their tunes as public domain. They give no edition references for the individual tunes, translations or lyrics. The voice model card identifies its training dataset as CC0. That designation alone gives no rights in any particular song. The original editions remain unverified. Record a dated source for the melody and words before claiming clearance for an edition or territory.
- One carol was removed from both the instrumental playlist and the singing game because the [University of Bristol's account](https://www.bristol.ac.uk/news/2017/december/we-wish-merry-christmas.html) dates the first known score to 1935. Its absence requires no local rebuild or download.
- The comparison deck contains 1,610 values. The individual source fields identify 639 Wikipedia references, 110 AnAge values, 40 Swiss food database values, 781 general-knowledge items and 40 counts. The deck introduction also mentions Wikidata and Wikimedia Pageviews, but no individual source field explicitly identifies either. The quiz uses individual facts and project wording. The source inventory does not verify factual accuracy.
- The credits preserve attribution for the AnAge and food data. Their reuse terms differ from the CC0 terms of the external graphics and audio samples. Keep the data attribution when extracting a deck or publishing translated versions.

## Optional asset work

The scripts under `_src/` are development tools. Keep their `.gdignore` files. Render into a separate directory first. The generators can overwrite assets and the terrain script also writes `layout.gd`.

- **Covers and faces.** Run Blender in background mode with the arguments in `covers.py` or `faces.py`. The cover generator produces PNGs. Convert the selected renders to JPEG for the TV and controller. Run `godot/assets/faces/_src/pack.py` with Pillow on the avatar render directory to write PNGs, WebPs and a contact sheet. Render only the selected avatars if you want to retain the current selection.
- **Website.** `python3 scripts/site-data.py` refreshes the catalogue, cover copies and matching screenshots. `web/art.py` describes how to render the sled illustration with Blender 3.6 and encode it with cwebp.
- **Winter models.** Run `terrain.py` with Python 3.12, NumPy, SciPy, Pillow and Numba. Pass its build directory to `models.py` in Blender so it can read the terrain arrays. The model script reads the seven glTF directories under `ph/`. Both boot variants share the included normal, diffuse and packed surface maps. `sheep.py` creates the sheep separately.
- **Textures.** The texture script expects a separate input directory. Its `t/` subdirectory holds the named Poly Haven diffuse, normal, packed surface and twig maps. Its `z/Ice003/` and `z/Ice004/` subdirectories hold the ambientCG 2K-JPG maps. See the filename patterns in `textures.py`. The packed textures and sky already ship with the game.
- **Audio.** The optional effects workflow uses Python, NumPy, SciPy, SoundFile and FFmpeg. `sounds.py` expects a flat directory of VSCO 2 CE samples and a directory of Freesound previews named by numeric ID. `winter/_src/audio.py` expects four-digit BigSoundBank IDs with an OGG extension. The speech generator uses Piper and WORLD. Its WAV intermediates, the voice model and the raw samples are external to the repository. The checked-in OGG and MP3 files are the runtime versions.

After updating media, reimport with Godot, keep the associated `.import` files and check for broken references. Exact render settings, encoder versions and all original working files were not preserved.
