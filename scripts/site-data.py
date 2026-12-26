"""Refresh the standalone web catalogue from the authoritative TV collection."""
import json
from pathlib import Path
import shutil
import re

repo = Path(__file__).resolve().parents[1]
web = repo / "web"
original = (repo / "godot/core/games.gd").read_text()
games = json.loads(re.search(r'const ALL := (\[.*?\n\])', original, re.S)[1].replace(',\n]', '\n]'))
translations = json.loads((repo / "godot/i18n/games.json").read_text())
result = []
for game in games:
    key = game["id"]
    entry = {k: game[k] for k in ("id", "kind", "min")}
    for field in ("title", "desc"):
        text = game[field]
        entry[field] = [text, *translations[text]]
    result.append(entry)
    cover = f"covers/{key}.jpg"
    shutil.copy(repo / "controller/public" / cover, web / "public" / cover)
    photo = repo / f"docs/images/{key}.webp"
    if photo.exists():
        entry["photo"] = True
        shutil.copy(photo, web / "public" / photo.name)
(web / "games.json").write_text(json.dumps(result, ensure_ascii=False, indent=2) + "\n")
