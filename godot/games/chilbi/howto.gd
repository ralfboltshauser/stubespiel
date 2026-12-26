extends Control
## How to play, one step at a time: a moving picture and one short line.

const STEPS := [
	["Zielen", "Zieh den Strich auf dem Handy auf dein Ziel"],
	["Werfen", "Halte den Knopf und schwing den Arm nach vorne"],
	["Punkte", "Jede umgeworfene Büchse zählt. Alle weg: +5!"],
]
const BOX := Vector2(1500, 700)
const SKIN := Color("#f2c49b")
const TINS := [Color("#d9402f"), Color("#2f7d5b"), Color("#2f6fc0"), Color("#e8a02c")]

var step := 0
var _t := 0.0
var _head: Label
var _line: Label


func _ready() -> void:
	size = BOX
	custom_minimum_size = BOX
	mouse_filter = MOUSE_FILTER_IGNORE
	_head = UI.fit_label("", Vector2(1400, 120), 100)
	_head.position = Vector2(50, 24)
	add_child(_head)
	_line = UI.fit_label("", Vector2(1400, 84), 56, UI.HONEY)
	_line.position = Vector2(50, 586)
	add_child(_line)
	show_step(0)


func show_step(i: int) -> void:
	step = i
	_t = 0.0
	var heading := Locale.t(STEPS[i][0])
	UI.set_fit(_head, "%d. %s" % [i + 1, heading] if i < 2 else heading, 100)
	UI.set_fit(_line, Locale.t(STEPS[i][1]), 56)
	UI.bump(_head, 1.08)


func _process(d: float) -> void:
	_t += d
	queue_redraw()


func _draw() -> void:
	draw_style_box(UI.box(Color(0.055, 0.095, 0.17, 0.86), 44), Rect2(Vector2.ZERO, BOX))
	match step:
		0: _aim()
		1: _swing()
		2: _score()
	draw_set_transform(Vector2.ZERO)
	for i in STEPS.size():
		draw_circle(Vector2(BOX.x / 2.0 + (i - 1) * 38.0, 688), 9, UI.HONEY if i == step else Color(UI.SNOW, 0.3), true, -1.0, true)


func _tin(at: Vector2, s: float, c: Color, turn := 0.0) -> void:
	draw_set_transform(at, turn, Vector2.ONE * s)
	draw_style_box(UI.box(Color("#c9ced8"), 7, 0, false), Rect2(-31, -38, 62, 76))
	draw_rect(Rect2(-31, -27, 62, 54), c)
	draw_circle(Vector2.ZERO, 19, Color("#fff0cf"), true, -1.0, true)
	for x: float in [-7.0, 7.0]:
		draw_circle(Vector2(x, -4), 3, UI.INK, true, -1.0, true)
	draw_arc(Vector2(0, 1), 9, 0.3, PI - 0.3, 12, UI.INK, 2.5, true)
	draw_set_transform(Vector2.ZERO)


func _tower(at: Vector2, s: float, fly := 0.0) -> void:
	var n := 0
	for row in 3:
		for i in 3 - row:
			var p := Vector2((i - (2 - row) / 2.0) * 66.0, -row * 77.0 - 38.0)
			var away := Vector2(90.0 + 70.0 * row + 45.0 * n, -260.0 + 40.0 * n) * fly + Vector2(0, 620.0 * fly * fly)
			_tin(at + (p + away) * s, s, TINS[n % 4], fly * (3.0 + n))
			n += 1


func _phone(at: Vector2, s: Vector2, angle := 0.0) -> void:
	draw_set_transform(at, angle)
	draw_style_box(UI.box(Color("#0c1220"), 34, 0, false), Rect2(-s / 2.0 - Vector2(12, 12), s + Vector2(24, 24)))
	draw_style_box(UI.box(Color("#24385c"), 24, 0, false), Rect2(-s / 2.0, s))


func _aim() -> void:
	_tower(Vector2(1080, 480), 1.35)
	var x := 84.0 * sin(_t * 2.4) * (1.0 - smoothstep(2.2, 3.4, _t))
	# the same line on the TV, ending in a ring on the cans
	for i in 12:
		var u := i / 12.0
		draw_circle(Vector2(1080, 575).lerp(Vector2(1080 + x * 1.5, 425), u), lerpf(9, 5, u), UI.EMBER, true, -1.0, true)
	draw_arc(Vector2(1080 + x * 1.5, 412), 38, 0, TAU, 40, UI.EMBER, 9, true)
	_phone(Vector2(480, 365), Vector2(300, 400))
	draw_style_box(UI.box(Color("#dcebf1"), 18, 0, false), Rect2(-126, -186, 252, 270))
	for q: Array in [[70, "#3a78c9"], [47, "#eef4f6"], [26, "#d63a30"], [10, "#ffc93d"]]:
		draw_circle(Vector2(0, -100), q[0], Color(q[1]), true, -1.0, true)
	draw_line(Vector2(0, 74), Vector2(x, -100), UI.INK, 14, true)
	draw_line(Vector2(0, 74), Vector2(x, -100), UI.EMBER, 8, true)
	draw_circle(Vector2(x, -100), 15, UI.EMBER, true, -1.0, true)
	draw_style_box(UI.box(UI.EMBER, 24, 0, false), Rect2(-120, 106, 240, 66))
	var f := Vector2(x + 14, -20)
	draw_line(f, f + Vector2(46, 92), SKIN, 44, true)
	draw_circle(f, 22, SKIN, true, -1.0, true)


func _swing() -> void:
	var k := fmod(_t, 2.2) / 2.2
	# back, then quickly forward, then hold
	var a := lerpf(0.15, 0.85, smoothstep(0.0, 0.38, k)) if k < 0.4 else lerpf(0.85, -1.15, smoothstep(0.4, 0.55, k))
	var shoulder := Vector2(420, 210)
	draw_circle(shoulder + Vector2(0, -34), 46, SKIN, true, -1.0, true)
	draw_line(shoulder + Vector2(0, 40), shoulder + Vector2(0, 210), Color("#e8553f"), 86, true)
	draw_line(shoulder + Vector2(-20, 220), shoulder + Vector2(-24, 340), Color("#2c3f66"), 38, true)
	draw_line(shoulder + Vector2(20, 220), shoulder + Vector2(26, 340), Color("#2c3f66"), 38, true)
	var way := Vector2(-sin(a), cos(a))
	var hand := shoulder + Vector2(0, 40) + way * 185.0
	draw_line(shoulder + Vector2(0, 40), hand, Color("#c43f2c"), 36, true)
	draw_circle(hand, 25, SKIN, true, -1.0, true)
	_phone(hand + way * 40.0, Vector2(42, 84), a)
	draw_style_box(UI.box(UI.EMBER, 8, 0, false), Rect2(-15, -34, 30, 20))
	draw_set_transform(Vector2.ZERO)
	var go := clampf((k - 0.5) / 0.2, 0.0, 1.0)
	_tower(Vector2(1130, 530), 1.1, clampf((k - 0.7) / 0.3, 0.0, 1.0))
	if k > 0.5 and k < 0.72:
		draw_circle(Vector2(lerpf(620, 1060, go), 400 - 70 * sin(go * PI)), 26, UI.SNOW, true, -1.0, true)


func _score() -> void:
	_tower(Vector2(430, 540), 1.5, clampf((fmod(_t, 4.4) - 1.0) / 1.1, 0.0, 1.0))
	var rows := [[Locale.t("Jede Büchse"), "+1"], [Locale.t("Alle abgeräumt"), "+5"], [Locale.t("Frecher Schneemann"), "+3"], [Locale.t("Letzte Runde"), Locale.t("doppelt")]]
	for i in 4:
		var y := 220.0 + i * 88.0
		draw_string(UI.font(), Vector2(790, y), rows[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 48, UI.SNOW)
		draw_string(UI.font(), Vector2(1240, y), rows[i][1], HORIZONTAL_ALIGNMENT_RIGHT, 200, 48, UI.HONEY)
