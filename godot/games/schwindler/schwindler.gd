extends "res://scenes/kit/prompt_game.gd"
## Schwindler.  Every phone shows the same secret task ("point at whoever snores
## the loudest"), except for one: the Schwindler only knows what kind of task it
## is and has to act along. All do it at once, then the TV shows the task and
## everybody looks around. Two tasks, then the vote. Nobody has to type.
##
## Points: 2 for finding the Schwindler. Schwindler: 3 if nobody did, 2 if at most
## half did.

const Suspects := preload("res://games/wer_isch_s/suspects.gd")
const ROUNDS := 4
const TASKS := 2
const READ_SEC := 25.0
const LOOK_SEC := 10.0
const VOTE_SEC := 45.0
const BUDGET_SEC := 620.0
## how: what the TV may give away. act: what the Schwindler reads.
const KINDS := {
	"zeigen": {"icon": "👉", "how": "Zeigt auf jemanden", "act": "Zeig einfach auf irgendjemanden."},
	"finger": {"icon": "🖐️", "how": "Zeigt mit einer Hand eine Zahl", "act": "Zeig einfach irgendeine Zahl, 0 bis 5."},
	"hand": {"icon": "🙋", "how": "Hand hoch oder nicht", "act": "Heb die Hand, oder lass es. Du entscheidest."},
	"gesicht": {"icon": "🤪", "how": "Macht ein Gesicht", "act": "Mach einfach irgendein Gesicht."},
}

var _found := {}    # pid -> Schwindler found
var _slipped := {}  # pid -> times not caught as Schwindler
var _been := {}     # pid -> times Schwindler
var _last := ""
var _phase := ""
var _who: Control
var _suspects: Control
var _count: Label


func start(p_players: Array[String]) -> void:
	tint = Color("#1f2a5c")
	super(p_players)
	await intro("🥸", Games.info(id_()).title, Locale.t("Alle bekommen dieselbe geheime Aufgabe. Nur der Schwindler kennt sie nicht. Findet heraus, wer es ist!"), 8.0)
	var kinds := KINDS.keys()
	kinds.shuffle()
	for i in ROUNDS:
		if Room.count_online() < 2 and i > 0:
			break
		var began := clock
		var last := i == ROUNDS - 1 or clock + (clock / i if i > 0 else 0.0) * 2.0 > BUDGET_SEC
		header.text = Locale.t("Runde %d") % (i + 1)
		if last and i > 0:
			await finale()
		await _round(kinds[i % kinds.size()])
		print("[schwindler] round %d took %.0f s" % [i + 1, clock - began])
		if last:
			break
	finished.emit(points, end_lines())


## Everybody's chance is the same at first and smaller for those who had a turn,
## but never nought: "you were it already" must not prove anything.
func _pick(seated: Array) -> String:
	var here := seated.filter(func(p): return Room.p(p).get("online", false) and p != _last)
	if here.is_empty():
		here = seated.duplicate()
	var weights := here.map(func(p): return 1.0 / (1.0 + 2.0 * _been.get(p, 0)))
	var x: float = randf() * weights.reduce(func(a, b): return a + b, 0.0)
	for i in here.size():
		x -= weights[i]
		if x <= 0.0:
			return here[i]
	return here[-1]


func _round(kind: String) -> void:
	var seated: Array = players.filter(func(p): return not Room.p(p).is_empty())
	var fake := _pick(seated)
	_last = fake
	_been[fake] = _been.get(fake, 0) + 1
	var tasks := Deck.draw("res://games/schwindler/%s.json" % kind, TASKS)
	for i in tasks.size():
		await _task(kind, str(tasks[i]), seated, fake, i, tasks.size())
	if Room.p(fake).is_empty():  # went home in the middle of it
		await _gone()
		return
	await _reveal(tasks, seated, fake, await _vote(tasks, seated, fake))


# --- the task --------------------------------------------------------------

func _task(kind: String, task: String, seated: Array, fake: String, i: int, n: int) -> void:
	var k: Dictionary = KINDS[kind]
	_phase = "read"
	new_page()
	Sfx.music("music_think")
	Sfx.play("whoosh")
	put(UI.fit_label(Locale.t("Aufgabe %d von %d") % [i + 1, n], Vector2(1000, 60), 44, UI.HONEY), Vector2(460, 112))
	var c := UI.board(48)
	c.size = Vector2(1400, 270)
	c.add_child(UI.fit_label(Locale.t(k.how), Vector2(1280, 220), 112, UI.INK, 56))
	put(c, Vector2(260, 196), 0.15)
	put(UI.fit_label(Locale.t("Lies deine Aufgabe geheim auf dem Handy"), Vector2(1700, 70), 54), Vector2(110, 520), 0.5)
	_who = crowd(seated, 620)
	var secret := func(pid: String) -> String: return Locale.t("Du bist der Schwindler! %s") % Locale.t(k.act) if pid == fake else task
	await collect(seated, func(pid): return {
		"kind": "choice", "title": Locale.t("Geheime Aufgabe"), "prompt": secret.call(pid), "style": "big",
		"options": [{"id": "ok", "label": Locale.t("Verstanden")}]}, READ_SEC)
	await pause(0.7)

	_phase = "do"
	Sfx.stop_music()
	for pid in seated:
		show(pid, {"kind": "wait", "title": Locale.t("Gleich bei «Jetzt!»"), "text": secret.call(pid), "emoji": "🤫", "secret": true})
	new_page()
	put(UI.fit_label(Locale.t(k.how), Vector2(1700, 90), 64, UI.HONEY), Vector2(110, 130), 0.1)
	crowd(seated, 640)
	_count = UI.fit_label("", Vector2(1200, 340), 300)
	put(_count, Vector2(360, 240))
	for s in ["3", "2", "1"]:
		_count.text = s
		UI.bump(_count, 1.25)
		Sfx.play("count", 0.0, 1.0)
		await pause(0.95)
	UI.set_fit(_count, Locale.t("Jetzt!"), 300)
	_count.add_theme_color_override("font_color", UI.HONEY)
	UI.bump(_count, 1.3)
	Sfx.play("finale", -3.0)
	for pid in seated:
		Room.fx(pid, "vibrate", {"ms": 250})
		if world:
			world.cheer(pid)
	await pause(2.6)

	# Now the others learn what it was, and somebody has to look innocent.
	new_page()
	put(UI.fit_label(Locale.t("Das war die Aufgabe"), Vector2(1000, 60), 44, UI.HONEY), Vector2(460, 112))
	c = UI.board(48)
	c.size = Vector2(1640, 300)
	c.add_child(UI.fit_label(task, Vector2(1520, 260), 96, UI.INK, 48))
	put(c, Vector2(140, 192), 0.1)
	put(UI.fit_label(Locale.t("So bleiben! Wer passt nicht dazu?"), Vector2(1700, 80), 60), Vector2(110, 530), 0.6)
	crowd(seated, 640)
	Sfx.play("reveal")
	for pid in seated:
		show(pid, {"kind": "wait", "text": Locale.t("So bleiben!"), "sub": Locale.t("Lass dir nichts anmerken.") if pid == fake else Locale.t("Schau dich um: Wer passt nicht dazu?"), "emoji": "👀", "secret": true})
	bar.start(LOOK_SEC)
	await pause(LOOK_SEC)
	bar.stop()


func on_answer(pid: String, value: Variant) -> void:
	Sfx.play("submit", -4.0, randf_range(0.96, 1.06))
	if _phase == "read":
		_who.set_done(pid)
		var v: Dictionary = Room.p(pid).get("view", {})
		show(pid, {"kind": "wait", "title": Locale.t("Warte auf «Jetzt!»"), "text": str(v.get("prompt", "")), "emoji": "🤫", "secret": true})
	else:
		_who.set_done(pid)
		show(pid, {"kind": "wait", "title": Locale.t("Getippt"), "text": Room.name_of(str(value)), "sub": Locale.t("Mal sehen, ob das stimmt."), "emoji": Room.p(str(value)).get("avatar", "👀"), "secret": true})


func on_roster_changed() -> void:
	if _phase in ["read", "vote"] and is_instance_valid(_who):
		_who.refresh()


func _gone() -> void:
	new_page()
	hero("geschmolzen", 340, Vector2(790, 170), 0.1)
	put(UI.fit_label(Locale.t("Der Schwindler ist nach Hause gegangen!"), Vector2(1600, 200), 76), Vector2(160, 520), 0.2)
	wait_all(Locale.t("Der Schwindler ist weg!"), "💨")
	await pause(3.0)


# --- vote -----------------------------------------------------------------

func _vote(tasks: Array, seated: Array, _fake: String) -> Dictionary:
	_phase = "vote"
	new_page()
	Sfx.music("music_think")
	Sfx.play("reveal", -4.0)
	put(UI.fit_label(Locale.t("Wer ist der Schwindler?"), Vector2(1700, 150), 128), Vector2(110, 120), 0.1)
	put(UI.fit_label(Locale.t("Redet miteinander, dann tippt auf dem Handy"), Vector2(1700, 70), 54, UI.HONEY), Vector2(110, 280), 0.4)
	var small := UI.board(30)
	small.size = Vector2(1500, 170)
	small.add_child(UI.fit_label("\n".join(tasks), Vector2(1440, 150), 44, UI.INK, 32))
	put(small, Vector2(210, 400), 0.6)
	_who = crowd(seated, 640)
	return (await collect(seated, func(pid): return {
		"kind": "choice", "title": Locale.t("Wer ist der Schwindler?"), "prompt": Locale.t("Wer hat nur so getan?"), "style": "list" if seated.size() > 5 else "big",
		"options": _options(pid, seated)}, VOTE_SEC)).duplicate()


func _options(voter: String, seated: Array) -> Array:
	var out := []
	for pid in seated:
		if pid != voter and not Room.p(pid).is_empty():
			out.append({"id": pid, "label": Room.name_of(pid), "emoji": Room.p(pid).avatar, "color": "#" + Room.color_of(pid).to_html(false)})
	return out


func _reveal(_tasks: Array, seated: Array, fake: String, votes: Dictionary) -> void:
	_phase = "reveal"
	Sfx.stop_music()
	await pause(0.7)
	new_page()
	wait_all(Locale.t("Jetzt kommt es aus!"), "🥁")
	var line := UI.fit_label(Locale.t("Wer war der Schwindler?"), Vector2(1700, 200), 120)
	put(line, Vector2(110, 170), 0.1)
	_suspects = Suspects.new()
	_suspects.setup(seated, world)
	put(_suspects, Vector2(60, 560 if seated.size() > 4 else 650))
	await pause(1.2)
	var voters := votes.keys()
	voters.shuffle()
	for v in voters:
		_suspects.add_vote(votes[v], v)
		Sfx.play("pop", -3.0, randf_range(0.9, 1.15))
		await pause(0.25)
	await pause(0.4)
	Sfx.play("drumroll")
	await _suspects.spotlight([fake])
	_suspects.unmask([fake])
	Sfx.play("correct")

	var judges := voters.filter(func(v): return v != fake)
	var right := judges.filter(func(v): return votes[v] == fake)
	var prize := 0
	var result := ""
	if Room.p(fake).is_empty():
		result = Locale.t("%s ist nicht mehr da")
	elif right.is_empty():
		prize = 3
		result = Locale.t("%s hat euch alle reingelegt!")
	elif right.size() * 2 <= judges.size():
		prize = 2
		result = Locale.t("%s ist entwischt!")
	elif right.size() == judges.size():
		result = Locale.t("%s ist komplett aufgeflogen!")
	else:
		result = Locale.t("%s ist aufgeflogen!")
	UI.set_fit(line, result % Room.name_of(fake), 120, 60)
	line.add_theme_color_override("font_color", UI.HONEY)
	UI.bump(line, 1.06)
	for v in right:
		_score(v, 2 * factor)
		_found[v] = _found.get(v, 0) + 1
	if prize > 0:
		_score(fake, prize * factor)
		_slipped[fake] = _slipped.get(fake, 0) + 1
	for pid in players:
		if pid == fake:
			show(pid, {"kind": "result", "title": Locale.t("Du warst der Schwindler"), "text": Locale.t("Gut geschwindelt!") if prize > 0 else Locale.t("Erwischt!"), "points": prize * factor, "emoji": "😎" if prize > 0 else "🙈"})
		elif votes.has(pid):
			var ok := pid in right
			show(pid, {"kind": "result", "text": Locale.t("Richtig!") if ok else Locale.t("Leider nein"), "sub": "" if ok else Locale.t("Es war %s.") % Room.name_of(fake), "points": 2 * factor if ok else 0, "emoji": "🎯" if ok else "🙈"})
			Room.fx(pid, "sound", {"name": "correct" if ok else "wrong"})
		else:
			show(pid, {"kind": "result", "text": Locale.t("Es war %s") % Room.name_of(fake), "emoji": "👀"})
	await pause(4.6)


func _score(pid: String, n: int) -> void:
	points[pid] = points.get(pid, 0) + n
	_suspects.fly(pid, "+%d" % n)


func end_lines() -> Array:
	var out := []
	var nose := champion(_found, 2)
	if nose != "":
		out.append(title_for(nose, "🔍", "Lügendetektor", Locale.t("%s fand %d Schwindler") % [Room.name_of(nose), _found[nose]]))
	var fox := champion(_slipped)
	if fox != "":
		var line := Locale.t("%s kam einmal davon") % Room.name_of(fox) if _slipped[fox] == 1 else Locale.t("%s kam %d-mal davon") % [Room.name_of(fox), _slipped[fox]]
		out.append(title_for(fox, "🦊", "Schlaufuchs", line))
	return out
