extends "res://scenes/kit/prompt_game.gd"
## Wer isch's?  Everyone answers a prompt in secret. Then every answer appears
## on the TV and all but its author pick who wrote it. All picks come before the
## first reveal, so nobody can solve the last answers by elimination and every
## author has the same chance to stay hidden.
##
## Points: 1 for a right pick and 1 more for the quickest right one (with at
## least two right). Author: 2 if nobody found out, 1 if at most a
## third did. Same answer twice: one card, any of its authors is a right pick.

const PROMPTS := "res://games/wer_isch_s/prompts.json"
const Suspects := preload("res://games/wer_isch_s/suspects.gd")
const ROUNDS := 4
const WRITE_SEC := 75.0
const VOTE_SEC := 25.0
const BUDGET_SEC := 600.0  # stop early rather than drag on

var _hits := {}     # pid -> right picks
var _hidden := {}   # pid -> times nobody found out
var _who: Control   # roster on the writing page
var _suspects: Control
var _progress: Control
var _phase := ""


func start(p_players: Array[String]) -> void:
	tint = Color("#3b1c2c")
	super(p_players)
	await intro("🕵️", Games.info(id_()).title, Locale.t("Alle antworten geheim auf eine Frage.\nDann ratet ihr, wer was geschrieben hat. Schnell sein lohnt sich!"))
	var prompts := Deck.draw(PROMPTS, ROUNDS)
	var empty := 0
	for i in prompts.size():
		var began := clock
		var last := i == prompts.size() - 1 or clock + (clock / i if i > 0 else 0.0) * 2.0 > BUDGET_SEC
		header.text = Locale.t("Runde %d") % (i + 1)
		if last and i > 0:
			await finale()
		empty = 0 if await _round(str(prompts[i])) else empty + 1
		print("[wer_isch_s] round %d took %.0f s" % [i + 1, clock - began])
		if last or empty >= 2:
			break
	finished.emit(points, end_lines())


func _round(prompt: String) -> bool:
	var seated := players.duplicate()
	var answers := await _write(prompt, seated)
	if answers.is_empty():
		await _nobody()
		return false
	var cards := Answers.group(answers)
	cards.shuffle()
	for i in cards.size():
		await _vote(prompt, cards[i], seated, i, cards.size())
	cards.shuffle()
	for i in cards.size():
		await _reveal(prompt, cards[i], seated, i == 0)
	return true


# --- write ---------------------------------------------------------------

func _write(prompt: String, seated: Array) -> Dictionary:
	_phase = "write"
	new_page()
	Sfx.music("music_think")
	Sfx.play("whoosh")
	var c := UI.board(48)
	c.size = Vector2(1560, 360)
	c.add_child(UI.fit_label(prompt, Vector2(1420, 310), 112, UI.INK, 56))
	put(c, Vector2(180, 150), 0.15)
	put(UI.fit_label(Locale.t("Schreib deine Antwort geheim aufs Handy"), Vector2(1700, 70), 50), Vector2(110, 556), 0.5)
	_who = crowd(seated, 640)
	var out: Dictionary = await collect(seated, func(_pid): return {
		"kind": "text", "title": header.text, "prompt": prompt, "placeholder": Locale.t("Deine Antwort"), "max": 60, "button": Locale.t("Abschicken")}, WRITE_SEC)
	await pause(1.0)
	return out.duplicate()


func on_answer(pid: String, value: Variant) -> void:
	Sfx.play("submit", -4.0, randf_range(0.96, 1.06))
	if _phase == "write":
		_who.set_done(pid)
		show(pid, {"kind": "wait", "title": Locale.t("Abgeschickt"), "text": str(value), "sub": Locale.t("Verrate nichts!"), "emoji": "🤫"})
	else:
		# Only a number on the TV: names here would show who is not picking.
		_progress.set_count(_got.size())
		show(pid, {"kind": "wait", "title": Locale.t("Getippt"), "text": Room.name_of(str(value)), "sub": Locale.t("Mal sehen, ob das stimmt."), "emoji": Room.p(str(value)).get("avatar", "👀")})


func on_roster_changed() -> void:
	if _phase == "write" and is_instance_valid(_who):
		_who.refresh()


func _nobody() -> void:
	new_page()
	hero("geschmolzen", 340, Vector2(790, 170), 0.1)
	put(UI.fit_label(Locale.t("Diesmal hat niemand etwas geschrieben"), Vector2(1600, 200), 76), Vector2(160, 520), 0.2)
	show_all({"kind": "wait", "text": Locale.t("Weiter geht es mit der nächsten Frage"), "emoji": "😴"})
	await pause(3.0)


# --- pick ----------------------------------------------------------------

func _answer_page(prompt: String, card: Dictionary, seated: Array, kicker := "") -> void:
	new_page()
	put(UI.fit_label(prompt + kicker, Vector2(1700, 60), 44, UI.HONEY), Vector2(110, 112))
	var c := UI.board(44)
	c.size = Vector2(1560, 272)
	c.add_child(UI.fit_label(Locale.t("«%s»") % card.text, Vector2(1440, 230), 104, UI.INK, 52))
	put(c, Vector2(180, 186), 0.1)
	_suspects = Suspects.new()
	_suspects.setup(seated, world)
	put(_suspects, Vector2(60, 602 if seated.size() > 4 else 690))


func _vote(prompt: String, card: Dictionary, seated: Array, i: int, n: int) -> void:
	_phase = "vote"
	card["votes"] = {}
	var voters := seated.filter(func(p): return p not in card.pids and not Room.p(p).is_empty())
	var writers := 0
	for p in seated:
		writers += 1 if Room.p(p).get("online", false) else 0
	if voters.is_empty() or n == 1 and card.pids.size() == 1 and writers <= 1:
		return  # nothing to guess, the reveal explains it
	_answer_page(prompt, card, seated, "  ·  " + Locale.t("Antwort %d von %d") % [i + 1, n] if n > 1 else "")
	Sfx.play("reveal", -4.0)
	var twins: int = card.pids.size()
	var ask := Locale.t("Wer hat das geschrieben?") if twins == 1 else Locale.t("%d Leute schrieben das! Finde eine Person.") % twins
	put(UI.fit_label(ask, Vector2(1700, 80), 58), Vector2(110, 484), 0.35)
	_progress = Progress.new()
	_progress.total = voters.filter(func(p): return Room.p(p).get("online", false)).size()
	put(_progress, Vector2(960, 1034))
	for pid in card.pids:
		show(pid, {"kind": "wait", "title": Locale.t("Das ist deine Antwort"), "text": str(card.text), "emoji": "🤫", "secret": true,
			"sub": Locale.t("Lass dir nichts anmerken und tippe ruhig weiter auf dem Handy herum.")})
	card.votes = (await collect(voters, func(pid): return {
		"kind": "choice", "title": Locale.t("Wer hat das geschrieben?"), "prompt": Locale.t("«%s»") % card.text, "style": "list" if seated.size() > 5 else "big",
		"options": _options(pid, seated)}, VOTE_SEC)).duplicate()
	card["took"] = _took.duplicate()
	await pause(0.7)


func _options(voter: String, seated: Array) -> Array:
	var out := []
	for pid in seated:
		if pid != voter and not Room.p(pid).is_empty():
			out.append({"id": pid, "label": Room.name_of(pid), "emoji": Room.p(pid).avatar, "color": "#" + Room.color_of(pid).to_html(false)})
	return out


# --- reveal --------------------------------------------------------------

func _reveal(prompt: String, card: Dictionary, seated: Array, first: bool) -> void:
	_phase = "reveal"
	Sfx.stop_music()
	if first:
		new_page()
		show_all({"kind": "wait", "text": Locale.t("Jetzt kommt die Auflösung"), "sub": Locale.t("Schau auf den Fernseher."), "emoji": "🥁"})
		put(UI.fit_label(Locale.t("Und jetzt die Auflösung!"), Vector2(1700, 200), 120), Vector2(110, 420), 0.1)
		Sfx.play("whoosh")
		await pause(1.8)
	_answer_page(prompt, card, seated)
	var line := UI.fit_label(Locale.t("Wer war das?"), Vector2(1700, 88), 62)
	put(line, Vector2(110, 482), 0.2)
	await pause(1.0)

	# Everybody's pick lands under the suspect.
	var voters: Array = card.votes.keys()
	voters.shuffle()
	for v in voters:
		_suspects.add_vote(card.votes[v], v)
		Sfx.play("pop", -3.0, randf_range(0.9, 1.15))
		await pause(0.22)
	var authors: Array = card.pids.filter(func(p): return p in seated)
	if not voters.is_empty():
		Sfx.play("drumroll")
		await _suspects.spotlight(authors)
	_suspects.unmask(authors)
	Sfx.play("correct")

	var right := voters.filter(func(v): return card.votes[v] in authors)
	var names := ""
	if authors.size() == 1:
		names = Room.name_of(authors[0])
	elif authors.size() == 2:
		names = Locale.t("%s und %s") % [Room.name_of(authors[0]), Room.name_of(authors[1])]
	elif authors.size() > 2:
		names = Locale.t("%d Leute") % authors.size()
	var tail := ""
	var bonus := 0
	if voters.is_empty():
		tail = Locale.t("Alle dachten dasselbe!") if authors.size() > 1 else ""
	elif right.is_empty():
		tail = Locale.t("Niemand hat es gemerkt!")
		bonus = 2
	elif right.size() * 3 <= voters.size():
		tail = Locale.t("Nur %s hat es gemerkt") % Room.name_of(right[0]) if right.size() == 1 else Locale.t("Nur %d haben es gemerkt") % right.size()
		bonus = 1
	elif right.size() == voters.size():
		tail = Locale.t("Alle haben es gemerkt!") if voters.size() > 1 else Locale.t("Richtig getippt!")
	else:
		tail = Locale.t("%d von %d haben es gemerkt") % [right.size(), voters.size()]
	UI.set_fit(line, "%s: %s" % [names, tail] if tail != "" else names, 66)
	line.add_theme_color_override("font_color", UI.HONEY)
	UI.bump(line, 1.06)

	var quick := ""
	if right.size() > 1:
		quick = right.reduce(func(a, b): return a if card.took[a] <= card.took[b] else b)
	for v in right:
		_score(v, (2 if v == quick else 1) * factor)
		_hits[v] = _hits.get(v, 0) + 1
	for a in authors:
		if bonus > 0:
			_score(a, bonus * factor)
		if bonus == 2:
			_hidden[a] = _hidden.get(a, 0) + 1
	for pid in players:
		if pid in authors:
			show(pid, {"kind": "result", "title": Locale.t("Deine Antwort"), "text": tail if tail != "" else Locale.t("Das warst du!"), "points": bonus * factor, "emoji": "🥳" if bonus > 0 else "😄"})
		elif card.votes.has(pid):
			var ok := pid in right
			show(pid, {"kind": "result", "text": (Locale.t("Richtig, und am schnellsten!") if pid == quick else Locale.t("Richtig!")) if ok else Locale.t("Leider nein"),
				"points": (2 if pid == quick else 1) * factor if ok else 0, "emoji": ("⚡" if pid == quick else "🎯") if ok else "🙈"})
			Room.fx(pid, "sound", {"name": "correct" if ok else "wrong"})
		else:
			show(pid, {"kind": "result", "text": names, "emoji": "👀"})
	await pause(4.4)


func _score(pid: String, n: int) -> void:
	points[pid] = points.get(pid, 0) + n
	_suspects.fly(pid, "+%d" % n)


func end_lines() -> Array:
	var out := []
	var nose := champion(_hits, 2)
	if nose != "":
		out.append(title_for(nose, "👃", "Spürnase", Locale.t("%s landete %d Treffer") % [Room.name_of(nose), _hits[nose]]))
	var ghost := champion(_hidden)
	if ghost != "":
		out.append(title_for(ghost, "👻", "Phantom", Locale.t("%s blieb %s unerkannt") % [Room.name_of(ghost), Locale.t("einmal") if _hidden[ghost] == 1 else Locale.t("%d-mal") % _hidden[ghost]]))
	return out


## Anonymous dots: how many have picked.
class Progress extends Control:
	var total := 0
	var _n := 0

	func set_count(n: int) -> void:
		_n = n
		queue_redraw()

	func _draw() -> void:
		var n := maxi(total, _n)
		var f := UI.font()
		var text := Locale.t("%d von %d haben getippt") % [_n, n]
		var tw := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 36).x
		var w := n * 42.0 + 16.0 + tw
		draw_style_box(UI.box(Color(UI.NIGHT, 0.75), 34, 0, false), Rect2(-w / 2.0 - 30, -34, w + 60, 68))
		for i in n:
			draw_circle(Vector2(-w / 2.0 + 16 + i * 42.0, 0), 13, UI.HONEY if i < _n else Color(UI.SNOW, 0.25), true, -1.0, true)
		draw_string(f, Vector2(-w / 2.0 + n * 42.0 + 16, 13), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 36, UI.SNOW)
