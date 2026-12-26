extends Control
## One player's sheep, drawn in code. `position` is the point on the ground
## between its feet. The scarf has the player's color, the avatar sits on the wool.

const WOOL := Color("#fbf6ea")
const SHADE := Color("#d9dbe6")
const FACE := Color("#3b3444")

var pid := ""
var world: Control  # with the 3D stage: a real sheep stands here, only the bubble is drawn
var _body: Node3D
var _turn := 1.0
var facing := 1.0
var asleep := false:
	set(v):
		asleep = v
		queue_redraw()
var thinking := false:
	set(v):
		thinking = v
		queue_redraw()
var ready_mark := false:
	set(v):
		ready_mark = v
		queue_redraw()
var _hop := 0.0
var _walk := 0.0
var _phase := randf() * TAU
var _tag: Label
var _walk_tween: Tween


func setup(p_pid: String, p_world: Control = null) -> void:
	pid = p_pid
	world = p_world
	mouse_filter = MOUSE_FILTER_IGNORE
	facing = [-1.0, 1.0].pick_random()


## Name on the snow under the sheep; `room` is the width it may use.
func add_tag(text: String, room: float) -> void:
	_tag = UI.fit_label(text, Vector2(room, 46), 36, UI.SNOW, 28)
	_tag.add_theme_constant_override("outline_size", 10)
	_tag.add_theme_color_override("font_outline_color", UI.NIGHT)
	_tag.position = Vector2(-room / 2.0, 14)
	add_child(_tag)


func drop_tag() -> void:
	if _tag:
		UI.pop_out(_tag)
		_tag = null


func hop(height := 46.0) -> void:
	var t := create_tween()
	t.tween_property(self, "_hop", height, 0.17).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(self, "_hop", 0.0, 0.17).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_property(self, "_hop", height * 0.35, 0.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(self, "_hop", 0.0, 0.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func walk_to(to: Vector2, sec: float, scale_to := 1.0) -> void:
	if absf(to.x - position.x) > 8.0:
		facing = signf(to.x - position.x)
	if _walk_tween:
		_walk_tween.kill()
	_walk_tween = create_tween().set_parallel()
	_walk_tween.tween_property(self, "position", to, sec).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_walk_tween.tween_property(self, "scale", Vector2.ONE * scale_to, sec)
	_walk_tween.tween_property(self, "_walk", 1.0, 0.12)
	_walk_tween.tween_property(self, "_walk", 0.0, 0.15).set_delay(maxf(0.0, sec - 0.15))


func _process(dt: float) -> void:
	_phase += dt * (13.0 if _walk > 0.05 else 1.7)
	z_index = clampi(int(position.y / 10.0), 0, 200)
	queue_redraw()
	if world:
		_stand(dt)


func _stand(dt: float) -> void:
	if _body == null:
		_body = world.sheep(Room.color_of(pid))
	_turn = lerpf(_turn, facing, 1.0 - exp(-dt * 9.0))
	var up := (_hop + absf(sin(_phase)) * 10.0 * _walk) * scale.y
	var k := scale.y * (0.9 + 0.25 * clampf((position.y - 500.0) / 500.0, 0.0, 1.0))
	world.stand(_body, get_global_transform().origin, 150.0 * k * get_parent().modulate.a, 1.72, up)
	var s := _body.scale.x
	var breathe := 1.0 + 0.012 * sin(_phase) * (1.0 - _walk)
	# the model looks to the left; walking right it is turned the other way round
	_body.basis = Basis.from_euler(Vector3(0, lerpf(0.0, 1.25, (_turn + 1.0) / 2.0), sin(_phase) * 0.07 * _walk)).scaled(Vector3(s, s * breathe * (0.74 if asleep else 1.0), s))


func _exit_tree() -> void:
	if _body and is_instance_valid(_body):
		_body.queue_free()
		_body = null


## Tick, dots or snoring over the back, and the player's face beside it.
func _bubble() -> void:
	var top := Vector2(0, -172 - _hop)
	if asleep:
		draw_string(UI.font(), top + Vector2(-30, -fmod(_phase * 3.0, 14.0)), "z z z", HORIZONTAL_ALIGNMENT_LEFT, -1, 36, UI.SNOW)
		return
	draw_circle(top, 34, UI.SNOW, true, -1.0, true)
	draw_circle(top, 30, Room.color_of(pid), true, -1.0, true)
	UI.draw_emoji(self, str(Room.p(pid).get("avatar", "🙂")), top, 38)
	if ready_mark:
		var b := top + Vector2(25, 22)
		draw_circle(b, 17, UI.SNOW, true, -1.0, true)
		draw_circle(b, 14.5, Color("#2c7a52"), true, -1.0, true)
		draw_polyline([b + Vector2(-7, 0), b + Vector2(-2, 5), b + Vector2(7, -6)], UI.SNOW, 4.5, true)
	elif thinking:
		draw_style_box(UI.box(Color(UI.SNOW, 0.94), 20, 0, false), Rect2(top + Vector2(22, -50), Vector2(76, 40)))
		for i in 3:
			draw_circle(top + Vector2(42 + i * 18, -30 + sin(_phase * 2.4 - i * 0.9) * 3.5), 5.5, UI.MIST, true, -1.0, true)


func _draw() -> void:
	if world:
		_bubble()
		return
	var f := facing
	draw_set_transform(Vector2(0, 0), 0.0, Vector2(1.0, 0.26))
	draw_circle(Vector2.ZERO, 74.0 - _hop * 0.25, Color(0.03, 0.06, 0.15, 0.30), true, -1.0, true)
	var lift := _hop + absf(sin(_phase)) * 9.0 * _walk
	var breathe := sin(_phase) * 1.5 * (1.0 - _walk)
	var tilt := sin(_phase) * 0.05 * _walk
	draw_set_transform(Vector2(0, -lift), tilt, Vector2.ONE)
	var down := 22.0 if asleep else 0.0
	if not asleep:
		for i in 4:
			var x: float = [-40.0, -20.0, 22.0, 42.0][i]
			var sw := sin(_phase + i * PI * 0.5) * 9.0 * _walk
			draw_line(Vector2(x, -34), Vector2(x + sw, -3), FACE, 11.0, true)
			draw_circle(Vector2(x + sw, -4), 6.5, FACE, true, -1.0, true)
	var c := Vector2(0, -70 + down)
	# wool: a shaded ring of tufts, then the light body
	for i in 12:
		var a := i * TAU / 12.0
		draw_circle(c + Vector2(cos(a) * 53, sin(a) * (34 + breathe) + 5), 23, SHADE, true, -1.0, true)
	for i in 12:
		var a := i * TAU / 12.0
		draw_circle(c + Vector2(cos(a) * 52, sin(a) * (33 + breathe) - 1), 22, WOOL, true, -1.0, true)
	draw_circle(c, 48, WOOL, true, -1.0, true)
	draw_circle(c + Vector2(-f * 72, -2), 12, WOOL, true, -1.0, true)
	# scarf and head
	var h := c + Vector2(f * 66, -26 + (20.0 if asleep else sin(_phase * 0.5) * 3.0))
	var col := Room.color_of(pid)
	draw_line(h + Vector2(-f * 14, 24), h + Vector2(f * 14, 30), col.darkened(0.18), 19.0, true)
	draw_line(h + Vector2(-f * 15, 21), h + Vector2(f * 15, 27), col, 15.0, true)
	draw_line(h + Vector2(-f * 8, 28), h + Vector2(-f * 13, 56), col, 13.0, true)
	for s in [-1.0, 1.0]:  # ears
		draw_line(h + Vector2(s * 16, -8), h + Vector2(s * 33, 1), FACE.lightened(0.12), 12.0, true)
	draw_circle(h + Vector2(0, -3), 23, FACE, true, -1.0, true)
	draw_circle(h + Vector2(f * 4, 10), 18, FACE, true, -1.0, true)
	for q in [Vector2(-13, -23), Vector2(0, -29), Vector2(13, -23)]:
		draw_circle(h + q, 11, WOOL, true, -1.0, true)
	var blink := fmod(_phase, 7.0) < 0.22 or asleep
	for s in [-1.0, 1.0]:
		var e := h + Vector2(f * 4 + s * 9, -3)
		if blink:
			draw_line(e + Vector2(-5, 0), e + Vector2(5, 0), WOOL, 3.0, true)
		else:
			draw_circle(e, 6.5, Color.WHITE, true, -1.0, true)
			draw_circle(e + Vector2(f * 1.5, 1), 3.4, Color("#17141d"), true, -1.0, true)
	draw_circle(h + Vector2(f * 5 - 4, 15), 1.8, Color("#e79aa7"), true, -1.0, true)
	draw_circle(h + Vector2(f * 5 + 4, 15), 1.8, Color("#e79aa7"), true, -1.0, true)
	UI.draw_emoji(self, str(Room.p(pid).get("avatar", "🙂")), c + Vector2(-f * 12, 4), 60)
	# bubble over the head
	var b := c + Vector2(-f * 6, -86)
	if asleep:
		draw_string(UI.font(), h + Vector2(f * 20 - 20, -46 - fmod(_phase * 3.0, 14.0)), "z z z", HORIZONTAL_ALIGNMENT_LEFT, -1, 34, UI.SNOW)
	elif ready_mark:
		draw_circle(b, 25, Color("#2c7a52"), true, -1.0, true)
		draw_polyline([b + Vector2(-11, 0), b + Vector2(-3, 9), b + Vector2(12, -9)], UI.SNOW, 6.5, true)
	elif thinking:
		draw_style_box(UI.box(Color(UI.SNOW, 0.92), 22, 0, false), Rect2(b - Vector2(42, 22), Vector2(84, 44)))
		for i in 3:
			draw_circle(b + Vector2(-20 + i * 20, sin(_phase * 2.4 - i * 0.9) * 4.0), 6, UI.MIST, true, -1.0, true)
	draw_set_transform(Vector2.ZERO)
