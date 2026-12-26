"""Validate translation tables, Godot format strings and complete question decks."""
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1] / "godot"
PACKS = ROOT / "i18n" / "packs"
LANGUAGES = ("en", "fr", "it", "es")


def read(path):
    def unique(pairs):
        result = dict(pairs)
        assert len(pairs) == len(result), f"Duplicate JSON key in {path}"
        return result
    return json.loads(path.read_text(encoding="utf8"), object_pairs_hook=unique)


def check_row(key, row):
    assert len(row) == len(LANGUAGES), key
    for text in row:
        assert isinstance(text, str) and text.strip(), key
        # Values are formatted after translation, so order and types must match.
        pattern = r"%[+0-9.\-]*[sdif%]"
        assert re.findall(pattern, key) == re.findall(pattern, text), (key, text)


catalog = {}
for path in (ROOT / "i18n").glob("*.json"):
    for key, row in read(path).items():
        assert key not in catalog, f"Duplicate translation for {key!r}"
        check_row(key, row)
        catalog[key] = row

for folder in ("core", "games", "scenes"):
    for path in (ROOT / folder).rglob("*.gd"):
        text = path.read_text()
        for match in re.finditer(r'Locale\.t\(("(?:[^"\\]|\\.)*")\)', text):
            assert json.loads(match[1]) in catalog, (path, match[1])

games = (ROOT / "core" / "games.gd").read_text()
for key in re.findall(r'"(?:title|desc)": "([^"]+)"', games):
    assert key in catalog, key

total = 0
for path in (ROOT / "games").glob("*/*.json"):
    game = path.parent.name
    if game == "rueckwaerts":  # Matched to recordings, including backwards syllables.
        continue
    if game == "hoeher_tiefer":
        comparison = read(PACKS / "hoeher_tiefer.json")
        for group in read(path)["groups"]:
            terms = comparison[group["id"]]
            for field in ("title", "question", "up", "down", "unit"):
                assert not group[field] or group[field] in terms, (group["id"], field)
            for key, row in terms.items():
                check_row(key, row)
            if group["id"] == "buchstaben":
                for col in range(len(LANGUAGES)):
                    words = [terms[item["name"]][col] for item in group["items"]]
                    assert all(word.isalpha() for word in words) and len(set(words)) == len(words)
            total += len(group["items"])
        continue
    name = path.stem if game == "schwindler" else game
    original = read(path)
    total += len(original)
    for lang in LANGUAGES:
        pack = PACKS / f"{name}.{lang}.json"
        cards = read(pack)
        assert len(original) == len(cards), pack
        for source, card in zip(original, cards):
            if isinstance(source, str):
                assert isinstance(card, str) and card.strip(), pack
                continue
            assert card["q"].strip(), pack
            if game == "bluff":
                assert card["q"].count("___") == 1 and card["info"].strip(), card
                assert len(card["decoys"]) == 3 and len(set(card["decoys"] + [card["answer"]])) == 4, card
                assert isinstance(card["alts"], list), card
            elif game == "spaltpilz":
                assert len(set(card["but"])) == 3, card
            elif game == "schoggi":
                assert card["sit"].strip() and card["move"] == source["move"], card
            elif game == "herdentrieb":
                assert all(group and all(group) for group in card.get("same", [])), card

print(f"OK {len(catalog)} interface strings and {total} prompts and comparison items in five languages")
