extends Control
## How to play, one step at a time: a moving picture and one short line.

const STEPS := [
	["Zielen", "Zieh den Strich auf dem Handy auf dein Ziel"],
	["Schwingen", "Halte den Knopf und schwing den Arm nach vorne"],
	["Reiben", "Reib übers Handy, dann rutscht dein Stein weiter"],
	["Punkte", "Je näher an der Mitte, desto besser. Kickt die anderen raus!"],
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
	_line.position = Vector2(50, 586)
	add_child(_line)
	show_step(0)


func show_step(i: int) -> void:
	step = i
	_t = 0.0
	var heading := Locale.t(STEPS[i][0])
	UI.set_fit(_head, "%d. %s" % [i + 1, heading] if i < 3 else heading, 100)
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
		2: _rub()
		3: _score()
	for i in STEPS.size():
		draw_circle(Vector2(BOX.x / 2.0 + (i - 1.5) * 38.0, 688), 9, UI.HONEY if i == step else Color(UI.SNOW, 0.3), true, -1.0, true)


func _house(at: Vector2, r: float) -> void:
	for q: Array in [[1.0, "#3a78c9"], [0.7, "#eef4f6"], [0.4, "#d63a30"], [0.16, "#ffc93d"]]:
		draw_circle(at, r * q[0], Color(q[1]), true, -1.0, true)


func _stone(at: Vector2, r: float, c: Color) -> void:
	draw_circle(at + Vector2(0, 5), r, Color(0, 0, 0, 0.25), true, -1.0, true)
	draw_circle(at, r, Color("#5b6679"), true, -1.0, true)
	draw_circle(at, r * 0.62, c, true, -1.0, true)


## Phone standing on `at` (its middle), turned by `angle`.
func _phone(at: Vector2, s: Vector2, angle := 0.0) -> void:
	draw_set_transform(at, angle)
	draw_style_box(UI.box(Color("#0c1220"), 34, 0, false), Rect2(-s / 2.0 - Vector2(12, 12), s + Vector2(24, 24)))
	draw_style_box(UI.box(Color("#24385c"), 24, 0, false), Rect2(-s / 2.0, s))


func _finger(at: Vector2) -> void:
	draw_circle(at, 34, Color(1, 1, 1, 0.35), true, -1.0, true)
	draw_line(at, at + Vector2(46, 92), SKIN, 44, true)
	draw_circle(at, 22, SKIN, true, -1.0, true)


func _aim() -> void:
	var o := Vector2(750, 365)
	_phone(o, Vector2(300, 400))
	draw_style_box(UI.box(ICE, 18, 0, false), Rect2(-126, -186, 252, 270))
	_house(Vector2(0, -100), 70)
	# left, right, and back to the middle
	var x := 84.0 * sin(_t * 2.4) * (1.0 - smoothstep(2.2, 3.4, _t))
	draw_line(Vector2(0, 74), Vector2(x, -100), UI.INK, 14, true)
	draw_line(Vector2(0, 74), Vector2(x, -100), UI.EMBER, 8, true)
	draw_circle(Vector2(x, -100), 15, UI.EMBER, true, -1.0, true)
	draw_style_box(UI.box(UI.EMBER, 24, 0, false), Rect2(-120, 106, 240, 66))
	_finger(Vector2(x + 14, -20))
	draw_set_transform(Vector2.ZERO)


func _swing() -> void:
	var k := fmod(_t, 2.0) / 2.0
	# back, then quickly forward, then hold
	var a := lerpf(0.15, 0.85, smoothstep(0.0, 0.38, k)) if k < 0.4 else lerpf(0.85, -1.15, smoothstep(0.4, 0.58, k))
	var shoulder := Vector2(600, 210)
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
	if k > 0.42 and k < 0.75:
		draw_arc(shoulder + Vector2(0, 40), 260, PI / 2.0 - 0.75, PI / 2.0 + 0.7, 40, Color(UI.HONEY, 0.7 * (1.0 - (k - 0.42) * 3.0)), 12, true)
	# the stone leaves with the swing
	draw_line(Vector2(690, 556), Vector2(1330, 556), ICE, 14, true)
	var go := smoothstep(0.52, 1.0, k)
	var s := Vector2(735 + 500 * go, 520)
	draw_style_box(UI.box(Color("#5b6679"), 20, 0, false), Rect2(s - Vector2(42, 12), Vector2(84, 40)))
	draw_style_box(UI.box(UI.EMBER, 9, 0, false), Rect2(s - Vector2(18, 32), Vector2(44, 18)))


func _rub() -> void:
	_phone(Vector2(420, 365), Vector2(250, 400))
	draw_style_box(UI.box(ICE, 18, 0, false), Rect2(-105, -170, 210, 330))
	_finger(Vector2(sin(_t * 13.0) * 62.0, 0))
	draw_set_transform(Vector2.ZERO)
	draw_style_box(UI.box(ICE, 30, 0, false), Rect2(660, 240, 720, 250))
	_house(Vector2(1220, 365), 112)
	var k := fmod(_t, 4.0) / 4.0
	var x := lerpf(730.0, 1220.0, 1.0 - pow(1.0 - minf(k * 1.25, 1.0), 2.0))
	for i in 6:  # polished track in front of the stone
		if k < 0.8:
			draw_circle(Vector2(x + 62 + i * 17, 365 + sin(_t * 26.0 + i) * 24.0), 5, Color("#7fb4d6"), true, -1.0, true)
	_stone(Vector2(x, 365), 36, UI.EMBER)


func _score() -> void:
	var o := Vector2(530, 365)
	_house(o, 200)
	var k := clampf(fmod(_t, 4.4) - 0.9, 0.0, 1.0)
	var hit := smoothstep(0.35, 1.0, k)
	_stone(o + Vector2(150 + 190 * hit, -10 - 110 * hit), 34, Color("#3f8de8"))
	_stone(o + Vector2(lerpf(-300, 92, smoothstep(0.0, 0.4, k)), 12), 34, UI.EMBER)
	var rows := [["#ffc93d", Locale.t("Mitte: 10")], ["#d63a30", Locale.t("Rot: 6")], ["#eef4f6", Locale.t("Weiss: 4")], ["#3a78c9", Locale.t("Blau: 2")]]
	for i in 4:
		var y := 192.0 + i * 62.0
		draw_circle(Vector2(960, y), 21, Color(rows[i][0]), true, -1.0, true)
		draw_string(UI.font(), Vector2(1004, y + 16), rows[i][1], HORIZONTAL_ALIGNMENT_LEFT, -1, 46, UI.SNOW)
	draw_string(UI.font(), Vector2(940, 466), Locale.t("Am nächsten: +5"), HORIZONTAL_ALIGNMENT_LEFT, -1, 46, UI.HONEY)
	draw_string(UI.font(), Vector2(940, 530), Locale.t("Rausgekickt: +2"), HORIZONTAL_ALIGNMENT_LEFT, -1, 46, UI.HONEY)
