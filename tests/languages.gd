extends SceneTree
## Run with --headless --path godot -s ../tests/languages.gd -- --no-net --bots=2

var failed := false


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	run()


func check(ok: bool, reason: String) -> void:
	if not ok:
		push_error(reason)
		failed = true


func run() -> void:
	await create_timer(0.5).timeout
	var room := root.get_node("Room")
	var locale := root.get_node("Locale")
	var net := root.get_node("Net")
	var host: String = room.order[0]
	var guest: String = room.order[1]
	# A player can choose a name that is also a valid translation key.
	room.p(guest).name = "Schneeballschlacht"
	room.add_score(guest, 7)
	room.award(guest, "⚡", "Blitzfinger")
	room.input.emit(guest, {"language": "it"}, room.p(guest).view)
	room.input.emit(host, {"language": "??"}, room.p(host).view)
	check(locale.code == "de", "Accepted an invalid language or a guest change")
	var names := {"en": "Sled Race", "fr": "Course de luge", "it": "Gara di slitte", "es": "Carrera de trineos", "de": "Schlitteln"}
	var answers := load("res://scenes/kit/answers.gd")
	var variants := {"de": ["der Käse", "kaese"], "en": ["the cat", "cat"], "fr": ["l’école", "ecole"],
		"it": ["l’amico", "amico"], "es": ["el café", "cafe"]}
	for lang in names:
		var previous: int = room.p(guest).view.v
		room.input.emit(host, {"language": lang}, room.p(host).view)
		check(locale.code == lang and net.join_url().ends_with("&lang=" + lang), "Room or QR language: " + lang)
		check(room.p(guest).view.v != previous, "Stale view after changing language")
		for pid in room.order:
			if pid != host:
				check(not room.p(pid).view.has("games") and room.p(pid).view.lang == lang, "Guest received a catalogue or stale locale")
				continue
			var games: Array = room.p(pid).view.games
			var sled := games.filter(func(g): return g.id == "schlitteln")
			check(games.size() == 21 and sled.size() == 1 and sled[0].title == names[lang], "Wrong phone catalog: " + lang)
		check(room.name_of(guest) == "Schneeballschlacht" and room.p(guest).score == 7, "Player state changed")
		check(room.p(guest).view.titles[0].title == locale.t("Blitzfinger"), "Old badge language")
		var pair: Array = variants[lang]
		check(answers.normal(pair[0]) == answers.normal(pair[1]), "Article or accent mismatch: " + lang)
		check(not answers.same("1984", "1985"), "Numeric answers must be distinct")
		var facts: Array = locale.pack("res://games/bluff/facts.json")
		check(facts[0].has("source") and facts[0].q.contains("___"), "Fact metadata lost")
		var topics: Array = locale.pack("res://games/hoeher_tiefer/items.json").groups
		var original: Array = (load("res://games/hoeher_tiefer/items.json") as JSON).data.groups
		for i in topics.size():
			if topics[i].id == "buchstaben" and lang != "de":
				for item in topics[i].items:
					check(item.value == item.name.length(), "Wrong letter count: " + item.name)
			if lang != "de":
				check(topics[i].question != original[i].question, "Untranslated question: " + topics[i].id)
	if not failed:
		print("OK room controls, state, titles, answers and comparisons across five languages")
	quit(1 if failed else 0)
