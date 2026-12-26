![A curling stone on the ice under the lights of a snowy village](docs/images/eisstock.webp)

# Stubespiel

**21 winter party games for one TV and up to ten phones.** Take turns on the ice, draw something ridiculous, or try to convince everyone your answer is the real one. One computer hosts the evening. Everyone else plays in their phone browser.

[Download for Windows, Mac or Linux](https://stubespiel.ralfboltshauser.com/download) · [Browse the games](https://stubespiel.ralfboltshauser.com/en#games) · [Enter a TV code](https://stubespiel.vercel.app/?lang=en)

Deutsch (Schweiz) · English · Français · Italiano · Español

## Play

1. **On one computer**, [choose your download](https://stubespiel.ralfboltshauser.com/download) and open Stubespiel. Use HDMI or screen mirroring for the TV, or gather around the computer.
2. **On each phone**, join the same Wi-Fi and scan the QR code on the TV. If the camera struggles, visit [the controller](https://stubespiel.vercel.app) and enter the four letters on screen. Pick a name and picture.
3. **The first person in** chooses the game and taps **Let’s play!** Try **Ice Stock** for an easy first round. With three or more players, **Doodle Chain** turns one sentence into a trail of increasingly unlikely drawings.

| System | Download and start |
| --- | --- |
| Windows x64 | Run [Setup](https://github.com/ralfboltshauser/stubespiel/releases/latest/download/Stubespiel-Windows-Setup.exe), then open Stubespiel from Start. Windows may warn about the unsigned installer. |
| macOS, Apple silicon and Intel | Open the [disk image](https://github.com/ralfboltshauser/stubespiel/releases/latest/download/Stubespiel-macOS.dmg) and drag Stubespiel into Applications. The app is signed with Developer ID but not notarized, so macOS may block launch. |
| Linux x86-64 | Extract the [archive](https://github.com/ralfboltshauser/stubespiel/releases/latest/download/Stubespiel-Linux-x86_64.tar.gz), then run `./Stubespiel/Stubespiel`. Keep the folder together. |

You can also [run the game from source](docs/build-from-source.md) with the Godot editor. The phones need no install or account. An internet connection is required for pairing.

<p align="center">
  <img src="docs/images/phone-profile.webp" width="27%" alt="Choose a name and a snowman avatar">
  <img src="docs/images/phone-pick.webp" width="27%" alt="Pick On Thin Ice on the first phone">
  <img src="docs/images/phone-practice.webp" width="27%" alt="Practise steering and compare your movement with the signal the TV received">
</p>

Change the room language on the TV or the first phone between games. The QR code, instructions and questions follow along. Scores and awards stay with you. If someone disconnects, the next connected phone takes over. Reopen the same browser to get your seat back.

## Pick a game

| On Thin Ice | Snow Soccer |
| --- | --- |
| ![Skaters cross the lit village on narrow paths](docs/images/gratwanderung.webp) | ![Two snowman teams play football](docs/images/tschutte.webp) |
| Build up speed and stay on one skate. Best of three counts. | Two teams push a giant snowball into the goal. An extra teammate balances odd groups. |
| **Hot Chocolate** | **Higher or Lower** |
| ![Players balance hot chocolate while waddling](docs/images/schoggi.webp) | ![Two books appear in a publication date challenge](docs/images/hoeher_tiefer.webp) |
| Try to walk like a penguin without spilling your cup. | Choose which book came first, which mountain is higher, or which animal sleeps longer. |

[Find a game for your group size](https://stubespiel.ralfboltshauser.com/en#games). Some games work solo. Others need two or three people. The host phone shows what’s available.

### If someone needs a hand

- **More time to answer**. Pick a party game on the host phone and turn on **Extra time to answer** for 50% longer prompts. The round still moves on as soon as everyone answers.
- **Phone feedback**. Tap the speaker to set phone sounds and vibration independently of TV volume. Touch controls are remembered on this phone. Vibration depends on the device and browser.
- **Motion controls**. Allow motion access when asked, hold the phone securely and make small movements. Leave space around you. If the phone stays still on screen, choose touch controls. You can play seated.
- **Skating**. Hold the phone flat like a tray. Lower one edge slightly. During practice, check both arrows. The first dot is your movement and the second shows what the TV received. If the second one stops responding, check Wi-Fi and reopen the controller.
- **No connection**. Keep the TV app open, turn off guest Wi-Fi isolation if you control the network, or use a shared private network. Scan the current code again. The TV hosts the game and needs to stay awake.
- **TV shortcuts**. Press Esc to end the game, 0 to pick at random, 1–9 for a quick start, E for awards, S for sound or M to mute music.

### Updates

When a newer stable release for your system is available, the TV lobby offers a link to the release notes and download. Finish your evening first. Quit the app, install the new version. The app never installs code in the background. Refresh the browser for new phone controls.

## Run from source

[Step-by-step instructions for Windows, macOS and Linux](docs/build-from-source.md) · [Source ZIP](https://github.com/ralfboltshauser/stubespiel/archive/refs/tags/v1.2.0.zip)

1. Extract the entire source ZIP and open [Godot 4.6.2 Standard](https://godotengine.org/download/archive/4.6.2-stable/).
2. Click **Import**, select `godot/project.godot` and open the project. Wait for the first import to finish.
3. Click **Run Project** or press **F5**. Scan the QR code with your phones.

The project bundles the native WebRTC libraries and uses the hosted phone controller. No web development setup is needed to play. To create a standalone app, follow the [export steps](docs/build-from-source.md#make-a-standalone-app).

## Web development

For web development use **Node 24**, npm 11 and Python 3. Install from the repository root.

```sh
npm ci
npm run dev
```

| Workspace | Run locally | Build | Test |
| --- | --- | --- | --- |
| [TV](godot) · Godot | `npm run tv` | `npm run build -w @stube/tv` imports assets | `npm run test -w @stube/tv` |
| [Phone](controller) · React and Vite | `npm run dev -w stubespiel-controller` | `npm run build -w stubespiel-controller` | `npm test -w stubespiel-controller` |
| [Website](web) · Next.js and UI SDK | `npm run dev -w @stube/web` | `npm run build -w @stube/web` | `npm test -w @stube/web` |

The website opens at `http://localhost:3000/en`. The controller uses port 5173. For a local controller, pass `-- --controller=https://your-test-host` to the game. Use HTTPS for phone sensors. Plain Vite handles the UI. Vercel serves the backup signalling function.

Run `npm run check` for the Turborepo build and test suite. Set `GODOT` to the binary path if necessary. All automated Godot checks run headless. Run `bash tests/party.sh` for all 21 games or `bash tests/party.sh gratwanderung` for skating alone. See the [playtest checklist and performance results](docs/polish.md). Use `-- --no-net --bots=4 --lang=fr --autostart=eisstock --quit-after-game` for a local game without phones.

### Contributing

Start with [the phone protocol](docs/protocol.md) and [the game contract](godot/core/game.gd). New games need a cover, player limits, instructions in all five languages and a way to finish when someone stops responding. Run `python3 scripts/site-data.py` after changing the game catalogue. Keep sample screenshots free of live room codes.

[Release and update guide](docs/release.md) · [Asset inventory](docs/assets.md) · [Credits and third-party licences](CREDITS.md)

The original code and artwork remain under the author’s copyright. Third-party assets and libraries retain their own terms.
