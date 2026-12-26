extends Control
## How to jump, one moving picture and one short line at a time.

const STEPS := [
	["Losfahren", "Reiss das Handy hoch, dann geht es los", "🎿"],
	["Abspringen", "An der Kante reisst du es nochmals hoch", "🚀"],
	["Fliegen", "Kippe das Handy sanft gegen den Wind", "🌬️"],
	["Landen", "Gerade landen gibt gute Noten von den Schafen", "🐑"],
]
const BOX := Vector2(1500, 700)
const SKIN := Color("#f2c49b")
const ICE := Color("#dcebf1")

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
	_line.position = Vector2(50, 580)
	add_child(_line)
	show_step(0)


func show_step(i: int) -> void:
	step = i
	_t = 0.0
	UI.set_fit(_head, "%d. %s" % [i + 1, Locale.t(STEPS[i][0])], 100)
	UI.set_fit(_line, Locale.t(STEPS[i][1]), 56)
	UI.bump(_head, 1.08)


func _process(d: float) -> void:
	_t += d
	queue_redraw()


func _draw() -> void:
	draw_style_box(UI.box(Color(0.055, 0.095, 0.17, 0.88), 44), Rect2(Vector2.ZERO, BOX))
	var k := fmod(_t, 2.2) / 2.2
	match step:
		0: _start(k)
		1: _lip(k)
		2: _fly()
		3: _land(k)
	for i in STEPS.size():
		draw_circle(Vector2(BOX.x / 2.0 + (i - 1.5) * 38.0, 680), 9, UI.HONEY if i == step else Color(UI.SNOW, 0.3), true, -1.0, true)


## A hand holding the phone upright; `up` 0..1 is the jerk, `turn` the tilt.
func _hand(at: Vector2, up: float, turn := 0.0) -> void:
	var p := at + Vector2(0, -150.0 * up)
	draw_set_transform(p, turn)
	draw_line(Vector2(20, 60), Vector2(60, 260), Color("#c43f2c"), 62, true)
	draw_style_box(UI.box(Color("#0c1220"), 26, 0, false), Rect2(-70, -120, 140, 240))
	draw_style_box(UI.box(Color("#24385c"), 18, 0, false), Rect2(-60, -108, 120, 216))
	draw_line(Vector2(-64, 70), Vector2(66, 62), SKIN, 40, true)
	draw_circle(Vector2(56, 28), 23, SKIN, true, -1.0, true)
	draw_set_transform(Vector2.ZERO)
	if up > 0.1 and up < 0.98:
		for i in 3:
			var x := at.x - 60.0 + i * 60.0
			draw_line(Vector2(x, p.y + 150), Vector2(x, p.y + 220), Color(UI.HONEY, 0.8), 10, true)


func _man(at: Vector2, turn: float) -> void:
	draw_set_transform(at, turn)
	draw_line(Vector2(-92, 46), Vector2(94, 46), UI.EMBER, 11, true)
	draw_line(Vector2(94, 46), Vector2(114, 34), UI.EMBER, 11, true)
	draw_circle(Vector2(-10, 12), 34, UI.SNOW, true, -1.0, true)
	draw_circle(Vector2(8, -26), 26, UI.SNOW, true, -1.0, true)
	draw_circle(Vector2(24, -60), 21, UI.SNOW, true, -1.0, true)
	draw_colored_polygon(PackedVector2Array([Vector2(42, -66), Vector2(74, -56), Vector2(42, -52)]), Color("#f08a35"))
	draw_circle(Vector2(32, -66), 3.5, UI.INK, true, -1.0, true)
	draw_line(Vector2(6, -76), Vector2(36, -84), UI.EMBER, 17, true)
	draw_set_transform(Vector2.ZERO)


func _start(k: float) -> void:
	_hand(Vector2(380, 390), smoothstep(0.25, 0.38, k) * (1.0 - smoothstep(0.85, 1.0, k)))
	draw_line(Vector2(700, 210), Vector2(1400, 540), ICE, 16, true)
	var go := pow(smoothstep(0.32, 1.0, k), 1.5)
	_man(Vector2(790, 200).lerp(Vector2(1330, 455), go), 0.44)


func _lip(k: float) -> void:
	_hand(Vector2(380, 390), smoothstep(0.42, 0.53, k) * (1.0 - smoothstep(0.88, 1.0, k)))
	draw_line(Vector2(660, 260), Vector2(1010, 400), ICE, 16, true)
	draw_line(Vector2(1010, 400), Vector2(1010, 520), Color(ICE, 0.5), 10, true)
	draw_circle(Vector2(1010, 400), 19, Color("#4dff9a") if k > 0.42 else Color("#ff3a2e"), true, -1.0, true)
	if k < 0.45:
		_man(Vector2(700, 215).lerp(Vector2(985, 330), pow(k / 0.45, 1.5)), 0.36)
	else:
		var q := (k - 0.45) / 0.55
		_man(Vector2(985 + 400 * q, 330 - 260 * q + 230 * q * q), lerpf(-0.3, 0.1, q))


func _fly() -> void:
	# first the wind turns him, then the phone turns him back
	var w := sin(_t * 1.45)
	var hold := smoothstep(0.35, 0.9, absf(w)) * signf(w)
	_hand(Vector2(380, 370), 0.0, -hold * 0.45)
	_man(Vector2(1080, 350), (w - hold * 0.9) * 0.6)
	var s := signf(w)
	for i in 3:
		var x := 1080.0 - s * 230.0 + s * (fposmod(_t * 1.6 + i / 3.0, 1.0) - 0.5) * 100.0
		var y := 230.0 + i * 60.0
		var c := Color("#bfe6ff", absf(w))
		draw_line(Vector2(x - s * 60, y), Vector2(x, y), c, 10, true)
		draw_line(Vector2(x, y), Vector2(x - s * 20, y - 18), c, 10, true)
		draw_line(Vector2(x, y), Vector2(x - s * 20, y + 18), c, 10, true)


func _land(k: float) -> void:
	draw_line(Vector2(120, 330), Vector2(520, 500), ICE, 16, true)
	draw_line(Vector2(520, 500), Vector2(760, 510), ICE, 16, true)
	if k < 0.4:
		_man(Vector2(140, 170).lerp(Vector2(400, 385), k / 0.4), 0.1 + k * 0.7)
	else:
		_man(Vector2(400, 385).lerp(Vector2(690, 450), smoothstep(0.4, 0.9, k)), 0.4 * (1.0 - smoothstep(0.45, 0.65, k)))
	for i in 3:
		var pop := smoothstep(0.55 + i * 0.09, 0.62 + i * 0.09, k)
		var at := Vector2(930 + i * 190, 440)
		draw_circle(at, 56, UI.SNOW, true, -1.0, true)
		draw_circle(at + Vector2(0, 12), 34, Color("#2a2534"), true, -1.0, true)
		for q in [-1.0, 1.0]:
			draw_circle(at + Vector2(q * 13, 4), 8, Color.WHITE, true, -1.0, true)
			draw_circle(at + Vector2(q * 13, 5), 3.5, UI.INK, true, -1.0, true)
		if pop > 0.0:
			draw_style_box(UI.box(UI.HONEY, 16, 0, false), Rect2(at + Vector2(-54, -70 - 110 * pop), Vector2(108, 96)))
			draw_string(UI.font(), at + Vector2(-54, 0 - 110 * pop), ["8", "9", "10"][i], HORIZONTAL_ALIGNMENT_CENTER, 108, 68, UI.INK)
