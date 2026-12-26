extends RefCounted
## Draws prompts from a JSON list without repeating any until all were used.
## Remembered in user://, so restarting the app in mid-evening is fine too.

const STORE := "user://used_prompts.cfg"
# Local playtests must not use up the family's questions.
static var _test_deck := ConfigFile.new()


## Up to n entries of the JSON array at `path`. An entry is a string or a
## dictionary with a "q" field; the returned entries are as in the file.
static func draw(path: String, n: int) -> Array:
	var all: Array = Locale.pack(path).duplicate()
	all.shuffle()
	var testing := "--no-net" in OS.get_cmdline_user_args()
	var cfg := _test_deck if testing else ConfigFile.new()
	if not testing:
		cfg.load(STORE)
	# Preserve the existing German history. Translated decks cycle independently.
	var history := path if Locale.code == "de" or path.ends_with("/songs.json") else path + "." + Locale.code
	var used: Array = cfg.get_value("used", history, [])
	var fresh := all.filter(func(e): return key(e) not in used)
	if fresh.size() < n:
		used = []
		for e in all:
			if fresh.size() >= n:
				break
			if e not in fresh:
				fresh.append(e)
	var out := fresh.slice(0, n)
	for e in out:
		used.append(key(e))
	cfg.set_value("used", history, used)
	if not testing:
		cfg.save(STORE)
	return out


static func key(e: Variant) -> String:
	return str(e.q) if e is Dictionary else str(e)
