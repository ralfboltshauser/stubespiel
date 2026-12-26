extends Control
## Everybody as a snowman on the ice of the 3D stage, with the name below. Has the
## same calls as the flat tiles of UI.roster(): set_done(pid), refresh().

var world: Control
var pids: Array = []
var feet := 895.0
var tall := 200.0
var tags := true
var done := {}


## The snowmen stand on the line `feet` and reach up to `top` at most.
func setup(p_world: Control, p_pids: Array, top: float, p_feet := 895.0, p_tags := true) -> void:
	world = p_world
	pids = p_pids.duplicate()
	feet = p_feet
	tags = p_tags
	size = UI.SIZE
	mouse_filter = MOUSE_FILTER_IGNORE
	tall = minf(minf(feet - top, 270.0), _step() * 1.3)


func _step() -> float:
	return minf(430.0, 1800.0 / maxf(1.0, pids.size()))


func at(i: int) -> Vector2:
	return Vector2(960.0 + (i - (pids.size() - 1) / 2.0) * _step(), feet)


func _process(_d: float) -> void:
	for i in pids.size():
		if not Room.p(pids[i]).is_empty():
			world.claim(pids[i], get_global_transform() * at(i), tall)


func set_done(pid: String, on := true) -> void:
	if on and not done.has(pid):
		world.cheer(pid)
	if on:
		done[pid] = true
	else:
		done.erase(pid)
	queue_redraw()


func refresh() -> void:
	queue_redraw()


func _draw() -> void:
	if not tags:
		return
	var f := UI.font()
	var two := pids.size() > 5
	var most := minf(_step() * (1.9 if two else 1.0) - 14.0, 420.0) - 92.0
	for i in pids.size():
		var pid: String = pids[i]
		if Room.p(pid).is_empty():
			continue
		var lit := done.has(pid)
		var here: bool = Room.p(pid).get("online", false) or lit
		var c := Room.color_of(pid).darkened(0.1)
		var fill := c if lit else Color(UI.NIGHT.lerp(c, 0.25), 0.92)
		var name_ := Room.name_of(pid)
		var s := 40
		while s > 32 and f.get_string_size(name_, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x > most:
			s -= 2
		var w := minf(f.get_string_size(name_, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x, most)
		var foot := at(i)
		var low := two and i % 2 == 1
		var box := Rect2(foot.x - (w + 92.0) / 2.0, foot.y + (84.0 if low else 12.0), w + 92.0, 64.0)
		if low:
			draw_line(foot + Vector2(0, 14), foot + Vector2(0, 86), Color(c, 0.9), 5.0, true)
		var st := UI.box(fill, 32)
		st.border_color = UI.SNOW if lit else Color(c, 0.9)
		st.set_border_width_all(3)
		draw_style_box(st, box)
		var o := box.position + Vector2(34, 32)
		var ink := Color(1, 1, 1, 1.0 if here else 0.4)
		draw_circle(o, 36, Color(UI.SNOW, ink.a), true, -1.0, true)
		draw_circle(o, 32, Color(c, ink.a), true, -1.0, true)
		UI.draw_emoji(self, str(Room.p(pid).get("avatar", "🙂")), o, 41, ink)
		draw_string(f, box.position + Vector2(78, 32 + s * 0.35), name_, HORIZONTAL_ALIGNMENT_LEFT, w + 4.0, s, Color(UI.on(c) if lit else UI.SNOW, ink.a))
		if lit:
			var q := o + Vector2(26, 24)
			draw_circle(q, 18, UI.SNOW, true, -1.0, true)
			draw_circle(q, 15, Color("#2c7a52"), true, -1.0, true)
			draw_polyline([q + Vector2(-8, 0), q + Vector2(-2, 6), q + Vector2(8, -6)], UI.SNOW, 5.0, true)
