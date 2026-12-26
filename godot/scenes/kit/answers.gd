extends RefCounted
## Decides when two typed answers mean the same thing: ignores case, spaces,
## punctuation, umlaut spelling, leading articles, simple endings and small typos.

const LEAD := {
	"de": ["der", "die", "das", "den", "dem", "des", "ein", "eine", "einen", "einem", "einer",
		"dr", "de", "d", "s", "e", "es", "en", "mein", "meine", "meinen", "mis", "min", "mini", "the", "a",
		"im", "in", "am", "an", "auf", "zum", "zur", "beim", "bim", "mit", "vom"],
	"en": ["the", "a", "an", "my", "in", "on", "at", "to", "with", "from"],
	"fr": ["le", "la", "les", "l", "un", "une", "des", "du", "de", "d", "mon", "ma", "mes",
		"a", "au", "aux", "dans", "en", "sur", "avec"],
	"it": ["il", "lo", "la", "l", "i", "gli", "le", "un", "uno", "una", "di", "del", "dello", "della",
		"dell", "dei", "degli", "delle", "mio", "mia", "miei", "mie", "in", "a", "al", "all", "alla", "con"],
	"es": ["el", "la", "los", "las", "un", "una", "unos", "unas", "mi", "mis", "en", "a", "al", "de", "del", "con"],
}
const FOLD := {"ä": "a", "ö": "o", "ü": "u", "ß": "ss", "à": "a", "â": "a", "á": "a", "é": "e", "è": "e",
	"ê": "e", "ë": "e", "î": "i", "ï": "i", "í": "i", "ì": "i", "ô": "o", "ó": "o", "ò": "o", "û": "u", "ù": "u",
	"ú": "u", "ç": "c", "ñ": "n", "œ": "oe", "æ": "ae"}


static func normal(raw: String) -> String:
	var s := raw.to_lower()
	for k in FOLD:
		s = s.replace(k, FOLD[k])
	if Locale.code == "de":
		s = s.replace("ae", "a").replace("oe", "o").replace("ue", "u")
	var clean := ""
	for ch in s:
		if ch >= "\u0300" and ch <= "\u036f":
			continue  # accents typed separately from their base letter
		clean += ch if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") else " "
	var words := Array(clean.split(" ", false))
	while words.size() > 1 and words[0] in LEAD[Locale.code]:
		words.pop_front()
	var out := "".join(words)
	return out if out != "" else raw.strip_edges().to_lower()


## Both arguments already normalised.
static func same(a: String, b: String) -> bool:
	if a == b:
		return true
	var short := a if a.length() <= b.length() else b
	var long := b if a.length() <= b.length() else a
	for ch in short + long:
		if ch >= "0" and ch <= "9":
			return false  # 1984 and 1985 are different answers
	if short.length() >= 3 and _ending(short, long):
		return true
	if short.length() < 5 or short[0] != long[0]:
		return false
	return distance(short, long) <= (2 if short.length() >= 9 else 1)


## Common singular/plural pairs, including short words too small for fuzzy matching.
static func _ending(a: String, b: String) -> bool:
	match Locale.code:
		"de":
			if a.length() == 3:
				return b in [a + "e", a + "s"]
			return b.begins_with(a) and b.substr(a.length()) in ["e", "n", "en", "er", "s", "es", "li"]
		"en":
			return b in [a + "s", a + "es"] or (a.ends_with("y") and b == a.left(-1) + "ies")
		"fr":
			return b in [a + "s", a + "x"] or (a.ends_with("al") and b == a.left(-1) + "ux")
		"it":
			return a.left(-1) == b.left(-1) and a[-1] + b[-1] in ["oi", "io", "ei", "ie", "ae", "ea"]
		"es":
			return b in [a + "s", a + "es"] or (a.ends_with("z") and b == a.left(-1) + "ces")
	return false


## Edits between two words; swapping two neighbours counts as one.
static func distance(a: String, b: String) -> int:
	var d := []
	for i in a.length() + 1:
		var row := []
		row.resize(b.length() + 1)
		row.fill(0)
		row[0] = i
		d.append(row)
	for j in b.length() + 1:
		d[0][j] = j
	for i in range(1, a.length() + 1):
		for j in range(1, b.length() + 1):
			var cost := 0 if a[i - 1] == b[j - 1] else 1
			d[i][j] = mini(mini(d[i - 1][j] + 1, d[i][j - 1] + 1), d[i - 1][j - 1] + cost)
			if i > 1 and j > 1 and a[i - 1] == b[j - 2] and a[i - 2] == b[j - 1]:
				d[i][j] = mini(d[i][j], d[i - 2][j - 2] + 1)
	return d[a.length()][b.length()]


## answers: pid -> text. synonyms: optional [["Handy", "Natel"], …].
## Returns [{text, pids}], largest group first; text is the spelling most used,
## on a tie the tidier one (capital letter, short).
static func group(answers: Dictionary, synonyms: Array = []) -> Array:
	var by_norm := {}  # normal form -> pids
	for pid in answers:
		var n := normal(answers[pid])
		for set_ in synonyms:
			for w in set_:
				if same(n, normal(w)):
					n = normal(set_[0])
		if not by_norm.has(n):
			by_norm[n] = []
		by_norm[n].append(pid)
	var forms := by_norm.keys()
	forms.sort_custom(func(a, b): return by_norm[a].size() > by_norm[b].size())
	var groups := []
	for n in forms:
		var home: Dictionary = {}
		for g in groups:  # compare with the group's main form only, so typos cannot chain
			if same(n, g.form):
				home = g
				break
		if home.is_empty():
			groups.append({"form": n, "pids": by_norm[n].duplicate()})
		else:
			home.pids.append_array(by_norm[n])
	for g in groups:
		var spell := {}
		for pid in g.pids:
			var t: String = answers[pid].strip_edges()
			spell[t] = spell.get(t, 0) + 1
		var best: String = answers[g.pids[0]].strip_edges()
		for t in spell:
			if _looks(t, spell[t]) > _looks(best, spell[best]):
				best = t
		g["text"] = best
	groups.sort_custom(func(a, b): return a.pids.size() > b.pids.size())
	return groups


static func _looks(t: String, count: int) -> float:
	return count * 100.0 + (20.0 if t.left(1) != t.left(1).to_lower() else 0.0) - (10.0 if t == t.to_upper() else 0.0) - t.length() * 0.2
