"""Exercise the actual release package on a matching native runner."""
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
from tempfile import TemporaryDirectory

version = json.loads(Path("package.json").read_text())["version"]
platform, asset = {
    "win32": ("Windows", "Stubespiel-Windows-Setup.exe"),
    "darwin": ("macOS", "Stubespiel-macOS.dmg"),
    "linux": ("Linux", "Stubespiel-Linux-x86_64.tar.gz"),
}[sys.platform]
package = Path("release", asset).resolve()


def verify(path, digest):
    with path.open("rb") as source:
        if hashlib.file_digest(source, "sha256").hexdigest() != digest:
            raise ValueError(f"Checksum mismatch for {path}")


def run(*args):
    subprocess.run(args, check=True, timeout=120)


def smoke(binary, tmp):
    log = tmp / "game.log"
    try:
        run(binary, "--headless", "--log-file", log, "--fixed-fps", "30", "--quit-after", "18000",
            "--", "--check-webrtc", "--no-net", "--bots=3", "--autostart=gratwanderung", "--quit-after-game")
    finally:
        output = log.read_text(encoding="utf-8") if log.exists() else ""
        sys.stdout.buffer.write(output[-2000:].encode("utf-8"))
    if (f"[package] WebRTC OK {platform} {version}" not in output
            or "[main] finished gratwanderung" not in output or "SCRIPT ERROR" in output):
        raise RuntimeError("Package did not complete the WebRTC and game checks")


manifest = package.with_name("SHA256SUMS")
verify(manifest, sys.argv[1])
verify(package, dict(line.split()[::-1] for line in manifest.read_text().splitlines())[asset])
with TemporaryDirectory() as folder:
    tmp = Path(folder)
    if platform == "macOS":
        mount = tmp / "disk"
        run("codesign", "--verify", "--strict", package)
        run("hdiutil", "attach", "-readonly", "-nobrowse", "-mountpoint", mount, package)
        try:
            app = tmp / "Stubespiel.app"
            assert (mount / "Applications").readlink() == Path("/Applications")
            run("ditto", mount / app.name, app)
        finally:
            run("hdiutil", "detach", "-force", mount)
        run("codesign", "--verify", "--deep", "--strict", app)
        smoke(app / "Contents/MacOS/Stubespiel", tmp)
    elif platform == "Linux":
        run("tar", "-xzf", package, "-C", tmp)
        smoke(tmp / "Stubespiel/Stubespiel", tmp)
    else:
        install = Path(os.environ["LOCALAPPDATA"]) / "Programs/Stubespiel"
        shortcut = Path(os.environ["APPDATA"]) / "Microsoft/Windows/Start Menu/Programs/Stubespiel.lnk"
        if os.getenv("GITHUB_ACTIONS") != "true" or install.exists() or shortcut.exists():
            raise RuntimeError("Only install on a clean CI runner")
        run(package, "/S")
        try:
            assert shortcut.is_file()
            smoke(install / "Stubespiel.exe", tmp)
        finally:
            run(install / "Uninstall.exe", "/S", "_?=" + str(install))
        assert not shortcut.exists() and not (install / "Stubespiel.exe").exists()
