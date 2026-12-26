extends CanvasLayer
## What lies over the race: names above the sledges, the way to the finish,
## points, big words, the explanation and the table after a run.

const STEPS := [
	["Lenken", "Dreh das Handy wie ein Lenkrad", "🛷"],
	["Schubsen", "Fahr in andere hinein und schubs sie in den Schnee", "💥"],
	["Schneeball", "Tippe auf den Knopf und triff die vor dir", "❄️"],
	["Guetzli", "Sammle Guetzli und weich den Tannen aus", "🍪"],
]

var game: Node
var stage: Control
var paint: Control
var step := -1
var racing := false
var rows: Array = []      # the table after a run
var _rows_at := 0.0
var _rewards := {}
var _winner := ""
var _plates := {}
var _panel := UI.box(Color(0.05, 0.09, 0.17, 0.82), 32, 0, false)
var _news: Array = []     # {a, b, n, at}: who shoved whom
var _t := 0.0
var _big: Label
var _sub: Label
var _how: Control
var _head: Label
var _line: Label


func _ready() -> void:
	layer = 5
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	paint = Control.new()
	paint.set_anchors_preset(Control.PRESET_FULL_RECT)
	paint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paint.draw.connect(_paint)
	root.add_child(paint)
	stage = UI.stage(root)
	_big = UI.fit_label("", Vector2(1600, 260), 190)
	_big.position = Vector2(160, 190)
	stage.add_child(_big)
	_sub = UI.fit_label("", Vector2(1600, 90), 58, UI.HONEY)
	_sub.position = Vector2(160, 440)
	stage.add_child(_sub)
	_how = Control.new()
	_how.size = Vector2(1500, 700)
	_how.position = Vector2(210, 190)
	_how.visible = false
	_how.draw.connect(_paint_how)
	stage.add_child(_how)
	_head = UI.fit_label("", Vector2(1400, 120), 100)
	_head.position = Vector2(50, 24)
	_how.add_child(_head)
	_line = UI.fit_label("", Vector2(1400, 84), 56, UI.HONEY)
	_line.position = Vector2(50, 586)
	_how.add_child(_line)


func _process(d: float) -> void:
	_t += d
	paint.queue_redraw()
	if _how.visible:
		_how.queue_redraw()


func big(text: String, sub := "") -> void:
	UI.set_fit(_big, text, 190, 60)
	UI.set_fit(_sub, sub, 58)
	if text != "":
		UI.bump(_big, 1.15)


func explain(i: int) -> void:
	step = i
	_t = 0.0
	_how.visible = i >= 0
	if i >= 0:
		UI.set_fit(_head, Locale.t(STEPS[i][0]), 100)
		UI.set_fit(_line, Locale.t(STEPS[i][1]), 56)
		UI.bump(_head, 1.08)


func news(a: String, b: String, n: int) -> void:
	_news.append({"a": a, "b": b, "n": n, "at": _t})
	if _news.size() > 3:
		_news.pop_front()


func reward(pid: String, text: String) -> void:
	_rewards[pid] = {"text": text, "start": _t}


func finish(player_name: String) -> void:
	_winner = Locale.t("%s ist im Ziel!") % player_name


func table(p_rows: Array) -> void:
	_winner = ""
	_rewards.clear()
	rows = p_rows
	_rows_at = _t


# --- during the race -----------------------------------------------------------------------

func _paint() -> void:
	var full := paint.size
	if racing:
		_tags()
		_way(full)
		_told(full)
	if not rows.is_empty():
		_table(full)


func _tags() -> void:
	var cam: Camera3D = game.slope.cam
	var f := UI.font()
	var named: bool = not game.sim.going and game.players.size() <= 6
	var used: Array[Rect2] = []
	var ids: Array = game.sim.r.keys()
	ids.sort_custom(func(a, b): return game.sim.r[a].s > game.sim.r[b].s)  # the nearest on top
	for pid in ids:
		if Room.p(pid).is_empty():
			continue
		var p: Dictionary = game.sim.r[pid]
		var at: Vector3 = game.sim.course.at(p.s, p.x, p.up + 2.35)
		if cam.is_position_behind(at):
			continue
		var o := cam.unproject_position(at)
		var k := clampf(17.0 / cam.global_position.distance_to(at), 0.85, 1.05)
		# Mark each rider even in a tight pack. Lift badges that would overlap,
		# keeping a little pointer in the rider's colour all the way to the hat.
		var anchor := o
		var badge := Rect2(o - Vector2(34, 68) * k, Vector2(68, 68) * k)
		for other in used:
			if other.intersects(badge):
				badge.position.y = other.position.y - badge.size.y - 3
				for prior in used:
					if prior.intersects(badge):
						badge.position.y = prior.position.y - badge.size.y - 3
		used.append(badge)
		o.y = badge.end.y
		var c := Room.color_of(pid).darkened(0.1)
		if o.y < anchor.y:
			paint.draw_line(o, anchor, c, 4.0, true)
		if named:
			var nm := Room.name_of(pid)
			var w := f.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x
			var b := Rect2(o + Vector2(-(w + 78.0) / 2.0, -58), Vector2(w + 78.0, 52))
			if not _plates.has(c):
				_plates[c] = UI.box(Color(c, 0.92), 26, 0, false)
			paint.draw_style_box(_plates[c], b)
			UI.draw_emoji(paint, str(Room.p(pid).avatar), b.position + Vector2(30, 26), 34)
			paint.draw_string(f, b.position + Vector2(58, 38), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, UI.on(c))
			o.y -= 58.0
		else:
			paint.draw_circle(o + Vector2(0, -34 * k), 34 * k, UI.SNOW, true, -1.0, true)
			paint.draw_circle(o + Vector2(0, -34 * k), 29 * k, c, true, -1.0, true)
			UI.draw_emoji(paint, str(Room.p(pid).avatar), o + Vector2(0, -34 * k), 37 * k)
			o.y -= 68.0 * k
		if p.cold > 0.0:
			UI.draw_emoji(paint, "🥶", o + Vector2(0, -28), 44)
		elif p.tumble > 0.0:
			UI.draw_emoji(paint, "💫", o + Vector2(0, -28), 44)
		elif _rewards.has(pid):
			var event: Dictionary = _rewards[pid]
			var age: float = (_t - event.start) / 0.74
			if age < 1.0:
				var pos := o + Vector2(-78, -12 - 40 * age)
				var alpha := 1.0 - smoothstep(0.6, 1.0, age)
				paint.draw_string_outline(f, pos, event.text, HORIZONTAL_ALIGNMENT_CENTER, 156, 39, 10, Color(UI.INK, alpha))
				paint.draw_string(f, pos, event.text, HORIZONTAL_ALIGNMENT_CENTER, 156, 39, Color(UI.HONEY, alpha))
			else:
				_rewards.erase(pid)


## One row in actual race order. In the old progress bar all ten markers
## occupied the same few pixels. The line now tracks only the front sledge.
func _way(full: Vector2) -> void:
	var ids: Array = game.sim.order().filter(func(pid): return not Room.p(pid).is_empty())
	if ids.is_empty():
		return
	var w := minf(280.0, (full.x - 100.0) / ids.size())
	var left := (full.x - ids.size() * w) * 0.5
	var pts: Dictionary = game.live()
	var f := UI.font()
	paint.draw_style_box(_panel, Rect2(left - 14, 16, ids.size() * w + 28, 98))
	for i in ids.size():
		var pid: String = ids[i]
		var x := left + i * w
		var ink := UI.HONEY if i == 0 else UI.SNOW
		paint.draw_string(f, Vector2(x, 74), "%d." % (i + 1), HORIZONTAL_ALIGNMENT_RIGHT, 44, 34, ink)
		var o := Vector2(x + 82, 61)
		paint.draw_circle(o, 31, Room.color_of(pid), true, -1.0, true)
		UI.draw_emoji(paint, str(Room.p(pid).avatar), o, 36)
		if w >= 250:
			paint.draw_string(f, Vector2(x + 120, 73), Room.name_of(pid), HORIZONTAL_ALIGNMENT_LEFT, w - 188, 32, UI.SNOW)
		paint.draw_string(f, Vector2(x + w - 66, 74), str(pts[pid]), HORIZONTAL_ALIGNMENT_RIGHT, 60, 34, UI.HONEY)
	var k := clampf(game.sim.r[ids[0]].s / game.sim.course.LONG, 0.0, 1.0)
	var a := Vector2(left + 14, 102)
	var line := Vector2(w * ids.size() - 28, 0)
	paint.draw_line(a, a + line, Color(UI.SNOW, 0.28), 6, true)
	paint.draw_line(a, a + line * k, UI.HONEY, 6, true)
	if _winner != "":
		paint.draw_style_box(_panel, Rect2(full.x / 2 - 340, 124, 680, 68))
		paint.draw_string(f, Vector2(full.x / 2 - 325, 172), _winner, HORIZONTAL_ALIGNMENT_CENTER, 650, 42, UI.HONEY)


## Who shoved whom, at the right.
func _told(full: Vector2) -> void:
	_news = _news.filter(func(e): return _t - e.at < 3.0 and not Room.p(e.a).is_empty() and not Room.p(e.b).is_empty())
	for i in _news.size():
		var e: Dictionary = _news[i]
		var age: float = _t - e.at
		var k := smoothstep(0.0, 0.18, age) * (1.0 - smoothstep(2.6, 3.0, age))
		var grow := 1.0 + 0.25 * maxf(0.0, 1.0 - age * 4.0)
		var o := Vector2(full.x - 36 - 330 * k, 190 + i * 104)
		paint.draw_style_box(UI.box(Color(0.05, 0.09, 0.17, 0.78 * k), 42, 0, false), Rect2(o.x, o.y - 42, 366, 84))
		for q: Array in [[e.a, 52.0], [e.b, 196.0]]:
			var c: Vector2 = o + Vector2(q[1], 0)
			paint.draw_circle(c, 34, Color(UI.SNOW, k), true, -1.0, true)
			paint.draw_circle(c, 29, Color(Room.color_of(q[0]).darkened(0.1), k), true, -1.0, true)
			UI.draw_emoji(paint, str(Room.p(q[0]).avatar), c, 38, Color(1, 1, 1, k))
		UI.draw_emoji(paint, "💥", o + Vector2(124, 0), 46.0 * grow, Color(1, 1, 1, k))
		paint.draw_string(UI.font(), o + Vector2(236, 17), "+%d" % e.n, HORIZONTAL_ALIGNMENT_CENTER, 90, 46, Color(UI.HONEY, k))


## rows: {pid, text, cookies, shoves, points}, best first
func _table(full: Vector2) -> void:
	var h := minf(92.0, 760.0 / rows.size())
	var box := Rect2(full.x / 2.0 - 640, full.y / 2.0 - rows.size() * h / 2.0 + 60, 1280, rows.size() * h + 40)
	paint.draw_style_box(UI.box(Color(0.05, 0.09, 0.17, 0.82), 40), box)
	var f := UI.font()
	for i in rows.size():
		var row: Dictionary = rows[i]
		if Room.p(row.pid).is_empty():
			continue
		var k := smoothstep(0.0, 1.0, clampf((_t - _rows_at - 0.12 * (rows.size() - i)) / 0.3, 0.0, 1.0))
		var y := box.position.y + 20 + (i + 0.5) * h
		var x := box.position.x + 40.0 - (1.0 - k) * 60.0
		var ink := Color(UI.SNOW, k)
		var s := int(minf(44.0, h * 0.62))
		paint.draw_string(f, Vector2(x, y + s * 0.35), "%d." % (i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, s, Color(UI.HONEY, k))
		paint.draw_circle(Vector2(x + 110, y), h * 0.42, Color(Room.color_of(row.pid), k), true, -1.0, true)
		UI.draw_emoji(paint, str(Room.p(row.pid).avatar), Vector2(x + 110, y), h * 0.5, Color(1, 1, 1, k))
		paint.draw_string(f, Vector2(x + 170, y + s * 0.35), Room.name_of(row.pid), HORIZONTAL_ALIGNMENT_LEFT, 350, s, ink)
		paint.draw_string(f, Vector2(x + 520, y + s * 0.35), row.text, HORIZONTAL_ALIGNMENT_LEFT, 210, s, Color(UI.SNOW, 0.8 * k))
		UI.draw_emoji(paint, "🍪", Vector2(x + 750, y), s, Color(1, 1, 1, k))
		paint.draw_string(f, Vector2(x + 786, y + s * 0.35), str(row.cookies), HORIZONTAL_ALIGNMENT_LEFT, 70, s, ink)
		UI.draw_emoji(paint, "💥", Vector2(x + 894, y), s, Color(1, 1, 1, k))
		paint.draw_string(f, Vector2(x + 930, y + s * 0.35), str(row.shoves), HORIZONTAL_ALIGNMENT_LEFT, 60, s, ink)
		paint.draw_string(f, Vector2(x + 980, y + s * 0.35), "+%d" % row.points, HORIZONTAL_ALIGNMENT_RIGHT, 210, int(s * 1.15), Color(UI.HONEY, k))


# --- how to play ------------------------------------------------------------------------------

func _paint_how() -> void:
	_how.draw_style_box(UI.box(Color(0.055, 0.095, 0.17, 0.86), 44), Rect2(0, 0, 1500, 700))
	for i in STEPS.size():
		_how.draw_circle(Vector2(750 + (i - 1.5) * 38.0, 688), 9, UI.HONEY if i == step else Color(UI.SNOW, 0.3), true, -1.0, true)
	match step:
		0:
			var a := sin(_t * 2.2)
			_how.draw_set_transform(Vector2(470, 365), a * 0.5)
			_how.draw_style_box(UI.box(Color("#0c1220"), 40, 0, false), Rect2(-232, -127, 464, 254))
			_how.draw_style_box(UI.box(Color("#24385c"), 26, 0, false), Rect2(-218, -113, 436, 226))
			_how.draw_arc(Vector2.ZERO, 78, 0, TAU, 60, UI.SNOW, 20, true)
			_how.draw_line(Vector2(-78, 0), Vector2(78, 0), UI.SNOW, 15, true)
			_how.draw_circle(Vector2.ZERO, 24, UI.EMBER, true, -1.0, true)
			for q in [-1, 1]:
				_how.draw_circle(Vector2(q * 226, 40), 34, Color("#f2c49b"), true, -1.0, true)
			_how.draw_set_transform(Vector2.ZERO)
			_piste(1080)
			_sled(Vector2(1080 + (1.0 - cos(_t * 2.2 + 0.4)) * 90.0 - 90.0, 440), a * 0.35)
		1:
			_piste(700)
			_how.draw_style_box(UI.box(Color("#f7fbfd"), 30, 0, false), Rect2(900, 160, 230, 410))
			for i in 5:
				_how.draw_line(Vector2(900, 200 + i * 80), Vector2(900, 236 + i * 80), Color("#e0342b"), 10, true)
			var u := fmod(_t, 2.6) / 2.6
			var hit := 0.3
			var red := lerpf(560.0, 730.0, smoothstep(0.05, hit, u)) - 40.0 * smoothstep(hit, 0.5, u)
			var fly := clampf((u - hit) / 0.22, 0.0, 1.0)
			var home := smoothstep(0.76, 0.92, u)
			var blue := Vector2(lerpf(lerpf(820.0, 1015.0, fly), 820.0, home), 365.0 - 330.0 * fly * (1.0 - fly) - 240.0 * home * (1.0 - home))
			_sled(blue, (fly - home) * PI * 3.0, Color("#3f8de8"))
			_sled(Vector2(red, 365), 0.28 * (smoothstep(0.0, 0.1, u) - smoothstep(hit, 0.4, u)))
			if u > hit and u < hit + 0.14:
				UI.draw_emoji(_how, "💥", Vector2(790, 345), 110)
			elif u > 0.52 and u < 0.76:
				UI.draw_emoji(_how, "💫", blue + Vector2(0, -80), 62)
		2:
			_piste(750)
			var k := fmod(_t, 2.2) / 2.2
			_sled(Vector2(690, 505), 0.0)
			_sled(Vector2(850, 250), sin(_t * 30.0) * 0.2 if k > 0.55 else 0.0, Color("#3f8de8"))
			var q := clampf(k / 0.5, 0.0, 1.0)
			if q < 1.0:
				_how.draw_circle(Vector2(690, 460).lerp(Vector2(850, 230), q) + Vector2(0, -190.0 * q * (1.0 - q)), 21, UI.SNOW, true, -1.0, true)
			elif k < 0.8:
				for i in 9:
					_how.draw_circle(Vector2(850, 230) + Vector2.from_angle(i * 0.7) * (k - 0.5) * 420.0, 13.0 * (1.0 - (k - 0.5) * 3.0), UI.SNOW, true, -1.0, true)
				UI.draw_emoji(_how, "🥶", Vector2(935, 200), 70)
		3:
			_piste(750)
			var y := fmod(_t * 150.0, 460.0)
			for i in 3:
				var at := Vector2(650, 90 + fmod(y + i * 150.0, 460.0) + 60)
				if at.y < 440.0:
					UI.draw_emoji(_how, "🍪", at, 58)
			UI.draw_emoji(_how, "🌲", Vector2(850, 150 + y), 110)
			_sled(Vector2(650, 505), 0.0)


func _piste(x: float) -> void:
	_how.draw_style_box(UI.box(Color("#dcebf1"), 30, 0, false), Rect2(x - 260, 160, 520, 410))


func _sled(at: Vector2, a: float, c := UI.EMBER) -> void:
	_how.draw_set_transform(at, a)
	_how.draw_circle(Vector2(0, 8), 42, Color(0, 0, 0, 0.12), true, -1.0, true)
	for q in [-1, 1]:
		_how.draw_line(Vector2(q * 26, -48), Vector2(q * 26, 44), Color("#8a5527"), 9, true)
	_how.draw_style_box(UI.box(Color("#c98645"), 6, 0, false), Rect2(-30, -30, 60, 66))
	_how.draw_circle(Vector2(0, 10), 27, Color.WHITE, true, -1.0, true)
	_how.draw_circle(Vector2(0, -4), 21, c, true, -1.0, true)
	_how.draw_circle(Vector2(0, -4), 9, c.lightened(0.5), true, -1.0, true)
	_how.draw_set_transform(Vector2.ZERO)
