extends CanvasLayer
## TV overlay for Chilbi: whose turn, standings, what counts in this round, swing gauge, result.

var root: Control
var _rows := {}            # pid -> {row, pts, dots}
var _table: VBoxContainer
var _turn: Control
var _gauge: Control
var _big: Control
var _hint: Control
var _legend: Control


func _ready() -> void:
	layer = 5
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)


static func glass(alpha := 0.62, radius := 26, pad := 20) -> PanelContainer:
	var p := UI.card(Color(0.055, 0.095, 0.17, alpha), radius, pad)
	(p.get_theme_stylebox("panel") as StyleBoxFlat).shadow_size = 8
	return p


func _anchor(c: Control, preset: int, margin := Vector2(48, 40)) -> void:
	root.add_child(c)
	c.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE)
	c.grow_horizontal = [Control.GROW_DIRECTION_END, Control.GROW_DIRECTION_BOTH, Control.GROW_DIRECTION_BEGIN][[0, 1, 2][_col(preset)]]
	c.grow_vertical = [Control.GROW_DIRECTION_END, Control.GROW_DIRECTION_BOTH, Control.GROW_DIRECTION_BEGIN][_row(preset)]
	c.position += Vector2([margin.x, 0, -margin.x][_col(preset)], [margin.y, 0, -margin.y][_row(preset)])


static func _col(p: int) -> int:
	return 0 if p in [Control.PRESET_TOP_LEFT, Control.PRESET_BOTTOM_LEFT, Control.PRESET_CENTER_LEFT] else (2 if p in [Control.PRESET_TOP_RIGHT, Control.PRESET_BOTTOM_RIGHT, Control.PRESET_CENTER_RIGHT] else 1)


static func _row(p: int) -> int:
	return 0 if p in [Control.PRESET_TOP_LEFT, Control.PRESET_TOP_RIGHT, Control.PRESET_CENTER_TOP] else (2 if p in [Control.PRESET_BOTTOM_LEFT, Control.PRESET_BOTTOM_RIGHT, Control.PRESET_CENTER_BOTTOM] else 1)


static func dot(c: Color, size := 26, hollow := false) -> Panel:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(c, 0.18) if hollow else c
	s.border_color = c
	s.set_border_width_all(3)
	s.set_corner_radius_all(99)
	s.anti_aliasing_size = 1.2
	var p := Panel.new()
	p.add_theme_stylebox_override("panel", s)
	p.custom_minimum_size = Vector2.ONE * size
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return p


## Standings, top left. Compact: avatar, name, rounds left, points.
func build_table(pids: Array[String], rounds: int) -> void:
	var g := glass()
	_table = VBoxContainer.new()
	_table.add_theme_constant_override("separation", 8 if pids.size() > 5 else 12)
	g.add_child(_table)
	for pid in pids:
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", 14)
		var bar := ColorRect.new()
		bar.color = Room.color_of(pid)
		bar.custom_minimum_size = Vector2(8, 38)
		r.add_child(bar)
		var pic := Control.new()
		pic.custom_minimum_size = Vector2(42, 42)
		pic.draw.connect(func(): UI.draw_emoji(pic, str(Room.p(pid).get("avatar", "🙂")), Vector2(21, 21), 27))
		r.add_child(pic)
		var nm := UI.label(Room.name_of(pid), 32)
		nm.custom_minimum_size.x = 205
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm.clip_text = true
		r.add_child(nm)
		var dots := HBoxContainer.new()
		dots.add_theme_constant_override("separation", 5)
		for i in rounds:
			dots.add_child(dot(Room.color_of(pid), 18))
		r.add_child(dots)
		var pts := UI.label("0", 38, UI.HONEY)
		pts.custom_minimum_size.x = 62
		pts.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		r.add_child(pts)
		_table.add_child(r)
		_rows[pid] = {"row": r, "pts": pts, "dots": dots, "n": 0, "used": 0}
	_anchor(g, Control.PRESET_TOP_LEFT)


## Top right: what counts in this round. rows: [[text, points], ...]
func legend(rows: Array) -> void:
	_drop(_legend)
	_legend = glass()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	_legend.add_child(v)
	for q: Array in rows:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 26)
		h.add_child(UI.label(q[0], 34))
		var l := UI.label(q[1], 34, UI.HONEY)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(l)
		v.add_child(h)
	_anchor(_legend, Control.PRESET_TOP_RIGHT)


func chrome(on: bool) -> void:
	for c: Control in [_table.get_parent(), _legend]:
		if c == null or not is_instance_valid(c):
			continue
		var t := c.create_tween()
		t.tween_property(c, "modulate:a", 1.0 if on else 0.0, 0.35)


func set_points(points: Dictionary) -> void:
	for pid in points:
		if not _rows.has(pid):
			continue
		var r: Dictionary = _rows[pid]
		if r.n != points[pid]:
			var l: Label = r.pts
			r.n = points[pid]
			l.text = str(points[pid])
			l.pivot_offset = l.size / 2.0
			var t := l.create_tween()
			t.tween_property(l, "scale", Vector2.ONE * 1.5, 0.12).set_ease(Tween.EASE_OUT)
			t.tween_property(l, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func use_turn(pid: String) -> void:
	var r: Dictionary = _rows[pid]
	var d: Control = r.dots.get_child(r.dots.get_child_count() - 1 - r.used)
	d.modulate.a = 0.22
	r.used += 1


func active(pid: String) -> void:
	for q in _rows:
		_rows[q].row.modulate = Color.WHITE if q == pid or pid == "" else Color(1, 1, 1, 0.7)


func _drop(c: Control) -> void:
	if c and is_instance_valid(c):
		var t := c.create_tween()
		t.tween_property(c, "modulate:a", 0.0, 0.2)
		t.tween_callback(c.queue_free)


## Top centre: big name in the player's colour plus one instruction.
func turn(pid: String, line: String) -> void:
	_drop(_turn)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 12)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(UI.player_chip(pid, 60))
	v.add_child(h)
	var g := glass(0.7, 24, 18)
	g.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var l := UI.label(line, 42)
	l.name = "Line"
	g.add_child(l)
	v.add_child(g)
	_turn = v
	_turn.set_meta("line", l)
	_anchor(v, Control.PRESET_CENTER_TOP)
	UI.pop_in(v)


func turn_line(line: String) -> void:
	if _turn and is_instance_valid(_turn):
		(_turn.get_meta("line") as Label).text = line


func clear_turn() -> void:
	_drop(_turn)
	_turn = null


## What the hand did: strength against the sweet spot, and curl to either side.
func gauge(power: float, ideal: float, color: Color, spin := 0.0) -> void:
	_drop(_gauge)
	var g := glass(0.7, 24, 20)
	var rows := GridContainer.new()
	rows.columns = 3
	rows.add_theme_constant_override("h_separation", 20)
	rows.add_theme_constant_override("v_separation", 6)
	g.add_child(rows)
	var bars: Array[Gauge] = []
	for words in [[Locale.t("schwach"), Locale.t("stark")], [Locale.t("Kurve links"), Locale.t("rechts")]]:
		var a := UI.label(words[0], 32)
		a.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		rows.add_child(a)
		var bar := Gauge.new()
		bar.ideal = ideal
		bar.color = color
		bar.custom_minimum_size = Vector2(620, 44)
		rows.add_child(bar)
		rows.add_child(UI.label(words[1], 32))
		bars.append(bar)
	bars[1].centred = true
	bars[1].value = 0.5
	_gauge = g
	_anchor(g, Control.PRESET_CENTER_BOTTOM)
	UI.pop_in(g)
	for k in 2:
		var to := power if k == 0 else 0.5 + spin * 0.5
		bars[k].create_tween().tween_property(bars[k], "value", to, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func clear_gauge() -> void:
	_drop(_gauge)
	_gauge = null


class Gauge extends Control:
	var ideal := 0.58
	var centred := false   # no sweet spot: grows from the middle
	var color := Color.WHITE
	var value := 0.0:
		set(v):
			value = v
			queue_redraw()

	func _draw() -> void:
		var y := size.y * 0.5
		var pill := func(x0: float, x1: float, hh: float, c: Color) -> void:
			var s := StyleBoxFlat.new()
			s.bg_color = c
			s.set_corner_radius_all(int(hh))
			draw_style_box(s, Rect2(x0, y - hh, x1 - x0, hh * 2.0))
		pill.call(0.0, size.x, 11.0, Color(1, 1, 1, 0.16))
		if centred:
			var m := size.x * 0.5
			var v := clampf(value, 0.0, 1.0) * size.x
			pill.call(minf(m, v) - 5.0, maxf(m, v) + 5.0, 11.0, color)
			pill.call(m - 3.0, m + 3.0, 19.0, Color(1, 1, 1, 0.8))
			draw_circle(Vector2(v, y), 21.0, Color.WHITE, true, -1.0, true)
			draw_circle(Vector2(v, y), 15.0, color, true, -1.0, true)
			return
		pill.call((ideal - 0.13) * size.x, (ideal + 0.13) * size.x, 11.0, Color("#46b37a", 0.55))
		pill.call((ideal - 0.045) * size.x, (ideal + 0.045) * size.x, 11.0, Color("#7be0a5"))
		var x := clampf(value, 0.0, 1.0) * size.x
		draw_circle(Vector2(x, y), 21.0, Color.WHITE, true, -1.0, true)
		draw_circle(Vector2(x, y), 15.0, color, true, -1.0, true)


## Top centre: the measured result.
func big(text: String, sub: String, color := UI.SNOW) -> Label:
	_drop(_big)
	var g := glass(0.74, 34, 26)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	g.add_child(v)
	var l := UI.label(text, 104, color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.custom_minimum_size.x = 420
	v.add_child(l)
	var s := UI.label(sub, 42, UI.HONEY)
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s.name = "Sub"
	v.add_child(s)
	_big = g
	_big.set_meta("sub", s)
	_anchor(g, Control.PRESET_CENTER_TOP)
	UI.pop_in(g)
	return l


func big_sub(t: String) -> void:
	if _big and is_instance_valid(_big):
		(_big.get_meta("sub") as Label).text = t


func clear_big() -> void:
	_drop(_big)
	_big = null


## Title card for the opening flight.
func title(text: String, line: String) -> void:
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var l := UI.label(text, 168)
	l.add_theme_color_override("font_shadow_color", Color(0.02, 0.05, 0.12, 0.6))
	l.add_theme_constant_override("shadow_offset_y", 6)
	l.add_theme_constant_override("shadow_outline_size", 28)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	var g := glass(0.6, 24, 20)
	g.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	g.add_child(UI.label(line, 44))
	v.add_child(g)
	_hint = v
	_anchor(v, Control.PRESET_CENTER)
	UI.pop_in(v, 0.4)


func explain(how: GDScript) -> Control:
	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(c)
	var h: Control = how.new()
	c.add_child(h)
	_hint = c
	return h


func drop_explain() -> void:
	clear_title()


func clear_title() -> void:
	_drop(_hint)
	_hint = null


## Final ranking. rows: [{pid, points, note}] best first.
func podium(rows: Array) -> void:
	var g := glass(0.78, 36, 36)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	g.add_child(v)
	for i in rows.size():
		var r: Dictionary = rows[i]
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 22)
		var rank := UI.label("%d." % r.rank, 44, UI.HONEY if r.rank == 1 else UI.SNOW)
		rank.custom_minimum_size.x = 60
		h.add_child(rank)
		h.add_child(UI.player_chip(r.pid, 38 if rows.size() < 6 else 32))
		var note := UI.label(r.note, 32, Color(UI.SNOW, 0.8))
		note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		note.custom_minimum_size.x = 330
		h.add_child(note)
		var p := UI.label(str(r.points), 52, UI.HONEY)
		p.custom_minimum_size.x = 90
		p.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		h.add_child(p)
		v.add_child(h)
		h.modulate.a = 0.0
		var t := h.create_tween()
		t.tween_property(h, "modulate:a", 1.0, 0.35).set_delay(0.3 + 0.28 * (rows.size() - 1 - i))
	_anchor(g, Control.PRESET_CENTER_LEFT, Vector2(90, 0))
	UI.pop_in(g)
