extends Game
## Base for "everybody answers on the phone" games: one screen area that is
## swapped page by page, a time bar, and collect() which survives players
## leaving, never answering, coming back or joining late.

signal _collected

const Deck := preload("res://scenes/kit/deck.gd")
const LiveScores := preload("res://scenes/kit/live_scores.gd")
const Answers := preload("res://scenes/kit/answers.gd")
const Crowd := preload("res://scenes/kit/crowd.gd")
const Picture := preload("res://scenes/kit/picture.gd")

var points := {}
var stage: Control
var page: Control
var bar: Control
var header: Label
var scores: Control  # running score at the top
var tint := UI.NIGHT  # set before super.start(): every game has its own evening sky
var factor := 1  # 2 in the finale
var toast_y := 88.0
var clock := 0.0  # seconds played

var _asked: Array = []
var _since := 0.0
var _pace := 1.0
var _got := {}
var _views := {}
var _took := {}  # pid -> seconds until the answer came
var _collecting := false
var _known := {}  # points as last seen
var _leader := ""
var _missed := {}  # pid -> questions in a row without an answer


func start(p_players: Array[String]) -> void:
	super(p_players)
	for pid in players:
		points[pid] = 0
	var ui := Control.new()
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ui)
	if world:
		_live_set(ui)
	else:
		ui.add_child(UI.backdrop(tint))
	stage = UI.stage(ui)
	header = UI.label("", 38, UI.HONEY)
	header.position = Vector2(64, 36)
	stage.add_child(header)
	bar = UI.countdown(360)
	bar.position = Vector2(1496, 24)
	bar.expired.connect(func(): if _collecting: _collected.emit())
	stage.add_child(bar)
	scores = LiveScores.new()
	scores.game = self
	scores.position = Vector2(1470, 18)
	stage.add_child(scores)
	page = Control.new()
	stage.add_child(page)


## The village on the lake as a stage: every game has its own light and view.
func _live_set(ui: Control) -> void:
	world.borrow(id_())
	var pic := TextureRect.new()
	pic.texture = world.picture()
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(pic)
	pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for q: Array in [[0.0, 0.52, 0.74, 0.0], [0.74, 1.0, 0.0, 0.66]]:
		var g := GradientTexture2D.new()
		g.fill_to = Vector2(0, 1)
		g.gradient = Gradient.new()
		g.gradient.colors = PackedColorArray([Color(tint.darkened(0.72), q[2]), Color(tint.darkened(0.72), q[3])])
		var t := TextureRect.new()
		t.texture = g
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t.anchor_right = 1.0
		t.anchor_top = q[0]
		t.anchor_bottom = q[1]
		ui.add_child(t)


## "bluff", "kritzelpost" …
func id_() -> String:
	return get_script().resource_path.get_base_dir().get_file()


func _exit_tree() -> void:
	if world and is_instance_valid(world):
		world.give_back()


## Everybody who is asked now, on the page: snowmen on the ice whose name lights
## up when they have answered (flat tiles without a screen).
func crowd(pids: Array, top: float, delay := 0.4) -> Control:
	if world == null:
		return put(UI.roster(pids), Vector2(60, 700 if pids.size() > 4 else 760), delay)
	var c := Crowd.new()
	c.setup(world, pids, top)
	return put(c, Vector2.ZERO, delay)


## A large snowman face in place of an emoji.
func hero(face: String, side: float, at: Vector2, delay := 0.0) -> Control:
	var t := TextureRect.new()
	t.texture = UI.face(face)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.size = Vector2.ONE * side
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return put(t, at, delay)


## The picture of this game from the menu.
func cover(box: Rect2, delay := 0.0) -> Control:
	var p := Picture.new()
	p.texture = load("res://assets/covers/%s.jpg" % id_())
	p.size = box.size
	return put(p, box.position, delay)


func _process(dt: float) -> void:
	clock += dt
	if points == _known:
		return
	_known = points.duplicate()
	Room.send_standing(points, players)
	var order := LiveScores.ranked(players, points)
	if order.size() < 2 or points.get(order[0], 0) == points.get(order[1], 0) or order[0] == _leader:
		return
	var first := _leader == ""
	_leader = order[0]
	_toast_lead(_leader, first)


## Slides in under the scores and leaves by itself.
func _toast_lead(pid: String, first: bool) -> void:
	await pause(1.1)
	if pid != _leader:
		return
	var text := (Locale.t("%s geht in Führung") if first else Locale.t("%s übernimmt die Führung!")) % Room.name_of(pid)
	var c := UI.card(UI.HONEY, 36, 0)
	var l := UI.label("👑  " + text, 40, UI.INK)
	var w := UI.font().get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x + 72.0
	c.size = Vector2(w, 70)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	c.add_child(l)
	c.position = Vector2(960.0 - w / 2.0, toast_y)
	c.z_index = 60
	stage.add_child(c)
	UI.pop_in(c)
	Sfx.play("lead", -7.0)
	Room.fx(_leader, "vibrate", {"ms": 120})
	UI.pop_out(c, 2.0)


## Before the last round: from here on everything counts double.
func finale() -> void:
	factor = 2
	header.text = Locale.t("Finale · alles doppelt")
	new_page()
	show_all({"kind": "wait", "text": Locale.t("Finale!"), "sub": Locale.t("Jetzt zählt alles doppelt."), "emoji": "🔥"})
	hero("r_feuer", 400, Vector2(760, 60))
	put(UI.fit_label(Locale.t("Finale!"), Vector2(1700, 230), 200), Vector2(110, 440), 0.15)
	put(UI.fit_label(Locale.t("Jetzt zählt alles doppelt"), Vector2(1700, 100), 72, UI.HONEY), Vector2(110, 670), 0.6)
	Sfx.play("finale")
	await pause(3.0)


## Waits without leaving a dangling coroutine when the game is freed.
func pause(sec: float) -> Signal:
	var t := create_tween()
	t.tween_interval(sec)
	return t.finished


## Fades the old page out and returns a fresh one.
func new_page() -> Control:
	UI.pop_out(page)
	page = Control.new()
	page.size = UI.SIZE
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(page)
	return page


func put(node: Control, at: Vector2, delay := -1.0) -> Control:
	node.position = at
	page.add_child(node)
	if delay >= 0.0:
		UI.pop_in(node, delay)
	return node


## Title card with the one rule of the game.
func intro(emoji: String, title: String, rule: String, sec := 7.0) -> void:
	show_all({"kind": "wait", "title": title, "text": rule, "emoji": emoji})
	new_page()
	cover(Rect2(150, 150, 525, 600), 0.1)
	put(UI.fit_label(title, Vector2(1060, 190), 150), Vector2(735, 140), 0.25)
	var c := UI.board(40)
	c.size = Vector2(1040, 380)
	c.add_child(UI.fit_label(rule, Vector2(940, 330), 60, UI.INK))
	put(c, Vector2(745, 370), 0.7)
	if world:
		var all := Crowd.new()
		all.setup(world, players, 830, 1040.0, false)
		put(all, Vector2.ZERO)
	Sfx.play("reveal")
	await pause(sec * (1.5 if Room.extra_time else 1.0))


## Ask everyone in pids and wait until all who are online have answered or the
## time is up. Somebody who ignored two questions in a row (phone in the pocket)
## may still answer, but the others no longer wait for them. view_of(pid) builds the phone view. Returns pid -> value.
func collect(pids: Array, view_of: Callable, sec: float, grace := 0.0) -> Dictionary:
	_asked = pids.duplicate()
	_got = {}
	_took = {}
	_views = {}
	_since = clock
	_collecting = true
	_pace = 1.5 if Room.extra_time else 1.0
	for pid in _asked:
		var view: Dictionary = view_of.call(pid)
		if view.kind == "draw":
			view.seconds = roundi(view.seconds * _pace)
		_views[pid] = show(pid, view)
	# Keep transport grace and audio capture lengths fixed.
	sec = (sec - grace) * _pace + grace
	bar.start(sec if Room.count_online() > 0 else minf(sec, 20.0))
	_check.call_deferred()
	await _collected
	_collecting = false
	bar.stop()
	for pid in _asked:
		if not _got.has(pid):
			_missed[pid] = _missed.get(pid, 0) + 1
	return _got


func on_input(pid: String, value: Variant, view: Dictionary) -> void:
	if not _collecting or pid not in _asked or _got.has(pid) or view.get("v") != _views.get(pid):
		return
	var v = null
	if view.kind == "text":
		v = " ".join(str(value).strip_edges().replace("\n", " ").split(" ", false)).left(60)
		if v == "":
			v = null
	else:
		for o in view.get("options", []):
			if o.id == str(value):
				v = o.id
	if v == null:  # nothing usable: give the same question again
		_views[pid] = show(pid, view)
		return
	_got[pid] = v
	_took[pid] = (clock - _since) / _pace
	_missed[pid] = 0
	on_answer(pid, v)
	_check()


## Override: react on the TV and put the phone on a waiting screen.
func on_answer(_pid: String, _value: Variant) -> void:
	pass


func _check() -> void:
	if not _collecting:
		return
	var anyone := _asked.is_empty()
	for pid in _asked:
		if Room.p(pid).get("online", false) and _missed.get(pid, 0) < 2:
			anyone = true
			if not _got.has(pid):
				return
	if anyone:  # with every phone gone, wait for the time to run out instead
		_collected.emit()


func on_player_joined(pid: String) -> void:
	_missed[pid] = 0
	if pid in players:  # Room already sent the phone its last screen again
		on_roster_changed()
		return
	players.append(pid)
	points[pid] = 0
	show(pid, {"kind": "wait", "text": Locale.t("Schön, bist du da!"), "sub": Locale.t("In der nächsten Runde spielst du mit."), "emoji": "👋"})


func on_player_left(pid: String) -> void:
	if Room.p(pid).is_empty():  # removed for good
		players.erase(pid)
	on_roster_changed()
	_check()


## Override: a phone went offline or came back.
func on_roster_changed() -> void:
	pass


func abort() -> void:
	var any: bool = points.values().any(func(n): return n > 0)
	finished.emit(points if any else {}, end_lines() if any else [])


## Override: short lines for the scoreboard.
func end_lines() -> Array:
	return []


## The one player with the highest count, or "" when tied or below `least`.
func champion(counts: Dictionary, least := 1) -> String:
	var best := ""
	var tie := false
	for pid in counts:
		if best == "" or counts[pid] > counts[best]:
			best = pid
			tie = false
		elif counts[pid] == counts[best]:
			tie = true
	return best if best != "" and not tie and counts[best] >= least else ""
