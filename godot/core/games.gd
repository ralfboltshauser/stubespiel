class_name Games
## The collection. A game appears in the lobby when its scene exists.

const ALL := [
	{"id": "wer_isch_s", "title": "Wer isch's?", "emoji": "🕵️", "desc": "Alle schreiben, ihr ratet wer's war", "kind": "party", "min": 3},
	{"id": "herdentrieb", "title": "Herdentrieb", "emoji": "🐑", "desc": "Denk wie die Mehrheit", "kind": "party", "min": 3},
	{"id": "kritzelpost", "title": "Kritzelpost", "emoji": "✏️", "desc": "Zeichnen, raten, staunen", "kind": "party", "min": 3},
	{"id": "eisstock", "title": "Eisstock", "emoji": "🥌", "desc": "Schwing dein Handy, triff das Haus", "kind": "sport", "min": 1},
	{"id": "schlitteln", "title": "Schlitteln", "emoji": "🛷", "desc": "Den Berg hinunter, schubsen erlaubt!", "kind": "sport", "min": 1},
	{"id": "skispringen", "title": "Skispringen", "emoji": "🎿", "desc": "Abspringen, fliegen, sauber landen", "kind": "sport", "min": 1},
	{"id": "chilbi", "title": "Chilbi", "emoji": "🥫", "desc": "Wirf mit dem Handy die Büchsen um", "kind": "sport", "min": 1},
	{"id": "eisfischen", "title": "Eisfischen", "emoji": "🎣", "desc": "Warte auf den Grossen, dann zack!", "kind": "sport", "min": 1},
	{"id": "hoeher_tiefer", "title": "Höher oder tiefer", "emoji": "📈", "desc": "Mehr oder weniger? Schnell tippen lohnt sich", "kind": "party", "min": 2},
	{"id": "bluff", "title": "Bluff", "emoji": "🎭", "desc": "Erfinde Antworten, finde die Wahrheit", "kind": "party", "min": 3},
	{"id": "schwindler", "title": "Schwindler", "emoji": "🥸", "desc": "Eine Person kennt die Aufgabe nicht. Wer?", "kind": "party", "min": 3},
	{"id": "schoggi", "title": "Heissi Schoggi", "emoji": "☕", "desc": "Dein Handy ist eine volle Tasse. Nichts verschütten!", "kind": "sport", "min": 2},
	{"id": "rueckwaerts", "title": "Rückwärts-Jodler", "emoji": "📯", "desc": "Sing rückwärts, die anderen raten das Lied", "kind": "party", "min": 3},
	{"id": "schollenkampf", "title": "Schollenkampf", "emoji": "🧊", "desc": "Schubs die anderen ins kalte Wasser", "new": true, "kind": "sport", "min": 2},
	{"id": "gratwanderung", "title": "Gratwanderung", "emoji": "⛸️", "desc": "Auf einer Kufe durch eisige Kurven", "new": true, "kind": "sport", "min": 1},
	{"id": "samichlaus", "title": "Pssst, Samichlaus!", "emoji": "🎅", "desc": "Schleich zu den Säcken. Er darf dich nicht sehen", "new": true, "kind": "sport", "min": 1},
	{"id": "wackelfloss", "title": "Wackelfloss", "emoji": "🐄", "desc": "Halte die Kuh auf dem Floss im Gleichgewicht", "new": true, "kind": "sport", "min": 2},
	{"id": "murmeli", "title": "Murmeli-Alarm", "emoji": "🥕", "desc": "Einer hat den Hammer, alle anderen den Hunger", "new": true, "kind": "sport", "min": 2},
	{"id": "tschutte", "title": "Schneetschutte", "emoji": "⚽", "desc": "Zwei Teams, eine riesige Schneekugel", "new": true, "kind": "sport", "min": 2},
	{"id": "schneeballschlacht", "title": "Schneeballschlacht", "emoji": "❄️", "desc": "Zwei Teams, zwei Schneeburgen, viel Schnee", "new": true, "kind": "sport", "min": 2},
	{"id": "spaltpilz", "title": "Spaltpilz", "emoji": "🍄", "desc": "Wähl den Haken, der die Runde spaltet", "new": true, "kind": "party", "min": 3},
]


static func scene_path(id: String) -> String:
	return "res://games/%s/%s.tscn" % [id, id]


static func available() -> Array:
	var out := []
	for g in ALL:
		if ResourceLoader.exists(scene_path(g.id)):
			out.append(_localized(g))
	return out


static func info(id: String) -> Dictionary:
	for g in ALL:
		if g.id == id:
			return _localized(g)
	return {}


static func _localized(game: Dictionary) -> Dictionary:
	var copy := game.duplicate()
	copy.title = Locale.t(game.title)
	copy.desc = Locale.t(game.desc)
	return copy
