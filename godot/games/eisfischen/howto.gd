extends Control
## How to play, one step at a time: a moving picture and one short line.

const STEPS := [
	["1. Aussuchen", "Die Zahl sagt, was der Fisch wert ist", "🐟"],
	["2. Hochreissen", "Fisch unter deinem Loch? Handy hochreissen!", "🎣"],
	["3. Kurbeln", "Übers Handy reiben. Zieht der Fisch: loslassen!", "💪"],
	["Achtung, Robbi!", "Er beklaut, wer führt. Verjag ihn: hochreissen!", "🦭"],
]
const BOX := Vector2(1500, 700)
const SKIN := Color("#f2c49b")
const ICE := Color("#dcebf1")
const WATER := Color("#17506b")
const DARK := Color("#08202e")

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
	UI.set_fit(_head, Locale.t(STEPS[i][0]), 100)
	UI.set_fit(_line, Locale.t(STEPS[i][1]), 56)
	UI.bump(_head, 1.08)


func _process(d: float) -> void:
	_t += d
	queue_redraw()


func _draw() -> void:
	draw_style_box(UI.box(Color(0.055, 0.095, 0.17, 0.90), 44), Rect2(Vector2.ZERO, BOX))
	match step:
		0: _choose()
		1: _pull()
		2: _rub()
		3: _seal()
	for i in STEPS.size():
		draw_circle(Vector2(BOX.x / 2.0 + (i - 1.5) * 38.0, 688), 9, UI.HONEY if i == step else Color(UI.SNOW, 0.3), true, -1.0, true)


func _fish(at: Vector2, l: float, c: Color, worth := 0) -> void:
	var pts := PackedVector2Array()
	for i in 24:
		var a := TAU * i / 24.0
		pts.append(at + Vector2(cos(a) * l * 0.5, sin(a) * l * 0.17))
	draw_colored_polygon(pts, c)
	var w := sin(_t * 9.0) * l * 0.05
	draw_colored_polygon(PackedVector2Array([at + Vector2(-l * 0.40, 0), at + Vector2(-l * 0.66, -l * 0.17 + w), at + Vector2(-l * 0.66, l * 0.17 + w)]), c)
	if worth > 0:
		draw_circle(at, 34, Color("#ffc93d") if worth > 4 else UI.SNOW, true, -1.0, true)
		draw_string(UI.font(), at + Vector2(-40, 15), str(worth), HORIZONTAL_ALIGNMENT_CENTER, 80, 42, UI.INK)


## Water below, ice on top with a hole at x; `dip` pulls the float under.
func _lake(o: Rect2, hole: float, dip: float) -> void:
	draw_style_box(UI.box(WATER, 26, 0, false), o)
	draw_rect(Rect2(o.position.x, o.position.y, hole - 70 - o.position.x, 40), ICE)
	draw_rect(Rect2(hole + 70, o.position.y, o.end.x - hole - 70, 40), ICE)
	var f := Vector2(hole, o.position.y + 14 + dip * 40)
	draw_line(f, Vector2(hole, 150), Color(UI.SNOW, 0.8), 3, true)
	draw_circle(f, 20, UI.SNOW, true, -1.0, true)
	draw_circle(f + Vector2(0, -7), 17, UI.EMBER, true, -1.0, true)


func _phone(at: Vector2, s: Vector2) -> void:
	draw_style_box(UI.box(Color("#0c1220"), 34, 0, false), Rect2(at - s / 2.0 - Vector2(12, 12), s + Vector2(24, 24)))
	draw_style_box(UI.box(Color("#24385c"), 24, 0, false), Rect2(at - s / 2.0, s))


func _choose() -> void:
	_lake(Rect2(110, 270, 1280, 290), 1000, 0.0)
	var k := _t * 95.0
	_fish(Vector2(620 + k, 420), 130, DARK, 2)
	_fish(Vector2(180 + k * 1.5, 440), 300, DARK, 8)


func _pull() -> void:
	var k := fmod(_t, 2.6)
	var up := smoothstep(1.3, 1.5, k)
	_lake(Rect2(110, 270, 820, 290), 560, (1.0 - up) * smoothstep(0.8, 1.0, k))
	if up < 0.5:
		_fish(Vector2(minf(560, 200 + k * 320), 420), 230, DARK, 4)
	else:
		_fish(Vector2(560, lerpf(420, 210, smoothstep(1.4, 1.8, k))), 230, Color("#c9a58c"), 4)
	var y := 440.0 - 170.0 * up
	draw_line(Vector2(1180, y + 60), Vector2(1240, 580), Color("#c43f2c"), 50, true)
	_phone(Vector2(1180, y), Vector2(110, 190))
	draw_circle(Vector2(1180, y + 70), 40, SKIN, true, -1.0, true)
	if up > 0.0:
		for i in 3:
			draw_line(Vector2(1300 + i * 26, 470), Vector2(1300 + i * 26, 470 - 190 * up), Color(UI.HONEY, 0.8), 9, true)


func _rub() -> void:
	var k := fmod(_t, 3.6)
	var pulls := k > 2.1
	_phone(Vector2(400, 370), Vector2(240, 380))
	var f := Vector2(400 + sin(_t * 14.0) * 62.0, 380) if not pulls else Vector2(560, 440)
	draw_line(f, f + Vector2(46, 92), SKIN, 44, true)
	draw_circle(f, 22, SKIN, true, -1.0, true)
	draw_style_box(UI.box(Color("#d8432e") if pulls else UI.HONEY, 26, 0, false), Rect2(740, 200, 600, 120))
	draw_string(UI.font(), Vector2(740, 280), Locale.t("LOSLASSEN!") if pulls else Locale.t("KURBELN!"), HORIZONTAL_ALIGNMENT_CENTER, 600, 66, UI.SNOW if pulls else UI.INK)
	_fish(Vector2(1040 + (sin(_t * 30.0) * 12.0 if pulls else 0.0), 440), 330, Color("#7d9a5a"), 8)


func _seal() -> void:
	var k := fmod(_t, 3.4)
	var up := smoothstep(0.3, 0.7, k) * (1.0 - smoothstep(2.0, 2.2, k))
	_lake(Rect2(110, 330, 1280, 230), 750, 0.0)
	var o := Vector2(750, 480 - 190 * up)
	draw_style_box(UI.box(Color("#76879a"), 70, 0, false), Rect2(o.x - 68, o.y - 80, 136, 240))
	for x: float in [-1.0, 1.0]:
		draw_circle(o + Vector2(x * 28, -28), 12, Color("#0b0f16"), true, -1.0, true)
		draw_circle(o + Vector2(x * 18, 14), 24, Color("#c5ced6"), true, -1.0, true)
		draw_circle(o + Vector2(x * 28 + 4, -32), 4, Color.WHITE, true, -1.0, true)
	draw_circle(o + Vector2(0, 0), 13, Color("#10151d"), true, -1.0, true)
	if up > 0.5:
		_fish(o + Vector2(0, 40), 150, Color("#c9a58c"))
	draw_rect(Rect2(620, 346, 60, 24), ICE)
	if k > 1.7 and k < 2.4:
		draw_string(UI.font(), Vector2(950, 280), Locale.t("Husch!"), HORIZONTAL_ALIGNMENT_LEFT, -1, 90, UI.HONEY)
