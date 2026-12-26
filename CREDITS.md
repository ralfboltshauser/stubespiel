# Stubespiel credits

File paths refer to the source tree. The media, data, fonts and libraries below retain their respective terms. [CC0](https://creativecommons.org/publicdomain/zero/1.0/) refers to the CC0 1.0 Universal public domain dedication.

## Engine and extensions

- [Godot Engine 4.6.2](https://github.com/godotengine/godot/tree/4.6.2-stable), by Juan Linietsky, Ariel Manzur and the Godot contributors. See `godot/addons/godot/LICENSE.txt` (MIT) and `COPYRIGHT.txt` for the engine and its dependencies.
- [QR Code 2.1.0](https://github.com/kenyoni-software/godot-addons) by Kenyoni Software. The MIT notice by Iceflower S and the Shift_JIS mapping table notice are in `godot/addons/kenyoni/qr_code/LICENSE.md`.
- [WebRTC Native 1.2.2](https://github.com/godotengine/webrtc-native/releases/tag/1.2.2-stable) by Godot Engine. See `godot/addons/webrtc_native/NOTICE.md` and the adjacent licence files. The Mozilla Public License 2.0 sources are available for [libdatachannel](https://github.com/paullouisageneau/libdatachannel/tree/6b1e2e620f1e37f0eafeee702eaea0043cb305fd) and [libjuice](https://github.com/paullouisageneau/libjuice/tree/b89c792e3612faf2f12cf35bcc56857313a06be3).

The controller and website serve their font and JavaScript notices at `/THIRD_PARTY.txt` on each site.

## Fonts and artwork

- [Fredoka](https://github.com/hafontia/Fredoka-One) © 2016 The Fredoka Project Authors and [Nunito](https://github.com/googlefonts/nunito) © 2014 The Nunito Project Authors. SIL Open Font License 1.1, reproduced in `OFL-Fredoka.txt` and `OFL-Nunito.txt` alongside the TTF and WOFF2 files. Devices supply their own emoji fonts.
- The game covers and snowman faces were modelled and rendered for Stubespiel in Blender. The scripts are in `godot/assets/covers/_src/` and `godot/assets/faces/_src/`. The controller and website use copies. The website illustration in `web/public/sled.webp` uses the same models, arranged by `web/art.py`.
- The setup illustration in `web/public/setup.webp` is rendered by `web/setup_art.py` with the same Blender models and the game screenshots `docs/images/gratwanderung.webp` and `docs/images/phone-profile.webp`.
- The house icon, interface, backdrops, game illustrations and animations were made for Stubespiel. The screenshots in `docs/images/` show the game.

## Winter scenery

The lake, village, mountains, trees, snowmen, fish, stones, sheep and shaders were built for Stubespiel in `godot/assets/winter/`. The following resources supply model geometry, lighting and surface detail.

[Poly Haven](https://polyhaven.com/license) · CC0

- Sky · [Qwantani Dusk 2 (Pure Sky)](https://polyhaven.com/a/qwantani_dusk_2_puresky), photographed by Greg Zaal and processed by Jarod Guest, stored as `sky/dusk.hdr`.
- Surfaces · [snow](https://polyhaven.com/a/snow_02), [weathered planks](https://polyhaven.com/a/weathered_brown_planks), [dark planks](https://polyhaven.com/a/dark_wooden_planks), [plaster](https://polyhaven.com/a/white_plaster_rough_01), [rock](https://polyhaven.com/a/rock_face_03), [pine bark](https://polyhaven.com/a/pine_bark) and twigs from [fir sapling](https://polyhaven.com/a/fir_sapling_medium). By Rob Tuytel, Dimitrios Savva, Rico Cilliers, Amal Kumar and Dario Barresi.
- Models · [lantern](https://polyhaven.com/a/Lantern_01), [broom](https://polyhaven.com/a/wooden_broom), [bucket](https://polyhaven.com/a/wooden_bucket_01), [boots](https://polyhaven.com/a/rubber_boots), [duck](https://polyhaven.com/a/rubber_duck_toy), [can](https://polyhaven.com/a/can_rusted) and [clock](https://polyhaven.com/a/alarm_clock_01). By Rajil Jose Macatangay, Balen, James Ray Cock, L, Plat251, Rahul Chaudhary and Yann Kervran. Adapted for real-time rendering. Both boot variants use the same texture set.

[ambientCG](https://docs.ambientcg.com/license/) · CC0 · [Ice003](https://ambientcg.com/view?id=Ice003) and [Ice004](https://ambientcg.com/view?id=Ice004), combined into the lake surface.

## Music and voices

Five recordings from OpenGameArt were levelled for `godot/assets/music/`. Each creator lists the recording under CC0.

| Creator | Recording | File |
| --- | --- | --- |
| MintoDog | [Cozy Puzzle In-Game 1](https://opengameart.org/content/cozy-puzzle-in-game-1) | `cozy_puzzle_1.ogg` |
| MintoDog | [Cozy Puzzle In-Game 2](https://opengameart.org/content/cozy-puzzle-in-game-2) | `cozy_puzzle_2.ogg` |
| Zane Little Music | [Apple Cider](https://opengameart.org/content/apple-cider) | `apple_cider.ogg` |
| Emma_MA | [Wintery loop](https://opengameart.org/content/wintery-loop) | `wintery_loop.ogg` |
| Tsorthan Grove | [First Snow](https://opengameart.org/content/first-snow-1) | `first_snow.ogg` |

The five other tracks are project arrangements of Stille Nacht, O Tannenbaum, Ihr Kinderlein, kommet, Deck the Halls and Jingle Bells. The arrangements and short instrumental effects use [Versilian Studios Chamber Orchestra 2 Community Edition](https://github.com/sgossner/VSCO-2-CE/blob/master/LICENSE) samples (CC0).

Rückwärts-Jodler uses 21 short song excerpts synthesised for the game. The song list is in `godot/games/rueckwaerts/songs.json`. The generator uses Piper's [Thorsten high voice](https://huggingface.co/rhasspy/piper-voices/blob/main/de/de_DE/thorsten/high/MODEL_CARD), trained on [Thorsten-Voice](https://github.com/thorstenMueller/Thorsten-Voice) (CC0), and WORLD for pitch processing. The sample and voice licences cover those inputs. The underlying tunes and lyrics have separate provenance, discussed in `docs/assets.md`.

## Sound effects

The scripts in `godot/assets/sfx/_src/` and `godot/assets/winter/_src/` mix the effects. The controller uses short MP3 versions in `controller/public/sfx/`.

Freesound · CC0 · Edited from the public previews.

| Effect | Recording and creator |
| --- | --- |
| `ooh`, `wow` | [Group Ooh Aah · CHallSmith](https://freesound.org/s/870652/) |
| `aww` | [aww · phmiller42](https://freesound.org/s/124996/) |
| `cheer` | [Crowd cheer · Nox_Sound](https://freesound.org/s/752709/) |
| `party` | [Small crowd cheering · HowardV](https://freesound.org/s/264377/) and [Small applause · Breviceps](https://freesound.org/s/462362/) |
| `clack*` | [Hammer on granite · itinerantmonk108](https://freesound.org/s/719406/) |
| `thud` | [Snow crunching · el_boss](https://freesound.org/s/751706/) |
| `glide` | [Snowboard sequence · Nox_Sound](https://freesound.org/s/667729/) |
| `iceboom` | [Ice cracking · timbreknight](https://freesound.org/s/342546/) |

Additional sounds by Joseph SARDIN · [BigSoundBank / LaSonothèque](https://bigsoundbank.com/licenses.html) · CC0

- [0135 church bell](https://bigsoundbank.com/sound-0135.html), [0152 wind](https://bigsoundbank.com/sound-0152.html), [0163 straw broom](https://bigsoundbank.com/sound-0163.html), [1436 fishing reel](https://bigsoundbank.com/sound-1436.html), [1795 whoosh](https://bigsoundbank.com/sound-1795.html), [3363 steps in snow](https://bigsoundbank.com/sound-3363.html).
- Applause [0812](https://bigsoundbank.com/sound-0812.html), [0814](https://bigsoundbank.com/sound-0814.html), [0816](https://bigsoundbank.com/sound-0816.html) and [3521](https://bigsoundbank.com/sound-3521.html).
- Splashes [1519](https://bigsoundbank.com/sound-1519.html), [1529](https://bigsoundbank.com/sound-1529.html), [1530](https://bigsoundbank.com/sound-1530.html) and [1531](https://bigsoundbank.com/sound-1531.html).
- Cracking ice [2205](https://bigsoundbank.com/sound-2205.html) and [2207](https://bigsoundbank.com/sound-2207.html).

## Questions and data

The project supplies the game prompts, answer choices and translations. Source links for individual facts appear in the German decks and also apply to the translated cards.

- `godot/games/bluff/facts.json` lists a source for each of 117 questions. These include Wikipedia contributors and the publishers linked on the individual cards.
- `godot/games/hoeher_tiefer/items.json` identifies the source for each comparison value. Entries marked `Allgemeinwissen` use general knowledge. Entries marked `gezählt` are counts. The other entries use individual facts from Wikipedia contributors and the two databases below.
- Animal data from [AnAge, Human Ageing Genomic Resources](https://genomics.senescence.info/species/), © 2002–2026 João Pedro de Magalhães. [HAGR terms](https://genomics.senescence.info/legal.html) · [CC BY 3.0 Unported](https://creativecommons.org/licenses/by/3.0/). Selected values for longevity, gestation, adult weight and birth weight were adapted for comparisons using localised names and game units.
- Energy per 100 g from the [Swiss Food Composition Database](https://naehrwertdaten.ch/de/), Federal Food Safety and Veterinary Office (FSVO / BLV). The office permits reuse with source attribution.
