extends Control
## After a game: everybody stands on the lake and is lifted by an ice pillar, the
## higher the more points. Then the pillars move to the totals of the evening.
## Emits `settled` when the animation is over and `closed` when it is time for the
## lobby (close(), or by itself).

signal settled
signal closed

const World := preload("res://scenes/lobby_world.gd")
const HOLD_SEC := 25.0
const LOW := 0.22   # pillar of somebody without points, metres
const HIGH := 1.3

var world: World = null  # null when headless
var _tags := {}   # pid -> Tag
var _open := true
var _foot: Label


## `before` is the evening total of each player before this game.
func run(title: String, points: Dictionary, lines: Array, before: Dictionary) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shades(self)
	var pids: Array = Room.order.duplicate()
	if pids.is_empty():
		closed.emit.call_deferred()
		return
	var got := func(p): return int(points.get(p, 0))
	var had := func(p): return int(before.get(p, 0))
	var first_game := pids.all(func(p): return had.call(p) == 0)
	var best: int = pids.map(got).max()
	var winners := pids.filter(func(p): return got.call(p) == best and best > 0)
	if world:
		world.podium(pids)  # in seat order, so everybody finds themselves at once
	_tags = add_tags(self, pids)
	var stage := UI.stage(self)
	var sub := UI.fit_label(Locale.t("Punkte für «%s»") % title, Vector2(1780, 54), 44, UI.HONEY)
	sub.position = Vector2(70, 34)
	stage.add_child(sub)
	UI.pop_in(sub, 0.2)

	# all pillars rise together; the best one simply keeps going
	await _pause(0.9)
	Sfx.play("drumroll", -3.0)
	for p in pids:
		_lift(p, got.call(p), best, 2.3)
		_tags[p].count(0, got.call(p), "+%d", 0.5 + 1.8 * got.call(p) / maxf(best, 1.0))
	await _pause(2.6)
	var head := UI.fit_label(_headline(winners, pids.size()), Vector2(1780, 100), 92, UI.SNOW)
	shadow(head)
	head.position = Vector2(70, 84)
	stage.add_child(head)
	UI.pop_in(head)
	for p in winners:
		_tags[p].crown = true
	Sfx.play("fanfare", -2.0)
	if world:
		world.cheer_for(winners)
	if best > 0:
		UI.confetti(stage)
	_show_lines(stage, lines)
	await _pause(3.2)

	if not first_game:
		Sfx.play("whoosh")
		sub.text = Locale.t("Der ganze Abend")
		UI.bump(sub, 1.06)
		var after := func(p): return had.call(p) + got.call(p)
		var top: int = pids.map(after).max()
		for p in pids:
			_tags[p].crown = false
			_lift(p, after.call(p), top, 1.1)
			_tags[p].count(had.call(p), after.call(p), "%d", 1.0)
		await _pause(1.2)
		for p in pids:
			_tags[p].crown = after.call(p) == top and top > 0
			if world and _tags[p].crown:
				world.hop(p)
		var by := pids.duplicate()
		by.sort_custom(func(a, b): return after.call(a) > after.call(b))
		UI.set_fit(head, _lead_line(by, after), 92)
		UI.bump(head, 1.04)
		Sfx.play("submit", 0.0)
		await _pause(0.9)
	_foot = UI.label("", 34, UI.SNOW, false)
	_foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_foot.position = Vector2(0, 1024)
	_foot.size = Vector2(1920, 48)
	stage.add_child(_foot)
	UI.pop_in(_foot)
	settled.emit()
	await _pause(HOLD_SEC)
	close()


func set_chef(pid: String) -> void:
	_foot.text = Locale.t("Weiter am Handy von %s") % Room.name_of(pid) if pid != "" else ""


func _process(_d: float) -> void:
	follow(world, _tags)


func _lift(pid: String, n: int, best: int, sec: float) -> void:
	if world:
		var part := n / maxf(best, 1.0)
		world.raise(pid, lerpf(LOW, HIGH, part), 0.5 + (sec - 0.5) * part)


# --- shared with the ceremony ------------------------------------------------

## Darker sky and ice, so the writing reads.
static func shades(on: Control) -> void:
	for q: Array in [[0.0, 0.34, 0.72, 0.0], [0.60, 1.0, 0.0, 0.94]]:
		var g := GradientTexture2D.new()
		g.fill_to = Vector2(0, 1)
		g.gradient = Gradient.new()
		g.gradient.colors = PackedColorArray([Color(0.03, 0.05, 0.14, q[2]), Color(0.03, 0.05, 0.14, q[3])])
		var t := TextureRect.new()
		t.texture = g
		t.mouse_filter = MOUSE_FILTER_IGNORE
		t.anchor_right = 1.0
		t.anchor_top = q[0]
		t.anchor_bottom = q[1]
		on.add_child(t)


static func shadow(l: Label) -> void:
	l.add_theme_color_override("font_shadow_color", Color(0.02, 0.05, 0.12, 0.6))
	l.add_theme_constant_override("shadow_offset_y", 5)
	l.add_theme_constant_override("shadow_outline_size", 22)


static func add_tags(on: Control, pids: Array) -> Dictionary:
	var out := {}
	for i in pids.size():
		var t := Tag.new()
		t.pid = pids[i]
		t.room_ = 1840.0 / pids.size() * (1.0 if pids.size() <= 5 else 1.9)
		t.low = pids.size() > 5 and i % 2 == 1
		t.position = Vector2(60 + i * 180, 700)
		on.add_child(t)
		out[pids[i]] = t
	return out


static func follow(w: World, tags: Dictionary) -> void:
	if w == null:
		return
	var xs := tags.keys().map(func(p): return w.pod_foot(p).x)
	xs.sort()
	var near := 420.0
	for i in range(1, xs.size()):
		near = minf(near, xs[i] - xs[i - 1])
	for pid in tags:
		var t: Tag = tags[pid]
		t.room_ = near * (1.9 if tags.size() > 5 else 1.0)
		t.position = w.pod_foot(pid)
		t.head = w.pod_head(pid) - t.position
		t.queue_redraw()


## Name at the foot of the pillar, points and crown over the hat.
class Tag extends Control:
	var pid := ""
	var room_ := 400.0
	var low := false      # second row of names
	var head := Vector2(0, -300)
	var crown := false:
		set(v):
			if v and not crown:
				_pop = 0.0
				create_tween().tween_property(self, "_pop", 1.0, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			crown = v
	var _pop := 1.0
	var _text := ""

	func _ready() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE

	func count(from: int, to: int, form: String, sec: float) -> void:
		create_tween().tween_method(func(v: float): _text = form % roundi(v), float(from), float(to), sec)

	func _draw() -> void:
		var f := UI.font()
		var c := Room.color_of(pid).darkened(0.1)
		var name_ := Room.name_of(pid)
		var most := maxf(minf(room_ - 14.0, 420.0) - 92.0, 60.0)
		var s := 40
		while s > 32 and f.get_string_size(name_, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x > most:
			s -= 2
		var w := minf(f.get_string_size(name_, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x, most)
		var box := Rect2(-(w + 92.0) / 2.0, 82.0 if low else 10.0, w + 92.0, 64.0)
		if low:
			draw_line(Vector2(0, 14), Vector2(0, 84), Color(c, 0.9), 5.0, true)
		draw_style_box(UI.box(c, 32), box)
		draw_circle(box.position + Vector2(34, 32), 37, UI.SNOW, true, -1.0, true)
		draw_circle(box.position + Vector2(34, 32), 33, c, true, -1.0, true)
		UI.draw_emoji(self, str(Room.p(pid).get("avatar", "🙂")), box.position + Vector2(34, 32), 41)
		draw_string(f, box.position + Vector2(78, 32 + s * 0.35), name_, HORIZONTAL_ALIGNMENT_LEFT, w + 4.0, s, UI.on(c))
		var y := head.y
		if crown:
			UI.draw_emoji(self, "👑", Vector2(head.x, y - 22.0), 66.0 * maxf(_pop, 0.05))
			y -= 62.0
		if _text != "":
			var big := 76 if crown else 60
			var tw := f.get_string_size(_text, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x
			var at := Vector2(head.x - tw / 2.0, y - 14.0)
			draw_string_outline(f, at, _text, HORIZONTAL_ALIGNMENT_LEFT, -1, big, 18, Color(UI.NIGHT, 0.85))
			draw_string(f, at, _text, HORIZONTAL_ALIGNMENT_LEFT, -1, big, UI.HONEY if crown else UI.SNOW)


func close() -> void:
	if _open:
		_open = false
		closed.emit()


func _pause(sec: float) -> Signal:
	var t := create_tween()
	t.tween_interval(sec)
	return t.finished


func _rank(pids: Array, value: Callable, pid: String) -> int:
	var n := 1
	for q in pids:
		if value.call(q) > value.call(pid):
			n += 1
	return n


func _headline(winners: Array, count: int) -> String:
	if winners.is_empty():
		return Locale.t("Diesmal gab es keine Punkte")
	if winners.size() == count and count > 1:
		return Locale.t("Alle gewinnen!")
	if winners.size() == 1:
		return Locale.t("%s gewinnt!") % Room.name_of(winners[0])
	if winners.size() == 2:
		return Locale.t("%s und %s gewinnen!") % [Room.name_of(winners[0]), Room.name_of(winners[1])]
	return Locale.t("Gleichstand: %d Leute gewinnen!") % winners.size()


func _lead_line(pids: Array, value: Callable) -> String:
	if pids.size() > 1 and value.call(pids[0]) == value.call(pids[1]):
		return Locale.t("Gleichstand an der Spitze!")
	return Locale.t("%s führt den Abend an") % Room.name_of(pids[0])


## Little titles of this round, side by side at the bottom.
func _show_lines(stage: Control, lines: Array) -> void:
	var n := mini(lines.size(), 4)
	var w := minf(600.0, (1800.0 - (n - 1) * 24.0) / maxf(n, 1.0))
	for i in n:
		var t: Dictionary = lines[i]
		var c := UI.card(Color(UI.NIGHT.lerp(Room.color_of(t.pid), 0.30), 0.96), 30, 0)
		(c.get_theme_stylebox("panel") as StyleBoxFlat).border_color = Room.color_of(t.pid)
		(c.get_theme_stylebox("panel") as StyleBoxFlat).set_border_width_all(3)
		c.position = Vector2(960.0 + (i - n / 2.0) * (w + 24.0) + 12.0, 906)
		c.size = Vector2(w, 114)
		stage.add_child(c)
		var box := Control.new()
		c.add_child(box)
		var e := UI.fit_label(t.emoji, Vector2(90, 110), 62)
		e.position = Vector2(12, 6)
		box.add_child(e)
		var name_ := UI.fit_label(t.title, Vector2(w - 124, 44), 38, UI.HONEY, 30)
		name_.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		name_.position = Vector2(108, 8)
		box.add_child(name_)
		var l := UI.fit_label(t.text, Vector2(w - 124, 66), 32, UI.SNOW, 24, false)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		l.position = Vector2(108, 50)
		box.add_child(l)
		UI.pop_in(c, 0.5 + i * 0.35)
