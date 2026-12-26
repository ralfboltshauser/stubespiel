extends Control
## The line-up: one tile per player with room for the avatars of those who
## picked them. spotlight() hops around and slows down onto the author.

const Roster := preload("res://scenes/kit/roster.gd")
const TILE := Vector2(428, 180)
const GAP := Vector2(22, 20)

var _tiles := {}
var _world: Control  # with the 3D stage the suspects stand on the ice in person
var _tall := 168.0
var _foot := Vector2(66, 172)


func setup(pids: Array, world: Control = null) -> void:
	_world = world
	if pids.size() <= 4:
		_tall = 250.0
		_foot = Vector2(84, 190)
	mouse_filter = MOUSE_FILTER_IGNORE
	size = Vector2(1800, 380)
	var cols: int = Roster.columns(pids.size())
	var wide := minf(TILE.x, (size.x - (cols - 1) * GAP.x) / cols)
	for i in pids.size():
		var row := i / cols
		var in_row := mini(cols, pids.size() - row * cols)
		var x0 := (size.x - in_row * wide - (in_row - 1) * GAP.x) / 2.0
		var t := Tile.new()
		t.pid = pids[i]
		t.live = world != null
		t.indent = _foot.x * 2.0 - 16.0
		t.size = Vector2(wide, TILE.y)
		t.position = Vector2(x0 + (i % cols) * (wide + GAP.x), row * (TILE.y + GAP.y))
		_tiles[pids[i]] = t
		add_child(t)
		UI.pop_in(t, 0.35 + i * 0.04)


func _process(_d: float) -> void:
	if _world:
		for pid in _tiles:
			if not Room.p(pid).is_empty():
				_world.claim(pid, _feet(pid), _tall)


func _feet(pid: String) -> Vector2:
	return get_global_transform() * (_tiles[pid].position + _foot)


## The follow spot belongs to the page: it goes out with it.
func _exit_tree() -> void:
	if _world and is_instance_valid(_world):
		_world.spot(null)


func add_vote(suspect: String, voter: String) -> void:
	if _tiles.has(suspect):
		_tiles[suspect].add_vote(voter)


func fly(pid: String, text: String) -> void:
	if _tiles.has(pid):
		var t: Control = _tiles[pid]
		UI.fly_points(self, t.position + Vector2(t.size.x - 50, 34), text)


## About two seconds; ends on one of `targets`.
func spotlight(targets: Array) -> void:
	var pids := _tiles.keys()
	var target: String = targets[0] if not targets.is_empty() else pids[0]
	var wait := 0.085
	var prev := ""
	while wait < 0.42:
		var pick: String = pids.pick_random()
		if pick == prev:
			continue
		if prev != "":
			_tiles[prev].set_lit(false)
		_tiles[pick].set_lit(true)
		if _world:
			_world.spot(_feet(pick))
		prev = pick
		Sfx.play("tick", 0.0, 0.9 + wait)
		var t := create_tween()
		t.tween_interval(wait)
		await t.finished
		wait *= 1.19
	if prev != "":
		_tiles[prev].set_lit(false)
	_tiles[target].set_lit(true)
	if _world:
		_world.spot(_feet(target), 40.0)


func unmask(authors: Array) -> void:
	for pid in _tiles:
		_tiles[pid].finish(pid in authors)
		if _world and pid in authors:
			_world.spot(_feet(pid), 40.0)
			_world.cheer(pid)


class Tile extends Control:
	var pid := ""
	var live := false
	var indent := 114.0  # where the name starts, right of the snowman
	var _lit := false
	var _won := false
	var _votes: Array[Control] = []
	var _name: Label

	func _ready() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE
		pivot_offset = size / 2.0
		if live:
			_name = UI.fit_label(Room.name_of(pid), Vector2(size.x - indent - 30, 64), 40, UI.SNOW, 28)
			_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			_name.position = Vector2(indent + 18, 28)
			add_child(_name)
			return
		var a := UI.avatar(pid, 84)
		a.position = Vector2(16, 14)
		add_child(a)
		_name = UI.fit_label(Room.name_of(pid), Vector2(size.x - 128, 88), 42, UI.SNOW, 30)
		_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_name.position = Vector2(114, 12)
		add_child(_name)

	func add_vote(voter: String) -> void:
		var v := UI.avatar(voter, 56)
		_votes.append(v)
		var x := indent if live else 20.0
		var step := minf(56.0, (size.x - x - 60.0) / maxf(1.0, _votes.size() - 1.0))
		for i in _votes.size():
			_votes[i].position = Vector2(x + i * step, 106 if live else 112)
		add_child(v)
		UI.pop_in(v)

	func set_lit(on: bool) -> void:
		_lit = on
		queue_redraw()

	func finish(won: bool) -> void:
		_lit = false
		_won = won
		z_index = 2 if won else 0
		queue_redraw()
		if won:
			_name.add_theme_color_override("font_color", UI.on(Room.color_of(pid).darkened(0.1)))
			var t := UI.bump(self, 1.16)
			t.tween_property(self, "scale", Vector2.ONE * 1.05, 0.25)
		else:
			create_tween().tween_property(self, "modulate", Color(0.72, 0.76, 0.86, 0.72), 0.4)

	func _draw() -> void:
		var c := Room.color_of(pid)
		var fill := Color(UI.NIGHT.lerp(c, 0.20), 0.92)
		if _won:
			fill = c.darkened(0.1)
		elif _lit:
			fill = UI.NIGHT.lerp(UI.GLOW, 0.55)
		var s := UI.box(fill, 30)
		s.border_color = UI.SNOW if _won else (UI.GLOW if _lit else Color(c, 0.75))
		s.set_border_width_all(6 if _won or _lit else 3)
		if _lit or _won:
			s.shadow_color = Color(1.0, 0.75, 0.4, 0.4)
			s.shadow_offset = Vector2.ZERO
			s.shadow_size = 26
		if live:
			s.set_corner_radius_all(32)
			var w := UI.font().get_string_size(_name.text, HORIZONTAL_ALIGNMENT_LEFT, -1, _name.get_theme_font_size("font_size")).x
			draw_style_box(s, Rect2(indent, 28, minf(w + 38.0, size.x - indent), 64))
			return
		draw_style_box(s, Rect2(Vector2.ZERO, size))
