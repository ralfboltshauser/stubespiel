extends "res://scenes/kit/prompt_game.gd"
## Höher oder tiefer: a known value, then a second item. Everybody picks more or
## less at the same time, and everybody plays every question to the end.
##
## Points: RIGHT for a right pick plus up to FAST for speed, falling evenly from
## FULL_SEC to SLOW_SEC. Knowing it slowly still scores as much as a quick coin toss.

const Rounds := preload("res://games/hoeher_tiefer/rounds.gd")
const Tokens := preload("res://games/hoeher_tiefer/tokens.gd")
const ROUNDS := 4
const QUESTIONS := 4
const RIGHT := 5
const FAST := 5
const FULL_SEC := 1.0  # the full bonus is for a lightning answer
const SLOW_SEC := 11.0  # from here on only RIGHT
const PICK_SEC := 20.0
const PANEL := Vector2(780, 350)
const LEFT_AT := Vector2(130, 320)
const RIGHT_AT := Vector2(1010, 320)
const HIGH := 240.0  # the panels ride on ice pillars: the larger value rises, the smaller sinks
const LOW := 416.0

var _tokens: Control  # the scoreboard, on screen for the whole game
var _right := {}
var _streak := {}  # pid -> right picks in a row
var _best_streak := {}
var _time := {}  # pid -> seconds spent on right picks


func start(p_players: Array[String]) -> void:
	tint = Color("#0f3a3c")
	toast_y = 26.0
	super(p_players)
	scores.queue_free()  # the tiles below are the scoreboard here
	await intro("📈", Games.info(id_()).title, Locale.t("Mehr oder weniger als vorher? Tippe auf dem Handy.\nJe schneller du richtig liegst, desto mehr Punkte!"), 8.0)
	_tokens = Tokens.new()
	_tokens.z_index = 5
	stage.add_child(_tokens)
	_tokens.sync(players, points)
	UI.pop_in(_tokens, 0.2)
	var rounds := Rounds.plan(ROUNDS, QUESTIONS + 1)
	var silent := 0
	for i in rounds.size():
		header.text = Locale.t("Runde %d von %d") % [i + 1, rounds.size()]
		if i == rounds.size() - 1 and i > 0:
			_tokens.clear()
			await finale()
		silent = 0 if await _round(rounds[i]) else silent + 1
		if silent >= 2:
			break
	finished.emit(points, end_lines())


func _round(g: Dictionary) -> bool:
	await _topic(g)
	new_page()
	var ask: String = g.question + (Locale.t("  (Stand %d)") % g.items[0].year if g.items[0].has("year") else "")
	put(UI.fit_label(g.emoji + "  " + ask, Vector2(1700, 84), 58), Vector2(110, 134), 0.1)
	var known := _panel(g, g.chain[0], true)
	put(known, LEFT_AT, 0.1)
	var answered := false
	for q in QUESTIONS:
		var next := _panel(g, g.chain[q + 1], false)
		put(next, RIGHT_AT, 0.25)
		var link := Link.new()
		put(link, Vector2(960, LEFT_AT.y + PANEL.y / 2.0), 0.45)
		Sfx.play("whoosh", -6.0)
		if await _question(g, q, known, next, link):
			answered = true
		elif q == 1 and not answered:
			return false  # nobody is playing: do not sit through the rest
		if q < QUESTIONS - 1:
			UI.pop_out(known)
			UI.pop_out(link)
			var t := next.create_tween()
			t.tween_property(next, "position:x", LEFT_AT.x, 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
			known = next
			known.compare(-1.0)
			await pause(0.6)
	return answered


func _topic(g: Dictionary) -> void:
	new_page()
	_tokens.clear()
	show_all({"kind": "wait", "title": header.text, "text": g.title, "sub": g.question, "emoji": g.emoji})
	put(UI.fit_label(g.emoji, Vector2(600, 280), 220), Vector2(660, 90), 0.1)
	put(UI.fit_label(g.title, Vector2(1700, 190), 150), Vector2(110, 380), 0.25)
	put(UI.fit_label(g.question, Vector2(1700, 90), 60, UI.HONEY), Vector2(110, 590), 0.45)
	Sfx.play("reveal")
	await pause(3.2)


## Returns whether anyone answered.
func _question(g: Dictionary, q: int, known: Control, next: Control, link: Control) -> bool:
	var a: Dictionary = g.chain[q]
	var b: Dictionary = g.chain[q + 1]
	var unit: String = " " + g.unit if g.unit != "" else ""
	var seated := players.duplicate()  # late guests join with the next question
	_tokens.sync(seated, points)
	_tokens.clear()
	Sfx.music("music_think")
	var picks: Dictionary = (await collect(seated, func(_pid): return {
		"kind": "choice", "title": Locale.t("%s · schnell sein lohnt sich!") % g.title,
		"prompt": Locale.t("%s: %s oder %s als bei «%s» (%s%s)?") % [b.name, g.up.to_lower(), g.down.to_lower(), a.name, Rounds.number(g, a), unit]
			if g.kind != "year" else Locale.t("«%s»: %s oder %s als %s?") % [b.name, g.up.to_lower(), g.down.to_lower(), Rounds.number(g, a)],
		"style": "big",
		"options": [{"id": "up", "label": g.up, "emoji": "⬆️", "color": "#46b37a"}, {"id": "down", "label": g.down, "emoji": "⬇️", "color": "#3f8de8"}]}, PICK_SEC)).duplicate()
	var took := _took.duplicate()
	Sfx.stop_music()
	await pause(0.5)
	_tokens.show_picks(picks)
	Sfx.play("pop")
	await pause(0.9)

	var truth := "up" if b.value > a.value else "down"
	Sfx.play("drumroll")
	next.reveal(g, a, b)
	await pause(1.75)
	link.answer(g.up if truth == "up" else g.down, truth == "up")
	var most := maxf(a.value, b.value)
	known.compare((a.value / most if g.kind != "year" else float(truth == "down")))
	next.compare((b.value / most if g.kind != "year" else float(truth == "up")))
	Sfx.play("correct")
	UI.bump(next, 1.04)

	seated = seated.filter(func(p): return p in players)  # somebody may have been removed
	for pid in seated:
		var right: bool = picks.get(pid, "") == truth
		if picks.has(pid):
			_tokens.set_verdict(pid, right)
		if not right:
			_tokens.set_streak(pid, 0)
		if right:
			_streak[pid] = _streak.get(pid, 0) + 1
			_best_streak[pid] = maxi(_best_streak.get(pid, 0), _streak[pid])
			var hot := streak_bonus(_streak[pid])
			var quick := worth(took[pid])
			var gain := (quick + hot) * factor
			points[pid] = points.get(pid, 0) + gain
			_right[pid] = _right.get(pid, 0) + 1
			_time[pid] = _time.get(pid, 0.0) + took[pid]
			_tokens.gain(pid, gain)
			_tokens.set_streak(pid, _streak[pid])
			show(pid, {"kind": "result", "text": Locale.t("Richtig in %.1f Sekunden!") % took[pid], "points": gain, "emoji": "⚡" if quick >= RIGHT + FAST - 1 else "🎯",
				"sub": Locale.t("🔥 %d in Folge: +%d Bonus") % [_streak[pid], hot * factor] if hot > 0 else (Locale.t("Noch einer, dann gibt es Serienbonus") if _streak[pid] == 1 else "")})
			Room.fx(pid, "sound", {"name": "correct"})
		else:
			_streak[pid] = 0
			Room.fx(pid, "sound", {"name": "wrong"})
			show(pid, {"kind": "wait", "text": Locale.t("Leider nein") if picks.has(pid) else Locale.t("Zu spät"), "sub": Locale.t("Gleich kommt die nächste Chance."), "emoji": "🙈"})
	await pause(1.2)
	_tokens.sync(players, points)  # the ranking moves
	await pause(1.9)
	return not picks.is_empty()


## Two in a row +1, three +2, from four on +3.
static func streak_bonus(n: int) -> int:
	return clampi(n - 1, 0, 3)


static func worth(sec: float) -> int:
	return RIGHT + roundi(FAST * clampf((SLOW_SEC - sec) / (SLOW_SEC - FULL_SEC), 0.0, 1.0))


func on_answer(pid: String, value: Variant) -> void:
	Sfx.play("submit", -4.0, randf_range(0.96, 1.06))
	_tokens.set_done(pid)
	show(pid, {"kind": "wait", "title": Locale.t("Getippt"), "text": Locale.t("Dein Tipp ist drin"), "sub": Locale.t("Schau auf den Fernseher."), "emoji": "⬆️" if value == "up" else "⬇️"})


func on_roster_changed() -> void:
	if is_instance_valid(_tokens):
		_tokens.refresh()


func _panel(g: Dictionary, item: Dictionary, known: bool) -> Control:
	var p := Panel_.new()
	p.world = world
	p.setup(g, item, known)
	return p


func end_lines() -> Array:
	var out := []
	var sharp := champion(_right, 2)
	if sharp != "":
		out.append(title_for(sharp, "🔮", "Kristallkugel", Locale.t("%s hatte %d richtige Tipps") % [Room.name_of(sharp), _right[sharp]]))
	var quick := ""
	for pid in _right:
		if _right[pid] >= 3 and (quick == "" or _time[pid] / _right[pid] < _time[quick] / _right[quick]):
			quick = pid
	if quick != "" and _right.size() > 1:
		out.append(title_for(quick, "⚡", "Blitzfinger", Locale.t("%s brauchte im Schnitt %.1f Sekunden") % [Room.name_of(quick), _time[quick] / _right[quick]]))
	var hot := champion(_best_streak, 3)
	if hot != "":
		out.append(title_for(hot, "🔥", "Feuerserie", Locale.t("%s lag %d-mal in Folge richtig") % [Room.name_of(hot), _best_streak[hot]]))
	return out


## One item: emoji, name, value with unit, or a question mark until reveal().
class Panel_ extends Control:
	var _value: Label
	var _unit: Label
	var _style: StyleBoxFlat
	var world: Control
	var _pillar: Node3D

	func setup(g: Dictionary, item: Dictionary, known: bool) -> void:
		size = PANEL
		custom_minimum_size = PANEL
		mouse_filter = MOUSE_FILTER_IGNORE
		var c := UI.board(44)
		_style = c.get_theme_stylebox("panel")
		c.size = PANEL
		add_child(c)
		var name_ := UI.fit_label(item.name, Vector2(700, 124), 70, UI.INK, 42)
		name_.position = Vector2(40, 20)
		add_child(name_)
		_value = UI.fit_label(Rounds.number(g, item) if known else "?", Vector2(700, 140), 140, UI.EMBER.darkened(0.16))
		_value.position = Vector2(40, 140)
		add_child(_value)
		_unit = UI.fit_label(g.unit, Vector2(700, 56), 42, UI.MIST)
		_unit.position = Vector2(40, 280)
		add_child(_unit)
		if g.unit == "":
			_value.position.y += 24

	## Rises or sinks with the value, so the difference can be seen and not only
	## read; -1 goes back to the middle.
	func compare(share: float) -> void:
		var y := LEFT_AT.y if share < 0.0 else lerpf(LOW, HIGH, share)
		create_tween().tween_property(self, "position:y", y, 0.5 if share < 0.0 else 0.9).set_trans(Tween.TRANS_CUBIC if share < 0.0 else Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	func _process(_d: float) -> void:
		if world == null:
			return
		if _pillar == null:
			_pillar = world.pillar(Color(0.35, 0.72, 0.95))
		var foot := position + Vector2(size.x / 2.0, 0)
		foot.y = 812.0
		var stage_: Transform2D = get_parent().get_global_transform()
		var k: float = modulate.a * get_parent().modulate.a
		world.set_pillar(_pillar, stage_ * foot, (stage_ * Vector2(0, lerpf(foot.y, position.y + size.y - 30.0, k))).y, 520.0)

	func _exit_tree() -> void:
		if _pillar and is_instance_valid(_pillar):
			_pillar.queue_free()
			_pillar = null

	func reveal(g: Dictionary, a: Dictionary, b: Dictionary) -> void:
		# Wavers around the known value first, so the direction stays open.
		var from: float = a.value
		var to: float = b.value
		var sway := 14.0 if g.kind == "year" else from * 0.16
		var side := 1.0 if randf() < 0.5 else -1.0
		var whole := from == roundf(from) and to == roundf(to)
		var put_value := func(v: float): _value.text = Rounds.number(g, {"value": roundf(v) if whole else v})
		var t := create_tween()
		t.tween_method(func(k: float): put_value.call(from + side * sway * sin(k * TAU)), 0.0, 1.0, 1.05)
		t.tween_method(put_value, from, to, 0.65).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		t.tween_callback(func(): _value.text = Rounds.number(g, b))
		_value.add_theme_font_size_override("font_size", 140 if Rounds.number(g, b).length() < 10 else 108)


## Round badge between the panels: "oder" first, the right answer afterwards.
class Link extends Control:
	var _text := ""
	var _up := true

	func answer(text: String, up: bool) -> void:
		_text = text
		_up = up
		queue_redraw()
		UI.bump(self, 1.25)

	func _draw() -> void:
		var r := 74.0
		draw_circle(Vector2(0, 5), r + 10, Color(0, 0, 0, 0.25), true, -1.0, true)
		draw_circle(Vector2.ZERO, r + 8, UI.SNOW, true, -1.0, true)
		draw_circle(Vector2.ZERO, r, UI.HONEY if _text == "" else (Color("#46b37a") if _up else Color("#3f8de8")), true, -1.0, true)
		if _text == "":
			Tokens.Tile.arrow(self, Vector2(-31, 0), 27.0, true, UI.INK)
			Tokens.Tile.arrow(self, Vector2(31, 0), 27.0, false, UI.INK)
		else:
			Tokens.Tile.arrow(self, Vector2.ZERO, 46.0, _up, UI.SNOW)
