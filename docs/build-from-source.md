# Run or build Stubespiel from source

You only need **Godot 4.6.2 Standard** to play from the editor. No Node.js, GitHub account, signing certificate or separate phone server is required. The project includes prebuilt native WebRTC libraries for phone connections. These steps build the game using those libraries and the official Godot engine.

## Play without making an installer

1. On your computer, download the [Stubespiel source ZIP](https://github.com/ralfboltshauser/stubespiel/archive/refs/tags/v1.2.0.zip). Extract the whole ZIP to a folder you can write to. On Windows choose **Extract All**. Keep the files together.
2. Download [Godot Engine 4.6.2 Standard](https://godotengine.org/download/archive/4.6.2-stable/) for your system. On Windows, extract Godot and open the editor executable. On Mac, drag Godot into Applications and open it. On Linux, extract the editor, allow it to run as a program in its file properties, then open it.
3. In Godot’s Project Manager, click **Import**. Inside the extracted Stubespiel folder, open **godot** and select **project.godot**. Choose **Import & Edit** or open the imported project. Wait for the assets to finish importing.
4. Click **Run Project** (the play triangle at the top right) or press **F5**. On some keyboards use **Fn + F5**. The game should open with a four-letter room code and a QR code.
5. Put the computer and phones on the same private Wi-Fi with internet access. Scan the QR code on each phone or [enter the four letters](https://stubespiel.vercel.app/). The first person to join picks a game.

Next time, open Stubespiel in Godot and press **F5**. You can stop here.

## Make a standalone app

The website’s Windows and Linux downloads target x86-64. The Mac build supports Apple silicon and Intel. Build on the computer you’ll use to play.

1. In the editor, open **Editor → Manage Export Templates**. Install the templates for **4.6.2 stable**. If needed, download the standard templates from the [Godot archive](https://godotengine.org/download/archive/4.6.2-stable/) and choose **Install from File**.
2. Create an empty folder called `build` next to the `godot` folder. In Godot, open **Project → Export** and select the existing preset for your system.
3. Click **Export Project**, turn off **Export With Debug**, and save using the filename below. The pack-only option leaves out the executable.

| Preset | Save as | How to open it |
| --- | --- | --- |
| Windows | `Stubespiel.exe` | Double-click the EXE. Keep the PCK and WebRTC DLL beside it. |
| macOS | `Stubespiel.app` | Complete the local signing step below, then open the app in Finder. |
| Linux | `Stubespiel` | Keep the WebRTC SO beside the executable. Run `./Stubespiel` in that folder. |

### Local Mac signing

For a Mac app you exported yourself, open Terminal in the extracted project folder containing `build`. Sign the bundled framework first, then the app. This uses a local ad hoc signature. It does not notarize a download or identify a publisher. For sharing builds, see the [release guide](release.md).

```sh
app="build/Stubespiel.app"
codesign --force --sign - "$app"/Contents/Frameworks/*.framework
codesign --force --sign - "$app"
codesign --verify --deep --strict "$app"
```

## If you get stuck

- **No project in Godot** — Extract the ZIP first, then select the file inside `godot`. The top-level folder also holds the website and controller.
- **Missing export templates** — The editor and templates must both be version 4.6.2. You can still run the project with F5.
- **WebRTC library error** — Keep `godot/addons/webrtc_native` intact. Check whether your operating system blocked a native library. Keep security protection enabled. If you already have Git, you can get the same release with the command below and import that folder.
- **The phone can’t join** — Leave the lobby open and use its current code. Guest Wi-Fi may prevent devices from seeing each other.

```sh
git clone --depth 1 --branch v1.2.0 https://github.com/ralfboltshauser/stubespiel.git
```

## Optional command line

From the extracted project folder, use the path to your Godot executable in place of `godot` if it isn’t on your PATH. Run the first two commands to play. For a standalone build, install export templates first, create the `build` folder and run only the export command for your platform. Export paths are relative to the Godot project.

```sh
godot --headless --path godot --import
godot --path godot

godot --headless --path godot --export-release Windows ../build/Stubespiel.exe
godot --headless --path godot --export-release macOS ../build/Stubespiel.app
godot --headless --path godot --export-release Linux ../build/Stubespiel
```

For the Mac export, follow the local signing step above. Godot’s [export documentation](https://docs.godotengine.org/en/4.6/tutorials/export/exporting_projects.html) covers the editor and command line.
