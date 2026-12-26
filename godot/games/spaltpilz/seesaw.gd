extends Control
## A spotted mushroom holds up the two halves of the balance.
const YES := Color("#08756b")
const NO := Color("#b7383d")
const WIDTH := 770.0
var plank := Control.new()
var counts := [0, 0]
var labels: Array[Label] = []
var tilt: Tween


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	add_child(plank)
	plank.draw.connect(_plank)
	for i in 2:
		var l := UI.fit_label("", Vector2(740, 66), 46)
		l.position = Vector2(-760 if i == 0 else 20, -33)
		plank.add_child(l)
		labels.append(l)
		_set_count(i)


func _draw() -> void:
	draw_style_box(UI.box(Color("#eed4a2"), 38), Rect2(-43, 20, 86, 112))
	draw_style_box(UI.box(UI.SNOW, 32, 0, false), Rect2(-34, 50, 68, 79))
	for q in [-1, 1]:
		draw_circle(Vector2(q * 16, 93), 5, UI.INK, true, -1, true)
	draw_arc(Vector2(0, 98), 10, 0.25, PI - 0.25, 16, UI.INK, 4, true)
	draw_style_box(UI.box(Color("#902d34"), 38, 0, false), Rect2(-116, 1, 232, 76))
	draw_style_box(UI.box(Color("#ee5042"), 36, 0, false), Rect2(-116, -6, 232, 76))
	for q in [-2, -1, 0, 1, 2]:
		draw_circle(Vector2(q * 42, 56 if q % 2 == 0 else 48), 10 if q % 2 == 0 else 14, UI.SNOW, true, -1, true)


func _plank() -> void:
	plank.draw_style_box(UI.box(Color("#672e1d"), 36), Rect2(-785, -48, 1570, 108))
	plank.draw_style_box(UI.box(Color("#d68d50"), 36, 0, false), Rect2(-785, -52, 1570, 100))
	for i in 2:
		var rect := Rect2(-WIDTH if i == 0 else 4, -40, WIDTH - 4, 80)
		plank.draw_style_box(UI.box(YES if i == 0 else NO, 29, 0, false), rect)
	plank.draw_circle(Vector2.ZERO, 35, UI.WOOD, true, -1, true)
	plank.draw_circle(Vector2.ZERO, 27, UI.HONEY, true, -1, true)
	plank.draw_circle(Vector2(-6, -7), 10, UI.SNOW, true, -1, true)


func _set_count(side: int) -> void:
	var word := Locale.t("Ja") if side == 0 else Locale.t("Nein")
	labels[side].text = word if counts[0] + counts[1] == 0 else "%s    %d" % [word, counts[side]]


func land(pid: String, side: int) -> void:
	var avatar := UI.avatar(pid, 120)
	var sign_x := -1 if side == 0 else 1
	var n: int = counts[side]
	# Fill from the middle out. A sixth to ninth voter sits between two heads.
	var x: float = 390.0 + [0, 134, -134, 268, -268, 67, -67, 201, -201][n]
	var y := -112.0 - 112.0 * (n / 5)
	var target := Vector2(sign_x * x, y) - avatar.size / 2
	avatar.position = target - Vector2(0, 115)
	avatar.modulate.a = 0
	plank.add_child(avatar)
	var drop := avatar.create_tween().set_parallel()
	drop.tween_property(avatar, "modulate:a", 1, 0.14)
	drop.tween_property(avatar, "position", target, 0.31).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	counts[side] += 1
	for i in 2:
		_set_count(i)
	UI.bump(labels[side])
	if tilt:
		tilt.kill()
	tilt = create_tween()
	var angle := clampf((counts[1] - counts[0]) * 0.045, -0.112, 0.112)
	tilt.tween_property(plank, "rotation", angle, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
