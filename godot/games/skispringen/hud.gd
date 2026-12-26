extends "res://games/eisstock/hud.gd"
## TV overlay: the cards of Eisstock plus the take-off bar, the balance meter and
## the best jump of the evening.

const Sim := preload("res://games/skispringen/sim.gd")

var lip: Lip
var balance: Balance
var _record: Label


## Standings top left, best jump top right. Call again when somebody joins.
func build_table(pids: Array[String], jumps: int) -> void:
	if _table:
		_table.get_parent().queue_free()
		_legend.queue_free()
	_rows.clear()
	var g := glass()
	_table = VBoxContainer.new()
	_table.add_theme_constant_override("separation", 6 if pids.size() > 5 else 12)
	g.add_child(_table)
	for pid in pids:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 14)
		var bar := ColorRect.new()
		bar.color = Room.color_of(pid)
		bar.custom_minimum_size = Vector2(8, 38)
		h.add_child(bar)
		h.add_child(UI.avatar(pid, 42))
		var who := UI.label(Room.name_of(pid), 32)
		who.custom_minimum_size.x = 205
		who.clip_text = true
		h.add_child(who)
		var dots := HBoxContainer.new()
		dots.add_theme_constant_override("separation", 5)
		for i in jumps:
			dots.add_child(dot(Room.color_of(pid), 18))
		h.add_child(dots)
		var pts := UI.label("0", 38, UI.HONEY)
		pts.custom_minimum_size.x = 78
		pts.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		h.add_child(pts)
		_table.add_child(h)
		_rows[pid] = {"row": h, "pts": pts, "dots": dots, "n": 0, "used": 0}
	_anchor(g, Control.PRESET_TOP_LEFT)
	_legend = glass()
	var v := VBoxContainer.new()
	_legend.add_child(v)
	v.add_child(UI.label(Locale.t("Bester Sprung"), 32))
	_record = UI.label("–", 40, UI.HONEY)
	_record.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_record.custom_minimum_size.x = 250
	v.add_child(_record)
	_anchor(_legend, Control.PRESET_TOP_RIGHT)


func record(text: String) -> void:
	_record.text = text


func use_jump(pid: String) -> void:
	if _rows.has(pid) and _rows[pid].used < _rows[pid].dots.get_child_count():
		use_stone(pid)


## Where the jumper is on the way to the lip.
func show_lip(color: Color) -> void:
	hide_lip()
	lip = Lip.new()
	lip.color = color
	lip.custom_minimum_size = Vector2(900, 92)
	_anchor(lip, Control.PRESET_CENTER_BOTTOM, Vector2(0, 60))


func hide_lip() -> void:
	_drop(lip)
	lip = null


func show_balance(color: Color) -> void:
	hide_balance()
	balance = Balance.new()
	balance.color = color
	balance.custom_minimum_size = Vector2(760, 330)
	_anchor(balance, Control.PRESET_CENTER_BOTTOM, Vector2(0, 30))
	UI.pop_in(balance)


func hide_balance() -> void:
	_drop(balance)
	balance = null


class Lip extends Control:
	const SPAN := 2.6         # seconds shown before the lip
	const EDGE := 0.84
	var color := Color.WHITE
	var left := 9.0:          # seconds until the lip
		set(v):
			left = v
			queue_redraw()

	func _x(sec: float) -> float:
		return clampf(EDGE - sec / SPAN * EDGE, 0.0, 1.0) * (size.x - 80.0) + 40.0

	func _pill(a: float, b: float, hh: float, c: Color) -> void:
		draw_style_box(UI.box(c, int(hh), 0, false), Rect2(a, size.y * 0.5 - hh, b - a, hh * 2.0))

	func _draw() -> void:
		draw_style_box(UI.box(Color(0.055, 0.095, 0.17, 0.78), 46), Rect2(Vector2.ZERO, size))
		_pill(40, size.x - 40, 13, Color(1, 1, 1, 0.16))
		_pill(_x(0.30), _x(-0.24), 15, Color("#46b37a", 0.6))
		_pill(_x(0.10), _x(-0.10), 24, Color("#7be0a5"))
		var at := Vector2(_x(left), size.y * 0.5)
		draw_circle(at, 30, Color.WHITE, true, -1.0, true)
		draw_circle(at, 23, color, true, -1.0, true)


## The jumper from the side, on an arc: green is good, red falls over.
class Balance extends Control:
	const SPREAD := 1.05      # radians at r = 1
	var color := Color.WHITE
	var r := 0.0
	var wind := 0.0
	var _t := 0.0

	func _process(d: float) -> void:
		_t += d
		queue_redraw()

	func _arc(o: Vector2, a: float, b: float, c: Color) -> void:
		draw_arc(o, 218, a * SPREAD - PI / 2.0, b * SPREAD - PI / 2.0, 28, c, 30, true)

	func _draw() -> void:
		draw_style_box(UI.box(Color(0.055, 0.095, 0.17, 0.72), 44), Rect2(Vector2.ZERO, size))
		var o := Vector2(size.x * 0.5, 274)
		_arc(o, -1.0, -Sim.CRASH, Color("#e5523f"))
		_arc(o, Sim.CRASH, 1.0, Color("#e5523f"))
		_arc(o, -Sim.CRASH, -Sim.CLEAN, Color("#f2b632"))
		_arc(o, Sim.CLEAN, Sim.CRASH, Color("#f2b632"))
		_arc(o, -Sim.CLEAN, Sim.CLEAN, Color("#46c983"))
		var turn := clampf(r, -1.0, 1.0) * SPREAD
		var tip := o + Vector2(sin(turn), -cos(turn)) * 218.0
		draw_circle(tip, 27, Color.WHITE, true, -1.0, true)
		draw_circle(tip, 20, color, true, -1.0, true)
		_man(o + Vector2(0, -62), turn)
		if absf(wind) > 0.15:
			_arrows(signf(wind), absf(wind))

	## In profile, flying to the right.
	func _man(at: Vector2, turn: float) -> void:
		draw_set_transform(at, turn)
		draw_line(Vector2(-92, 42), Vector2(88, 34), color, 11, true)
		draw_line(Vector2(88, 34), Vector2(108, 22), color, 11, true)
		draw_circle(Vector2(-14, 8), 32, UI.SNOW, true, -1.0, true)
		draw_circle(Vector2(18, -26), 25, UI.SNOW, true, -1.0, true)
		draw_line(Vector2(-2, -6), Vector2(-58, -20), color, 11, true)
		draw_circle(Vector2(46, -54), 20, UI.SNOW, true, -1.0, true)
		draw_colored_polygon(PackedVector2Array([Vector2(62, -60), Vector2(94, -48), Vector2(62, -46)]), Color("#f08a35"))
		draw_circle(Vector2(53, -60), 3.5, UI.INK, true, -1.0, true)
		draw_line(Vector2(24, -66), Vector2(50, -82), color, 17, true)
		draw_set_transform(Vector2.ZERO)

	## Which way the wind turns the jumper.
	func _arrows(side: float, power: float) -> void:
		var x := size.x * 0.5 - side * 318.0
		var c := Color("#bfe6ff", clampf(power * 1.6, 0.3, 1.0))
		for i in 3:
			var q := fposmod(_t * 1.8 + i / 3.0, 1.0)
			var p := Vector2(x + side * (q - 0.5) * 84.0, 100 + i * 44)
			var long := 26.0 + 34.0 * power
			draw_line(p - Vector2(side * long, 0), p, c, 9, true)
			draw_line(p, p + Vector2(-side * 18, -16), c, 9, true)
			draw_line(p, p + Vector2(-side * 18, 16), c, 9, true)
		draw_string(UI.font(), Vector2(x - 60, 66), Locale.t("Wind"), HORIZONTAL_ALIGNMENT_CENTER, 120, 36, c)
