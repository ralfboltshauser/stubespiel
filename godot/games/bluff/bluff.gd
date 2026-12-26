extends "res://scenes/kit/prompt_game.gd"
## Bluff: a true but odd statement with a gap. Everybody invents an answer,
## then all look for the real one among the bluffs.
##
## Points: 1 for finding the truth, 1 for each person who falls for your bluff.
## Whoever types the truth is told in secret and invents something else. Equal
## bluffs become one card and all its authors score. Nobody is offered their own.

const FACTS := "res://games/bluff/facts.json"
const Cards := preload("res://games/bluff/cards.gd")
const ROUNDS := 6
const MIN_CARDS := 5
const WRITE_SEC := 80.0
const PICK_SEC := 45.0

var _phase := ""
var _fact := {}
var _who: Control
var _cards: Control
var _options: Array = []  # {text, pids, real, votes}
var _fooled := {}
var _found := {}


func start(p_players: Array[String]) -> void:
	tint = Color("#331d4d")
	super(p_players)
	await intro("🎭", Games.info(id_()).title, Locale.t("Erfinde eine Antwort, die echt klingt.\nDanach suchen alle die wahre Antwort."), 8.0)
	var facts := Deck.draw(FACTS, ROUNDS)
	var silent := 0
	for i in facts.size():
		header.text = Locale.t("Runde %d von %d") % [i + 1, facts.size()]
		if i == facts.size() - 1 and i > 0:
			await finale()
		silent = 0 if await _round(facts[i]) else silent + 1
		if silent >= 2:
			break
	finished.emit(points, end_lines())


func _round(fact: Dictionary) -> bool:
	_fact = fact
	var seated := players.duplicate()
	var bluffs := await _write(seated)
	_build_options(bluffs)
	var votes := await _pick(seated)
	if bluffs.is_empty() and votes.is_empty():
		show_all({"kind": "wait", "text": Locale.t("Weiter geht es mit der nächsten Frage"), "emoji": "😴"})
	await _reveal(seated, votes)
	return not (bluffs.is_empty() and votes.is_empty())


# --- write ---------------------------------------------------------------

func _write(seated: Array) -> Dictionary:
	_phase = "write"
	new_page()
	Sfx.music("music_think")
	Sfx.play("whoosh")
	var c := UI.board(48)
	c.size = Vector2(1640, 390)
	c.add_child(UI.fit_label(_gap(), Vector2(1500, 340), 88, UI.INK, 56))
	put(c, Vector2(140, 136), 0.15)
	put(UI.fit_label(Locale.t("Erfinde etwas, das die anderen glauben"), Vector2(1700, 70), 54), Vector2(110, 566), 0.5)
	_who = crowd(seated, 655)
	var out: Dictionary = (await collect(seated, func(_pid): return _write_view(), WRITE_SEC)).duplicate()
	await pause(1.0)
	return out


func _write_view() -> Dictionary:
	return {"kind": "text", "title": Locale.t("Erfinde eine Antwort"), "prompt": _gap(), "placeholder": Locale.t("Deine erfundene Antwort"), "max": 60, "button": Locale.t("Abschicken")}


## The statement with a visible gap.
func _gap() -> String:
	return str(_fact.q).replace("___", "______")


func is_truth(text: String) -> bool:
	var n := Answers.normal(text)
	for t in [_fact.answer] + _fact.alts:
		if Answers.same(n, Answers.normal(str(t))):
			return true
	return false


func on_answer(pid: String, value: Variant) -> void:
	Sfx.play("submit", -4.0, randf_range(0.96, 1.06))
	if _phase == "write":
		if is_truth(str(value)):
			_got.erase(pid)
			var v := _write_view()
			v.title = Locale.t("Psst! Das ist die echte Antwort")
			v.prompt = Locale.t("Verrate nichts! Schreib etwas Falsches, das die anderen glauben.")
			_views[pid] = show(pid, v)
			return
		_who.set_done(pid)
		show(pid, {"kind": "wait", "title": Locale.t("Abgeschickt"), "text": str(value), "sub": Locale.t("Pokerface!"), "emoji": "🤫"})
	else:
		_cards.set_done(pid)
		show(pid, {"kind": "wait", "title": Locale.t("Gewählt"), "text": _options[int(value)].text, "sub": Locale.t("Mal sehen, ob das stimmt."), "emoji": "🤞"})


func on_roster_changed() -> void:
	if _phase == "write" and is_instance_valid(_who):
		_who.refresh()
	elif is_instance_valid(_cards):
		_cards.refresh()


# --- pick ----------------------------------------------------------------

func _build_options(bluffs: Dictionary) -> void:
	_options = [{"text": tidy(_fact.answer), "pids": [], "real": true}]
	for g in Answers.group(bluffs):
		_options.append({"text": tidy(g.text), "pids": g.pids, "real": false})
	var spare: Array = _fact.decoys.duplicate()
	spare.shuffle()
	for d in spare:
		if _options.size() >= MIN_CARDS:
			break
		var n := Answers.normal(d)
		if not _options.any(func(o): return Answers.same(n, Answers.normal(o.text))):
			_options.append({"text": tidy(d), "pids": [], "real": false})
	_options.shuffle()


## Same shape for truth and bluffs, so spelling gives nothing away.
static func tidy(raw: String) -> String:
	var s := raw.strip_edges().rstrip(".!?,; ").lstrip("\"«»„“'. ").rstrip("\"«»„“'")
	if s == "":
		s = raw.strip_edges()
	return s.left(1).to_upper() + s.substr(1)


func _pick(seated: Array) -> Dictionary:
	_phase = "pick"
	new_page()
	Sfx.play("reveal")
	put(UI.fit_label(_gap(), Vector2(1760, 126), 52, UI.SNOW, 38), Vector2(80, 90), 0.05)
	_cards = Cards.new()
	_cards.setup(_options, seated)
	put(_cards, Vector2.ZERO)
	var out: Dictionary = (await collect(seated, func(pid): return {
		"kind": "choice", "title": Locale.t("Was ist wahr?"), "prompt": _gap(), "style": "list", "options": _choices(pid)}, PICK_SEC)).duplicate()
	Sfx.stop_music()
	await pause(0.8)
	return out


func _choices(pid: String) -> Array:
	var out := []
	for i in _options.size():
		if pid not in _options[i].pids:
			out.append({"id": str(i), "label": _options[i].text})
	return out


# --- reveal --------------------------------------------------------------

func _reveal(seated: Array, votes: Dictionary) -> void:
	_phase = "reveal"
	for o in _options:
		o["votes"] = []
	for pid in votes:
		_options[int(votes[pid])].votes.append(pid)
	if not votes.is_empty():
		show_all({"kind": "wait", "text": Locale.t("Schau auf den Fernseher"), "sub": Locale.t("Wer ist reingefallen?"), "emoji": "🥁"})
	_cards.start_reveal()
	await pause(0.7)

	var traps := range(_options.size()).filter(func(i): return not _options[i].real and not _options[i].votes.is_empty())
	traps.sort_custom(func(a, b): return _options[a].votes.size() < _options[b].votes.size())
	var gain := {}
	for i in traps:
		var o: Dictionary = _options[i]
		_cards.focus(i)
		await pause(0.6)
		for v in o.votes:
			_cards.add_vote(i, v)
			Sfx.play("pop", -3.0, randf_range(0.9, 1.15))
			await pause(0.28)
		await pause(0.9)
		_cards.unmask(i)
		Sfx.play("wrong")
		for a in o.pids:
			gain[a] = gain.get(a, 0) + o.votes.size() * factor
			_fooled[a] = _fooled.get(a, 0) + o.votes.size()
			Room.fx(a, "sound", {"name": "correct"})
		if not o.pids.is_empty():
			_cards.points(i, o.votes.size() * factor)
		await pause(2.4)

	var t := 0
	while not _options[t].real:
		t += 1
	_cards.focus(-1)
	Sfx.play("drumroll")
	await pause(1.7)
	_cards.focus(t)
	_cards.unmask(t)
	Sfx.play("fanfare" if not _options[t].votes.is_empty() else "correct")
	await pause(0.5)
	for v in _options[t].votes:
		_cards.add_vote(t, v)
		gain[v] = gain.get(v, 0) + factor
		_found[v] = _found.get(v, 0) + 1
		Sfx.play("pop", -3.0, randf_range(0.9, 1.15))
		await pause(0.2)
	if not _options[t].votes.is_empty():
		_cards.points(t, factor)
	for pid in gain:
		points[pid] = points.get(pid, 0) + gain[pid]
	for pid in seated:
		show(pid, _verdict(pid, votes, gain.get(pid, 0)))
	await pause(1.2)
	for i in _options.size():  # the bluffs nobody believed
		if not _cards.cards[i].open and not _options[i].pids.is_empty():
			_cards.unmask(i)
	_cards.focus(t)
	await pause(2.4)
	await _truth(t)


func _verdict(pid: String, votes: Dictionary, n: int) -> Dictionary:
	if not votes.has(pid):
		return {"kind": "result", "text": Locale.t("Die Wahrheit: %s") % tidy(_fact.answer), "points": n, "emoji": "👀"}
	var o: Dictionary = _options[int(votes[pid])]
	if o.real:
		return {"kind": "result", "text": Locale.t("Du hast die Wahrheit gefunden!"), "points": n, "emoji": "🎯"}
	var by := Locale.t(" und ").join(o.pids.map(func(p): return Room.name_of(p)))
	var text := Locale.t("Reingefallen auf %s!") % by if by != "" else Locale.t("Reingefallen auf den Hausbluff!")
	return {"kind": "result", "text": text, "points": n, "emoji": "🙈"}


## The whole true sentence with its little story, and what the bluffs earned.
func _truth(t: int) -> void:
	new_page()
	var a: String = _fact.answer
	put(UI.fit_label(Locale.t("Das ist wirklich wahr!"), Vector2(1700, 90), 64, UI.HONEY), Vector2(110, 120), 0.0)
	var c := UI.board(48)
	c.size = Vector2(1640, 420)
	c.add_child(UI.fit_label(str(_fact.q).replace("___", a), Vector2(1500, 370), 88, UI.INK, 52))
	put(c, Vector2(140, 236), 0.1)
	put(UI.fit_label(_fact.info, Vector2(1600, 130), 54), Vector2(160, 690), 0.6)
	var right: Array = _options[t].votes
	var line := Locale.t("Niemand hat es gewusst")
	if not right.is_empty():
		var names := ", ".join(right.map(func(p): return Room.name_of(p)))
		line = Locale.t("Gefunden: %s") % names
	put(UI.fit_label(line, Vector2(1700, 110), 44, UI.HONEY, 36), Vector2(110, 868), 0.9)
	Sfx.play("whoosh", -6.0)
	await pause(6.0)


func end_lines() -> Array:
	var out := []
	var liar := champion(_fooled, 2)
	if liar != "":
		out.append(title_for(liar, "🎭", "Pokerface", Locale.t("%s hat %d-mal jemanden reingelegt") % [Room.name_of(liar), _fooled[liar]]))
	var nose := champion(_found, 2)
	if nose != "":
		out.append(title_for(nose, "🔍", "Wahrheitsnase", Locale.t("%s hat %d-mal die Wahrheit gefunden") % [Room.name_of(nose), _found[nose]]))
	return out
