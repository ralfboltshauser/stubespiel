extends CanvasLayer
## The overlay of the arcade games: live points top left, clock on top, name tags over
## the snowmen, big words, the explanation, floating points and the table after a round.
## All sizes for 1920 x 1080. A game may draw more: connect to `paint.draw`.

const INK := Color(0.05, 0.09, 0.17)
const SKIN := Color("#f2c49b")

var game: Node            # an arcade.gd
var paint: Control
var stage: Control
var tags := true          # name tags over game.men
var board := true         # live points at the left
var rows: Array = []
var step := -1
var step_t := 0.0
var _rows_at := 0.0
var _table_title := ""
var _t := 0.0
var _big: Label
var _sub: Label
var _how: Control
var _head: Label
var _line: Label
var _floats: Array = []   # {at: Vector3, text, color, born}
var _shown := {}          # pid -> points counting up
var _grew := {}           # pid -> when it last grew
var _compact_until := {}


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
	_big = UI.fit_label("", Vector2(1500, 230), 180)
	_big.position = Vector2(210, 170)
	stage.add_child(_big)
	_sub = UI.fit_label("", Vector2(1500, 90), 58, UI.HONEY)
	_sub.position = Vector2(210, 392)
	stage.add_child(_sub)
	_how = Control.new()
	_how.size = Vector2(1500, 700)
	_how.position = Vector2(210, 190)
	_how.visible = false
	_how.draw.connect(_paint_how)
	stage.add_child(_how)
	_head = UI.fit_label("", Vector2(1400, 110), 96)
	_head.position = Vector2(50, 20)
	_how.add_child(_head)
	_line = UI.fit_label("", Vector2(1400, 84), 56, UI.HONEY)
	_line.position = Vector2(50, 590)
	_how.add_child(_line)


func _process(d: float) -> void:
	_t += d
	step_t += d
	paint.queue_redraw()
	if _how.visible:
		_how.queue_redraw()


## A big word in the upper middle; "" takes it away.
func big(text: String, sub := "") -> void:
	UI.set_fit(_big, text, 180, 60)
	UI.set_fit(_sub, sub, 58)
	if text != "":
		UI.bump(_big, 1.15)


func explain(i: int) -> void:
	step = i
	step_t = 0.0
	_how.visible = i >= 0
	if i >= 0:
		UI.set_fit(_head, game.steps[i][0], 96)
		UI.set_fit(_line, game.steps[i][1], 56)
		UI.bump(_head, 1.08)


## "+3" rising from a place in the world.
func pop(at: Vector3, text: String, color := UI.HONEY) -> void:
	_floats.append({"at": at, "text": text, "color": color, "born": _t})


## rows: [{pid, text, points}], best first. [] closes it.
func table(p_rows: Array, heading := "") -> void:
	rows = p_rows
	_table_title = heading if heading != "" else Locale.t("Runde %d von %d") % [game.round_no + 1, game.rounds.size()]
	_rows_at = _t


func _paint() -> void:
	var full := paint.size
	if step >= 0:
		return
	if tags and rows.is_empty() and (game.going or _big.text == ""):
		_tags()
	_pops()
	if board and rows.is_empty():
		_points()
	if game.going and game.left >= 0.0 and rows.is_empty():
		_clock(full)
	if not rows.is_empty():
		_table(full)


## Point in the picture for a place in the world, or Vector2.INF when behind the camera.
func spot(at: Vector3) -> Vector2:
	var cam: Camera3D = game.lake.cam
	return Vector2.INF if cam.is_position_behind(at) else cam.unproject_position(at)


func _tags() -> void:
	var men: Array = game.men.values().filter(func(m): return m.visible and not Room.p(m.pid).is_empty())
	men.sort_custom(func(a, b): return a.position.z < b.position.z)
	# Use just the portrait while players bunch up. Hold it briefly to avoid
	# flickering between portrait and name at the edge of a collision.
	var anchors: Array[Vector2] = []
	var boxes: Array[Rect2] = []
	var f := UI.font()
	for m in men:
		var at := spot(m.position + Vector3(0, (2.05 + float(m.bag.get("tag_up", 0.0))) * m.size, 0))
		var width := f.get_string_size(Room.name_of(m.pid), HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x + 78
		anchors.append(at)
		boxes.append(Rect2(at - Vector2(width / 2, 52), Vector2(width, 50)))
	if men.size() <= 6:
		for i in men.size():
			for j in i:
				if boxes[i].grow(6).intersects(boxes[j]):
					_compact_until[men[i].pid] = _t + 0.45
					_compact_until[men[j].pid] = _t + 0.45
	var used: Array[Vector2] = []
	for i in men.size():
		var m = men[i]
		var o := anchors[i]
		if o == Vector2.INF:
			continue
		var pic := str(Room.p(m.pid).avatar)
		var c: Color = m.color.darkened(0.1)
		if men.size() <= 6 and _t >= _compact_until.get(m.pid, 0.0):
			var nm := Room.name_of(m.pid)
			var b := boxes[i]
			b.position.x = clampf(b.position.x, 8, paint.size.x - b.size.x - 8)
			paint.draw_style_box(UI.box(Color(c, 0.92), 25, 0, false), b)
			UI.draw_emoji(paint, pic, b.position + Vector2(30, 25), 34)
			paint.draw_string(f, b.position + Vector2(58, 37), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, UI.on(c))
		else:
			# Slide overlapping portraits sideways, keeping a line to the hat.
			var origin := o
			for j in range(0, men.size() * 2 + 1):
				o.x = origin.x + (1 if j % 2 else -1) * ceili(j * 0.5) * 64.0
				if o.x < 32 or o.x > paint.size.x - 32:
					continue
				var fits := true
				for other in used:
					if other.distance_squared_to(o) < 63 * 63:
						fits = false
						break
				if fits:
					break
			used.append(o)
			if o != origin:
				paint.draw_line(origin, o + Vector2(0, -30), UI.SNOW, 5, true)
			paint.draw_circle(o + Vector2(0, -30), 31, UI.SNOW, true, -1.0, true)
			paint.draw_circle(o + Vector2(0, -30), 27, c, true, -1.0, true)
			UI.draw_emoji(paint, pic, o + Vector2(0, -30), 34)
		if m.dizzy > 0.0:
			UI.draw_emoji(paint, "💫", o + Vector2(0, -84), 46)
		elif m.frozen > 0.0:
			UI.draw_emoji(paint, "🥶", o + Vector2(0, -84), 46)


func _pops() -> void:
	_floats = _floats.filter(func(e): return _t - e.born < 1.3)
	for e in _floats:
		var age: float = _t - e.born
		var o := spot(e.at)
		if o == Vector2.INF:
			continue
		var k := 1.0 - smoothstep(0.85, 1.3, age)
		var s := int(66.0 * (1.0 + 0.5 * maxf(0.0, 1.0 - age * 6.0)))
		var p := o + Vector2(-200, -40.0 - 90.0 * (1.0 - pow(1.0 - minf(1.0, age), 3.0)))
		paint.draw_string_outline(UI.font(), p, e.text, HORIZONTAL_ALIGNMENT_CENTER, 400, s, 16, Color(INK, 0.8 * k))
		paint.draw_string(UI.font(), p, e.text, HORIZONTAL_ALIGNMENT_CENTER, 400, s, Color(e.color, k))


func _points() -> void:
	var pts: Dictionary = game.live()
	var ids: Array = game.players.filter(func(p): return not Room.p(p).is_empty())
	ids.sort_custom(func(a, b): return pts[a] > pts[b] if pts[a] != pts[b] else Room.p(a).seat < Room.p(b).seat)
	var h := 54.0
	paint.draw_style_box(UI.box(Color(INK, 0.62), 26, 0, false), Rect2(36, 36, 372, ids.size() * h + 24))
	for i in ids.size():
		var pid: String = ids[i]
		if _shown.get(pid, 0) != pts[pid]:
			if pts[pid] > _shown.get(pid, 0):
				_grew[pid] = _t
			_shown[pid] = pts[pid]
		# Keep the rows legible even when several players swap places at once.
		var y: float = 48.0 + i * h
		var glow := 1.0 - clampf((_t - float(_grew.get(pid, -9.0))) / 0.5, 0.0, 1.0)
		var c := Room.color_of(pid)
		if glow > 0.0:
			paint.draw_style_box(UI.box(Color(UI.HONEY, 0.35 * glow), 16, 0, false), Rect2(46, y + 1, 352, h - 2))
		paint.draw_rect(Rect2(52, y + 8, 7, h - 16), c)
		UI.draw_emoji(paint, str(Room.p(pid).avatar), Vector2(88, y + h / 2.0), 32)
		paint.draw_string(UI.font(), Vector2(118, y + 39), Room.name_of(pid), HORIZONTAL_ALIGNMENT_LEFT, 198, 32, UI.SNOW)
		paint.draw_string(UI.font(), Vector2(316, y + 40), str(pts[pid]), HORIZONTAL_ALIGNMENT_RIGHT, 78, int(36 + (3 if pts[pid] >= 100 else 12) * glow), UI.HONEY)


func _clock(full: Vector2) -> void:
	var o := Vector2(full.x / 2.0, 84)
	var k := clampf(game.left / maxf(1.0, game.round_sec), 0.0, 1.0)
	var hot: bool = game.left < 6.0
	var grow := 1.0 + (0.12 * (1.0 - fmod(_t * 2.0, 1.0)) if hot else 0.0)
	paint.draw_circle(o, 58 * grow, Color(INK, 0.72), true, -1.0, true)
	paint.draw_arc(o, 48 * grow, -PI / 2.0, -PI / 2.0 + TAU * k, 60, UI.EMBER if hot else UI.HONEY, 9, true)
	paint.draw_string(UI.font(), o + Vector2(-60, 17), str(ceili(game.left)), HORIZONTAL_ALIGNMENT_CENTER, 120, 48, UI.SNOW)
	if game.factor > 1:
		paint.draw_style_box(UI.box(UI.EMBER, 22, 0, false), Rect2(o + Vector2(70, -26), Vector2(176, 52)))
		paint.draw_string(UI.font(), o + Vector2(70, 13), Locale.t("doppelt!"), HORIZONTAL_ALIGNMENT_CENTER, 176, 36, UI.SNOW)


func _table(full: Vector2) -> void:
	var h := minf(92.0, 760.0 / rows.size())
	var height := rows.size() * h + 140
	var box := Rect2((full.x - 1340) / 2, (full.y - height) / 2, 1340, height)
	paint.draw_style_box(UI.box(Color(INK, 0.93), 40), box)
	var f := UI.font()
	paint.draw_string(f, box.position + Vector2(0, 73), _table_title, HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 56, UI.SNOW)
	paint.draw_line(box.position + Vector2(40, 99), box.position + Vector2(1300, 99), Color(UI.SNOW, 0.2), 2)
	for i in rows.size():
		var row: Dictionary = rows[i]
		if Room.p(row.pid).is_empty():
			continue
		var k := smoothstep(0.0, 1.0, clampf((_t - _rows_at - 0.14 * (rows.size() - i)) / 0.3, 0.0, 1.0))
		var y := box.position.y + 117 + (i + 0.5) * h
		var x := box.position.x + 40.0 - (1.0 - k) * 60.0
		var s := int(minf(44.0, h * 0.62))
		var place: int = row.get("place", i + 1)
		if place == 1:
			paint.draw_style_box(UI.box(Color(UI.HONEY, 0.15 * k), 20, 0, false), Rect2(x - 22, y - h * 0.48, 1304, h * 0.96))
		paint.draw_string(f, Vector2(x, y + s * 0.35), "%d." % place, HORIZONTAL_ALIGNMENT_LEFT, -1, s, Color(UI.HONEY, k))
		paint.draw_circle(Vector2(x + 110, y), h * 0.42, Color(Room.color_of(row.pid), k), true, -1.0, true)
		UI.draw_emoji(paint, str(Room.p(row.pid).avatar), Vector2(x + 110, y), h * 0.5, Color(1, 1, 1, k))
		_cell(f, Vector2(x + 170, y), Room.name_of(row.pid), 375, s, Color(UI.SNOW, k))
		_cell(f, Vector2(x + 560, y), str(row.text), 480, s, Color(UI.SNOW, 0.86 * k))
		var value: String = row.get("value", "+%d" % row.get("points", 0))
		paint.draw_string(f, Vector2(x + 1050, y + s * 0.39), value, HORIZONTAL_ALIGNMENT_RIGHT, 210, int(s * 1.15), Color(UI.HONEY, k))


func _cell(f: Font, at: Vector2, text: String, width: int, size: int, ink: Color) -> void:
	var needed := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	if needed > width:
		size = maxi(32, floori(size * width / needed))
	paint.draw_string(f, at + Vector2(0, size * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, width, size, ink)


# --- how to play: game.paint_step(hud, ci, step, t) draws inside 1500 x 700, free area y 150..570 ---

func _paint_how() -> void:
	_how.draw_style_box(UI.box(Color(0.055, 0.095, 0.17, 0.9), 44), Rect2(0, 0, 1500, 700))
	for i in game.steps.size():
		_how.draw_circle(Vector2(750 + (i - (game.steps.size() - 1) / 2.0) * 38.0, 684), 9, UI.HONEY if i == step else Color(UI.SNOW, 0.3), true, -1.0, true)
	if step >= 0:
		game.paint_step(self, _how, step, step_t)
		_how.draw_set_transform(Vector2.ZERO)


## Snowman seen from the front, about 200 px high at s = 1; `at` is where it stands.
func draw_man(ci: Control, at: Vector2, c: Color, s := 1.0, lean := 0.0) -> void:
	ci.draw_set_transform(at, lean, Vector2.ONE * s)
	ci.draw_circle(Vector2(0, -52), 56, Color("#e4eef3"), true, -1.0, true)
	ci.draw_circle(Vector2(0, -124), 40, Color("#f7fbfd"), true, -1.0, true)
	ci.draw_style_box(UI.box(c, 12, 0, false), Rect2(-38, -98, 76, 20))
	ci.draw_style_box(UI.box(c, 8, 0, false), Rect2(12, -90, 20, 48))
	ci.draw_circle(Vector2(0, -156), 32, c, true, -1.0, true)
	ci.draw_style_box(UI.box(Color("#f7f3ea"), 9, 0, false), Rect2(-38, -156, 76, 18))
	ci.draw_circle(Vector2(0, -192), 11, Color("#f7f3ea"), true, -1.0, true)
	for q in [-1, 1]:
		ci.draw_circle(Vector2(q * 14, -128), 5, UI.INK, true, -1.0, true)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(-5, -120), Vector2(5, -120), Vector2(2, -96)]), Color("#f07a2e"))
	ci.draw_set_transform(Vector2.ZERO)


## Phone with the thumb stick (deflection `dir`) and the big button. `at` is its middle.
func draw_stick_phone(ci: Control, at: Vector2, dir: Vector2, emoji := "", pressed := false) -> void:
	ci.draw_style_box(UI.box(Color("#0c1220"), 40, 0, false), Rect2(at - Vector2(142, 192), Vector2(284, 384)))
	ci.draw_style_box(UI.box(Color("#24385c"), 28, 0, false), Rect2(at - Vector2(130, 180), Vector2(260, 360)))
	var o := at + Vector2(-46 if emoji != "" else 0, 40)
	ci.draw_circle(o, 66, Color(UI.SNOW, 0.16), true, -1.0, true)
	ci.draw_arc(o, 66, 0, TAU, 50, Color(UI.SNOW, 0.5), 4, true)
	ci.draw_circle(o + dir * 40.0, 34, UI.EMBER, true, -1.0, true)
	finger(ci, o + dir * 40.0, -1)
	if emoji != "":
		ci.draw_style_box(UI.box(UI.HONEY.darkened(0.2) if pressed else UI.HONEY, 18, 0, false), Rect2(at + Vector2(32, -50), Vector2(86, 180)))
		UI.draw_emoji(ci, emoji, at + Vector2(75, 40), 60)
		if pressed:
			finger(ci, at + Vector2(75, 50), 1)


## Phone in a hand, shaken by `shift` px. still = true draws calm lines round it.
func draw_shaken_phone(ci: Control, at: Vector2, shift: Vector2, still := false) -> void:
	var o := at + shift
	ci.draw_line(o + Vector2(20, 110), o + Vector2(90, 330), SKIN, 74, true)
	ci.draw_style_box(UI.box(Color("#0c1220"), 32, 0, false), Rect2(o - Vector2(92, 150), Vector2(184, 300)))
	ci.draw_style_box(UI.box(Color("#24385c") if not still else Color("#2f8f5b"), 22, 0, false), Rect2(o - Vector2(80, 138), Vector2(160, 276)))
	ci.draw_circle(o - Vector2(0, 10), 64, Color(UI.SNOW, 0.9), true, -1.0, true)
	UI.draw_emoji(ci, "🤫" if still else "👣", o - Vector2(0, 10), 84)
	for i in 4:
		ci.draw_circle(o + Vector2(-92, -20 + i * 40), 19, SKIN, true, -1.0, true)
	if not still:
		for q in [-1, 1]:
			for i in 3:
				ci.draw_arc(at, 170.0 + i * 24.0, (0.0 if q > 0 else PI) - 0.35, (0.0 if q > 0 else PI) + 0.35, 16, Color(UI.HONEY, 0.8 - i * 0.22), 8, true)


func finger(ci: Control, at: Vector2, side := 1) -> void:
	ci.draw_line(at, at + Vector2(side * 40, 120), SKIN, 42, true)
	ci.draw_circle(at, 21, SKIN, true, -1.0, true)
