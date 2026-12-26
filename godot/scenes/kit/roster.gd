extends Control
## Who has answered: one tile per player, up to four per row (five from
## nine players on), centred.
## A tile lights up in the player's color when set_done(pid) is called.

const TILE := Vector2(424, 96)
const GAP := Vector2(24, 20)

var tiles := {}  # pid -> Control
var _done := {}


func setup(pids: Array, width: float) -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	var cols := columns(pids.size())
	var tile := tile_size(cols, width)
	var rows := ceili(pids.size() / float(cols))
	custom_minimum_size = Vector2(width, rows * TILE.y + (rows - 1) * GAP.y)
	size = custom_minimum_size
	for i in pids.size():
		var row := i / cols
		var in_row := mini(cols, pids.size() - row * cols)
		var x0 := (width - in_row * tile.x - (in_row - 1) * GAP.x) / 2.0
		var t := Tile.new()
		t.pid = pids[i]
		t.size = tile
		t.position = Vector2(x0 + (i % cols) * (tile.x + GAP.x), row * (TILE.y + GAP.y))
		tiles[pids[i]] = t
		add_child(t)


static func tile_size(cols: int, width: float) -> Vector2:
	return Vector2(minf(TILE.x, (width - (cols - 1) * GAP.x) / cols), TILE.y)


## 5 and 6 players read better as 3 + 3 than as 4 + 1.
static func columns(n: int) -> int:
	if n > 8:
		return 5
	return 3 if n == 5 or n == 6 or n == 3 else clampi(n, 1, 4)


func set_done(pid: String, done := true) -> void:
	if not tiles.has(pid) or tiles[pid].done == done:
		return
	tiles[pid].done = done
	tiles[pid].queue_redraw()
	if done:
		UI.bump(tiles[pid])


func refresh() -> void:
	for t in tiles.values():
		t.refresh()


class Tile extends Control:
	var pid := ""
	var done := false
	var _name: Label
	var _avatar: Control
	var _check: Check

	func _ready() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE
		pivot_offset = size / 2.0
		_avatar = UI.avatar(pid, 76)
		_avatar.position = Vector2(10, 10)
		add_child(_avatar)
		_name = UI.fit_label(Room.name_of(pid), Vector2(size.x - 128, 80), 40, UI.SNOW, 30)
		_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_name.position = Vector2(100, 8)
		add_child(_name)
		_check = Check.new()
		_check.position = Vector2(80, 76)
		_check.visible = done
		add_child(_check)
		refresh()

	func refresh() -> void:
		if _name == null:
			return
		_avatar.refresh()
		var online: bool = Room.p(pid).get("online", false)
		modulate.a = 1.0 if online or done else 0.45
		queue_redraw()

	func _draw() -> void:
		var c := Room.color_of(pid)
		var s := StyleBoxFlat.new()
		s.set_corner_radius_all(int(size.y / 2.0))
		s.bg_color = c.darkened(0.12) if done else Color(UI.NIGHT.lightened(0.06), 0.86)
		s.border_color = UI.SNOW if done else Color(UI.SNOW, 0.28)
		s.set_border_width_all(3)
		s.anti_aliasing_size = 1.5
		draw_style_box(s, Rect2(Vector2.ZERO, size))
		if _name:
			_name.add_theme_color_override("font_color", UI.on(c.darkened(0.12)) if done else UI.SNOW)
			_check.visible = done


## On the avatar's edge, so it never covers a long name.
class Check extends Control:
	func _draw() -> void:
		draw_circle(Vector2.ZERO, 19, UI.SNOW, true, -1.0, true)
		draw_circle(Vector2.ZERO, 16, Color("#2c7a52"), true, -1.0, true)
		draw_polyline([Vector2(-8, 0), Vector2(-2, 6), Vector2(8, -6)], UI.SNOW, 5.0, true)
