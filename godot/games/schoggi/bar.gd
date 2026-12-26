extends Control
## The row of cups: one glass per player with the snowman behind it, name and
## what is left below.

const Mug := preload("res://games/schoggi/mug.gd")

var world: Control
var pids: Array = []
var state := {}   # pid -> {level, x, y, spill, seen}
var best: Array = []
var note := {}    # pid -> [text, until]
var _mugs := {}
var _t := 0.0


func setup(p_world: Control, p_pids: Array, p_state: Dictionary) -> void:
	world = p_world
	pids = p_pids.duplicate()
	state = p_state
	size = UI.SIZE
	mouse_filter = MOUSE_FILTER_IGNORE
	if world:
		for pid in pids:
			var m := Mug.new()
			m.build(world.lake, Room.color_of(pid))
			m.level = 0.0
			world.add(m)
			_mugs[pid] = m


func _exit_tree() -> void:
	for pid in _mugs:
		if is_instance_valid(_mugs[pid]):
			_mugs[pid].queue_free()
	_mugs = {}


func say(pid: String, text: String, sec := 2.2) -> void:
	note[pid] = [text, _t + sec]


func step() -> float:
	return minf(400.0, 1840.0 / maxf(1.0, pids.size()))


func at(i: int) -> Vector2:
	return Vector2(960.0 + (i - (pids.size() - 1) / 2.0) * step(), 900.0)


func _process(d: float) -> void:
	_t += d
	var tall := minf(230.0, step() * 1.02)
	for i in pids.size():
		var pid: String = pids[i]
		if world and not Room.p(pid).is_empty():
			var o := get_global_transform() * at(i)
			world.claim(pid, o + Vector2(-step() * 0.06, -92), minf(300.0, step() * 1.4))
			var m: Node3D = _mugs[pid]
			var s: Dictionary = state[pid]
			m.level = s.level
			m.tilt = Vector2(s.x, s.y)
			m.spill = s.spill
			world.stand(m, o + Vector2(step() * 0.04, 0), tall, 1.0)
	queue_redraw()


func _draw() -> void:
	var f := UI.font()
	for i in pids.size():
		var pid: String = pids[i]
		if Room.p(pid).is_empty():
			continue
		var s: Dictionary = state[pid]
		var o := at(i)
		var here: bool = Room.p(pid).get("online", false)
		var c := Room.color_of(pid).darkened(0.1)
		if world == null:
			var g := Rect2(o + Vector2(-60, -190), Vector2(120, 180))
			draw_style_box(UI.box(Color(UI.SNOW, 0.25), 20, 0, false), g)
			var h: float = g.size.y * s.level
			draw_style_box(UI.box(Color("#5a2c18"), 16, 0, false), Rect2(g.position + Vector2(0, g.size.y - h), Vector2(g.size.x, h)))
		var w := minf(step() - 12.0, 300.0)
		var box := Rect2(o + Vector2(-w / 2.0, 14), Vector2(w, 128))
		var st := UI.box(c if s.spill == false else UI.EMBER, 30)
		st.border_color = UI.HONEY if pid in best else Color(UI.SNOW, 0.85)
		st.set_border_width_all(6 if pid in best else 3)
		draw_style_box(st, box)
		var ink := Color(UI.on(c), 1.0 if here else 0.5)
		var name_ := Room.name_of(pid)
		var size_ := 36
		while size_ > 32 and f.get_string_size(name_, HORIZONTAL_ALIGNMENT_LEFT, -1, size_).x > w - 20.0:
			size_ -= 2
		draw_string(f, box.position + Vector2(10, 44), name_, HORIZONTAL_ALIGNMENT_CENTER, w - 20.0, size_, ink)
		draw_string(f, box.position + Vector2(10, 110), "%d%%" % ceili(s.level * 100.0), HORIZONTAL_ALIGNMENT_CENTER, w - 20.0, 60, ink)
		if note.has(pid) and note[pid][1] > _t:
			var tw := f.get_string_size(note[pid][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x + 36.0
			var b := Rect2(clampf(o.x - tw / 2.0, 20.0, 1900.0 - tw), o.y - 300.0 - (50.0 if i % 2 == 1 else 0.0), tw, 58)
			draw_style_box(UI.box(UI.HONEY, 29), b)
			draw_string(f, b.position + Vector2(18, 42), note[pid][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 34, UI.INK)
