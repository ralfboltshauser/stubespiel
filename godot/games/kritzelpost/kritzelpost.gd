extends "res://scenes/kit/prompt_game.gd"
## Kritzelpost: sentence -> drawing -> description -> drawing -> …
## Every player starts a letter and all letters travel at the same time, so
## everybody always has one in hand. Then the TV plays each one back.
##
## What a letter needs next depends only on its last entry: a text gets drawn, a
## drawing gets described. If somebody leaves or runs out of time the letter just
## skips that person, and the alternation still holds.
##
## Letters have an odd number of steps so they end with a text to compare with
## the first sentence. With 3 or 4 players they are short, so there are two mails.
## Points: 2 for every vote one of your moments gets at the end.

const IDEAS := "res://games/kritzelpost/ideas.json"
const Paper := preload("res://games/kritzelpost/paper.gd")
const Playback := preload("res://games/kritzelpost/playback.gd")
const Gallery := preload("res://games/kritzelpost/gallery.gd")
const VOTE_POINTS := 2
const SENTENCE_SEC := 90.0
const DRAW_SEC := 80.0
const DESCRIBE_SEC := 60.0
const GRACE_SEC := 4.0  # the phone sends an unfinished drawing at zero
const VOTE_SEC := 35.0
const MAX_STEPS := 5
const OWN := "own"
## Which letter seat i holds at each step: (i + shift) % seats. The jumps between
## shifts differ as far as possible, so your mail comes from different people.
const SHIFTS := {3: [0, 1, 2], 4: [0, 1, 3], 5: [0, 1, 3, 2, 4], 6: [0, 1, 5, 2, 4], 7: [0, 1, 3, 6, 4], 8: [0, 1, 3, 6, 2], 9: [0, 1, 3, 6, 2], 10: [0, 1, 3, 6, 2]}

var letters: Array = []  # {owner, entries: [{kind: "text"/"draw", by, text/strokes, laughs}]}
var _phase := ""
var _who: Control
var _ideas := {}     # pid -> [idea, …]
var _task := {}      # pid -> letter
var _playback: Control
var _votes_for := {}
var _laughs_for := {}


func start(p_players: Array[String]) -> void:
	tint = Color("#4a2318")
	super(p_players)
	scores.from_first_point = true  # points only come with the vote
	await intro("✏️", Games.info(id_()).title, Locale.t("Schreib einen Satz. Jemand zeichnet ihn.\nJemand beschreibt die Zeichnung. Und so weiter!"), 8.0)
	var mails := 2 if players.size() <= 4 else 1
	for m in mails:
		var seats := Room.online().filter(func(p): return p in players)
		if m > 0 and seats.size() < 3:
			break
		seats.shuffle()
		var mail := await _write_mail(seats, Locale.t("Post %d von %d") % [m + 1, mails] if mails > 1 else "")
		letters.append_array(mail)
	letters = letters.filter(func(l): return l.entries.size() > 1)
	if letters.is_empty():
		await _message("📭", Locale.t("Die Post ist leer geblieben"))
	else:
		await _show_letters()
		await _vote()
	finished.emit(points, end_lines())


# --- writing, drawing, describing -----------------------------------------

func _write_mail(seats: Array, name_: String) -> Array:
	var n := seats.size()
	var shifts: Array = SHIFTS.get(n, range(n))
	var steps := mini(MAX_STEPS, n - 1 + n % 2)
	var mail := []
	for pid in seats:
		mail.append({"owner": pid, "entries": []})
	Sfx.music("music_think")
	var idle := 0
	for s in steps:
		header.text = ("%s  ·  " % name_ if name_ != "" else "") + Locale.t("Schritt %d von %d") % [s + 1, steps]
		_task = {}
		for i in n:
			if not Room.p(seats[i]).is_empty():
				_task[seats[i]] = mail[(i + shifts[s]) % n]
		var got := await _step(s, steps, _task.keys())
		idle = idle + 1 if got == 0 else 0
		if idle >= 2:
			break
	Sfx.stop_music()
	return mail


## One round of everybody working. Returns how many handed something in.
func _step(s: int, steps: int, seats: Array) -> int:
	new_page()
	Sfx.play("whoosh")
	var draws := 0
	for pid in seats:
		draws += 1 if _next_kind(_task[pid]) == "draw" else 0
	var big := Locale.t("Schreib einen lustigen Satz")
	var small := Locale.t("Auf dem Handy gibt es auch fertige Ideen")
	var emoji := "✍️"
	if s > 0 and draws * 2 >= seats.size():
		big = Locale.t("Zeichne, was auf dem Handy steht")
		small = Locale.t("Schön muss es nicht sein. Aber bitte keine Buchstaben!")
		emoji = "🎨"
	elif s > 0:
		big = Locale.t("Was ist auf der Zeichnung?")
		small = Locale.t("Beschreib in einem Satz, was du auf dem Handy siehst")
		emoji = "🧐"
	var c := UI.board(48)
	c.size = Vector2(1560, 250)
	c.add_child(UI.fit_label("%s  %s" % [big, emoji], Vector2(1460, 210), 100, UI.INK, 56))
	put(c, Vector2(180, 130), 0.1)
	put(UI.fit_label(small, Vector2(1700, 80), 52, UI.HONEY), Vector2(110, 406), 0.4)
	var trail := Trail.new()
	trail.steps = steps
	trail.now = s
	put(trail, Vector2(960, 552))
	_who = crowd(seats, 630)
	if s == 0:
		_phase = "sentence"
		var ideas := Deck.draw(IDEAS, seats.size() * 3)
		for i in seats.size():
			_ideas[seats[i]] = ideas.slice(i * 3, i * 3 + 3)
	else:
		_phase = "work"
	var sec := SENTENCE_SEC if s == 0 else (DRAW_SEC + GRACE_SEC if draws > 0 else DESCRIBE_SEC)
	var got: Dictionary = (await collect(seats, _work_view, sec, GRACE_SEC if draws > 0 else 0.0)).duplicate()
	_phase = ""
	for pid in seats:
		var letter: Dictionary = _task[pid]
		if got.has(pid):
			letter.entries.append(got[pid])
		elif s == 0:  # no sentence: the letter starts with an idea instead
			letter.entries.append({"kind": "text", "by": "", "text": _ideas[pid][0], "laughs": {}})
			show(pid, {"kind": "wait", "text": Locale.t("Wir haben dir einen Satz ausgeliehen"), "sub": _ideas[pid][0], "emoji": "💡"})
		else:
			show(pid, {"kind": "wait", "text": Locale.t("Die Zeit ist um"), "sub": Locale.t("Der Brief reist ohne dich weiter."), "emoji": "📮"})
	await pause(0.9)
	return got.size()


func _next_kind(letter: Dictionary) -> String:
	return "text" if letter.entries.is_empty() or letter.entries[-1].kind == "draw" else "draw"


func _work_view(pid: String) -> Dictionary:
	if _phase == "sentence":
		var options := [{"id": OWN, "label": Locale.t("Eigenen Satz schreiben"), "emoji": "✏️", "color": "#e8553f"}]
		for i in 3:
			options.append({"id": str(i), "label": _ideas[pid][i], "emoji": "💡"})
		return {"kind": "choice", "title": Locale.t("Dein Brief"), "prompt": Locale.t("Was soll jemand zeichnen?"), "style": "list", "options": options}
	var letter: Dictionary = _task[pid]
	if _next_kind(letter) == "draw":
		return {"kind": "draw", "title": Locale.t("Zeichne das"), "prompt": letter.entries[-1].text, "seconds": int(DRAW_SEC)}
	return {"kind": "text", "title": Locale.t("Was siehst du?"), "prompt": Locale.t("Beschreib die Zeichnung in einem Satz"), "placeholder": Locale.t("Ich sehe …"),
		"max": 60, "button": Locale.t("Abschicken"), "drawing": {"strokes": letter.entries[-1].strokes}}


func on_input(pid: String, value: Variant, view: Dictionary) -> void:
	if _phase == "watch":
		_playback_laugh(pid, view)
		return
	if _phase == "vote":
		super(pid, value, view)
		return
	if not _collecting or pid not in _asked or _got.has(pid) or view.get("v") != _views.get(pid):
		return
	var entry := {"kind": "text", "by": pid, "laughs": {}}
	match view.kind:
		"choice":
			if str(value) == OWN:
				_views[pid] = show(pid, {"kind": "text", "title": Locale.t("Dein Brief"), "prompt": Locale.t("Schreib einen Satz, den jemand zeichnen kann"), "placeholder": Locale.t("Zum Beispiel: %s") % _ideas[pid][0], "max": 60, "button": Locale.t("Abschicken")})
				return
			var i := int(str(value)) if str(value).is_valid_int() else 0
			entry["text"] = _ideas[pid][clampi(i, 0, 2)]
		"text":
			entry["text"] = " ".join(str(value).strip_edges().replace("\n", " ").split(" ", false)).left(60)
			entry.text = entry.text.left(1).to_upper() + entry.text.substr(1)
			if entry.text == "":
				_views[pid] = show(pid, view)
				return
		"draw":
			entry["kind"] = "draw"
			entry["strokes"] = Paper.clean(value)
			if entry.strokes.is_empty():
				if bar.left > GRACE_SEC + 2.0:  # sent an empty sheet: there is still time
					_views[pid] = show(pid, view.merged({"seconds": int(bar.left - GRACE_SEC)}, true))
				return
		_:
			return
	_got[pid] = entry
	_who.set_done(pid)
	Sfx.play("submit", -4.0, randf_range(0.96, 1.06))
	show(pid, {"kind": "wait", "title": Locale.t("Abgeschickt"), "text": Locale.t("Dein Brief ist unterwegs"), "sub": Locale.t("Gleich bekommst du neue Post."), "emoji": "📮"})
	_check()


func on_answer(_pid: String, _value: Variant) -> void:  # vote
	Sfx.play("submit", -4.0, randf_range(0.96, 1.06))
	_who.set_done(_pid)
	show(_pid, {"kind": "wait", "text": Locale.t("Deine Stimme zählt"), "sub": Locale.t("Schau auf den Fernseher."), "emoji": "💛"})


func on_roster_changed() -> void:
	if is_instance_valid(_who) and _who.has_method("refresh"):
		_who.refresh()


# --- playback --------------------------------------------------------------

func _show_letters() -> void:
	header.text = ""
	show_all({"kind": "wait", "text": Locale.t("Die Post ist da!"), "sub": Locale.t("Schau auf den Fernseher."), "emoji": "📬"})
	Sfx.play("fanfare")
	await _message("📬", Locale.t("Die Post ist da!"), 3.0)
	letters.shuffle()
	for i in letters.size():
		header.text = Locale.t("Brief %d von %d") % [i + 1, letters.size()]
		new_page()
		_playback = Playback.new()
		put(_playback, Vector2.ZERO)
		_phase = "watch"
		for pid in players:
			_laugh_button(pid)
		await _playback.play(letters[i])
	_phase = ""


func _laugh_button(pid: String) -> void:
	show(pid, {"kind": "choice", "title": Locale.t("Schau auf den Fernseher"), "prompt": Locale.t("Lustig? Dann drück!"), "style": "big", "options": [{"id": "haha", "label": Locale.t("Haha!"), "emoji": "😂", "color": "#f2b632"}]})


## The button may be pressed as often as you like; the top moments for the vote
## count each person once per moment.
func _playback_laugh(pid: String, view: Dictionary) -> void:
	if view.get("kind") != "choice" or not is_instance_valid(_playback):
		return
	_playback.laugh(pid)
	_laugh_button(pid)


# --- vote --------------------------------------------------------------------

## Drawings and descriptions as {letter, entry, before}; most laughs first, at
## most two per person, so there is always somebody else to vote for.
func moments(limit := 6) -> Array:
	var all := []
	for l in letters:
		for i in range(1, l.entries.size()):
			all.append({"entry": l.entries[i], "before": l.entries[i - 1], "rank": l.entries[i].laughs.size() + randf()})
	all.sort_custom(func(a, b): return a.rank > b.rank)
	var per := {}
	var out := []
	for m in all:
		var by: String = m.entry.by
		if per.get(by, 0) < 2 and out.size() < limit and not Room.p(by).is_empty():
			per[by] = per.get(by, 0) + 1
			out.append(m)
	return out


func _vote() -> void:
	var picks := moments()
	if picks.size() < 2:
		return
	header.text = Locale.t("Der schönste Moment")
	new_page()
	Sfx.play("reveal")
	Sfx.music("music_think")
	var g := Gallery.new()
	g.setup(picks)
	put(g, Vector2.ZERO)
	_who = Gallery.Strip.new()
	_who.pids = players.duplicate()
	put(_who, Vector2(960, 1024))
	_phase = "vote"
	var voters := players.filter(func(p): return picks.any(func(m): return m.entry.by != p))
	var votes: Dictionary = (await collect(voters, func(pid): return {
		"kind": "choice", "title": Locale.t("Der schönste Moment"), "prompt": Locale.t("Was war am lustigsten?"), "style": "list", "options": _vote_options(pid, picks)}, VOTE_SEC)).duplicate()
	_phase = ""
	Sfx.stop_music()
	await pause(0.7)
	if votes.is_empty():
		return
	show_all({"kind": "wait", "text": Locale.t("Schau auf den Fernseher"), "sub": Locale.t("Wer hat gewonnen?"), "emoji": "🥁"})
	UI.pop_out(_who)
	Sfx.play("drumroll")
	await pause(1.4)
	var count := []
	count.resize(picks.size())
	count.fill(0)
	for pid in votes:
		var i := int(votes[pid])
		count[i] += 1
		g.add_vote(i, pid)
		Sfx.play("pop", -3.0, randf_range(0.9, 1.15))
		await pause(0.35)
	await pause(0.5)
	var most: int = count.max()
	for i in picks.size():
		var by: String = picks[i].entry.by
		if count[i] > 0:
			points[by] = points.get(by, 0) + count[i] * VOTE_POINTS
			_votes_for[by] = _votes_for.get(by, 0) + count[i]
	g.crown(range(picks.size()).filter(func(i): return count[i] == most))
	Sfx.play("fanfare")
	UI.confetti(stage)
	for pid in players:
		var n: int = _votes_for.get(pid, 0)
		show(pid, {"kind": "result", "text": Locale.t("1 Stimme für dich!") if n == 1 else Locale.t("%d Stimmen für dich!") % n, "points": n * VOTE_POINTS, "emoji": "💛"} if n > 0
			else {"kind": "wait", "text": Locale.t("Schön gekritzelt!"), "sub": Locale.t("Applaus für die ganze Post."), "emoji": "👏"})
	await pause(6.5)


func _vote_options(pid: String, picks: Array) -> Array:
	var out := []
	for i in picks.size():
		var e: Dictionary = picks[i].entry
		if e.by != pid:
			var what: String = Locale.t("«%s»") % e.text if e.kind == "text" else Locale.t("Bild von %s: %s") % [Room.name_of(e.by), picks[i].before.text]
			out.append({"id": str(i), "label": "%d  %s" % [i + 1, what]})
	return out


func _message(emoji: String, text: String, sec := 3.0) -> void:
	new_page()
	if emoji == "📬":
		cover(Rect2(720, 120, 480, 549), 0.1)
	else:
		hero("geschmolzen", 420, Vector2(750, 200), 0.1)
	put(UI.fit_label(text, Vector2(1700, 180), 130), Vector2(110, 730), 0.25)
	await pause(sec)


func end_lines() -> Array:
	var out := []
	var star := champion(_votes_for, 1)
	if star != "":
		out.append(title_for(star, "💛", "Lieblingsmoment", Locale.t("%s bekam die meisten Stimmen") % Room.name_of(star)))
	var laughs := {}
	for l in letters:
		for e in l.entries:
			if e.by != "" and not Room.p(e.by).is_empty():
				laughs[e.by] = laughs.get(e.by, 0) + e.laughs.size()
	var funny := champion(laughs, 2)
	if funny != "":
		out.append(title_for(funny, "😂", "Lachgarant", Locale.t("Über die Post von %s wurde am meisten gelacht") % Room.name_of(funny)))
	return out


## Pencil, brush, eye: where the letters are on their way.
class Trail extends Control:
	var steps := 5
	var now := 0

	func _draw() -> void:
		var gap := 150.0
		var x0 := -(steps - 1) * gap / 2.0
		draw_line(Vector2(x0, 0), Vector2(-x0, 0), Color(UI.SNOW, 0.3), 6.0, true)
		draw_line(Vector2(x0, 0), Vector2(x0 + now * gap, 0), UI.HONEY, 6.0, true)
		for i in steps:
			var at := Vector2(x0 + i * gap, 0)
			var r := 54.0 if i == now else 42.0
			draw_circle(at, r, UI.HONEY if i <= now else UI.NIGHT.lightened(0.16), true, -1.0, true)
			UI.draw_emoji(self, "✍️" if i == 0 else ("🎨" if i % 2 == 1 else "🧐"), at, r * 1.2)
