"""Refresh browser notices after npm ci, or collect desktop notices with --desktop DIR."""
import argparse
import json
import shutil
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
FONTS = ("OFL-Fredoka.txt", "OFL-Nunito.txt")


def desktop(destination):
    files = [
        "CREDITS.md", "docs/assets.md",
        "godot/addons/godot/LICENSE.txt", "godot/addons/godot/COPYRIGHT.txt",
        "godot/addons/kenyoni/qr_code/LICENSE.md",
        "godot/addons/webrtc_native/NOTICE.md",
        *(f"godot/assets/fonts/{name}" for name in FONTS),
        *(p.relative_to(ROOT) for p in ROOT.glob("godot/addons/webrtc_native/LICENSE.*")),
    ]
    for name in files:
        target = destination / name
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(ROOT / name, target)


def browser(app):
    folder = ROOT / app
    sections = {}

    def include(label, path):
        # Group identical licences and keep generated files free of trailing spaces.
        body = "\n".join(line.rstrip() for line in path.read_text(encoding="utf-8").splitlines()).strip()
        sections.setdefault(body, []).append(label)

    fonts = folder / ("src/fonts" if app == "controller" else "public/fonts")
    for name in FONTS:
        include(name, fonts / name)

    packages = set(json.loads((folder / "package.json").read_text())["dependencies"])
    packages.add("scheduler")
    if app == "web":
        packages.update(("@swc/helpers", "styled-jsx"))
    for name in sorted(packages):
        package = folder / "node_modules" / name
        if not package.is_dir():
            package = ROOT / "node_modules" / name
        version = json.loads((package / "package.json").read_text())["version"]
        notices = sorted(p for p in package.iterdir() if p.stem.lower() in ("license", "notice"))
        if not notices:
            raise FileNotFoundError(f"No licence found for {name} in {package}")
        for path in notices:
            include(f"{name} {version}", path)
        if name == "next":
            # Next vendors libraries that have no separate entry in the npm lockfile.
            compiled = package / "dist/compiled"
            for path in sorted(compiled.rglob("LICENSE")):
                include(f"Next.js / {path.parent.relative_to(compiled).as_posix()}", path)

    output = folder / "public/THIRD_PARTY.txt"
    blocks = [f"Stubespiel {app} – fonts, direct dependencies and bundled libraries"]
    for body, names in sections.items():
        blocks.append("\n".join(names) + "\n\n" + body)
    output.write_text("\n\n----------------------------------------\n\n".join(blocks) + "\n", encoding="utf-8")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--desktop", "--mac", type=Path, metavar="DIR")
    args = parser.parse_args()
    if args.desktop:
        desktop(args.desktop)
    else:
        browser("controller")
        browser("web")
