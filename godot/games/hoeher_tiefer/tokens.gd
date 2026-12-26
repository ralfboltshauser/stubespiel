extends Control
## The live scoreboard under the panels: one tile per player, best first, for the
## whole game. A tile lights up when its player has guessed and shows the guess
## as an arrow at the reveal; when the points are in, the tiles change places.

const TILE := Vector2(424, 96)
const GAP := Vector2(24, 20)
const Roster := preload("res://scenes/kit/roster.gd")
const LiveScores := preload("res://scenes/kit/live_scores.gd")

var tiles := {}  # pid -> Tile


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


## Brings players and ranking up to date.
func sync(pids: Array, points: Dictionary) -> void:
	for pid in tiles.keys():
		if pid not in pids:
			tiles[pid].queue_free()
			tiles.erase(pid)
	var order := LiveScores.ranked(pids, points)
	var cols := Roster.columns(order.size())
	var tile := Roster.tile_size(cols, 1840.0)
	var top := 790.0 if order.size() > cols else 840.0
	for i in order.size():
		var pid: String = order[i]
		var row := i / cols
		var in_row := mini(cols, order.size() - row * cols)
		var x0 := (UI.SIZE.x - in_row * tile.x - (in_row - 1) * GAP.x) / 2.0
		var to := Vector2(x0 + (i % cols) * (tile.x + GAP.x), top + row * (TILE.y + GAP.y))
		if not tiles.has(pid):
			var t := Tile.new()
			t.pid = pid
			t.size = tile
			t.position = to
			tiles[pid] = t
			add_child(t)
			t.set_points(points.get(pid, 0))
		tiles[pid].lead(points.get(pid, 0) > 0 and points.get(pid, 0) == points.get(order[0], 0))
		if not tiles[pid].position.is_equal_approx(to):
			create_tween().tween_property(tiles[pid], "position", to, 0.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)


func refresh() -> void:
	for t in tiles.values():
		t.queue_redraw()


## A new question: nobody has guessed yet.
func clear() -> void:
	for t in tiles.values():
		t.done = false
		t.pick = ""
		t.verdict = 0
		t.queue_redraw()


func set_done(pid: String) -> void:
	if not tiles.has(pid):
		return
	tiles[pid].done = true
	tiles[pid].queue_redraw()
	UI.bump(tiles[pid])


func show_picks(picks: Dictionary) -> void:
	for pid in tiles:
		tiles[pid].pick = picks.get(pid, "")
		tiles[pid].queue_redraw()


func set_verdict(pid: String, right: bool) -> void:
	if tiles.has(pid):
		tiles[pid].verdict = 1 if right else -1
		tiles[pid].queue_redraw()


func set_streak(pid: String, n: int) -> void:
	if tiles.has(pid):
		tiles[pid].streak = n
		tiles[pid].queue_redraw()


func gain(pid: String, n: int) -> void:
	if tiles.has(pid):
		tiles[pid].set_points(tiles[pid].score + n)
		UI.fly_points(self, tiles[pid].position + Vector2(tiles[pid].size.x - 84, 10), "+%d" % n, 60)


class Tile extends Control:
	var pid := ""
	var done := false
	var pick := ""     # "up", "down" or ""
	var verdict := 0   # 1 right, -1 wrong
	var score := 0
	var streak := 0
	var _flame: Control
	var _name: Label
	var _points: Label
	var _avatar: Control
	var _badge: Control  # over the avatar: answered, or which way

	func _ready() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE
		pivot_offset = size / 2.0
		_avatar = UI.avatar(pid, 76)
		_avatar.position = Vector2(10, 10)
		add_child(_avatar)
		var narrow := size.x < TILE.x
		_name = UI.fit_label(Room.name_of(pid), Vector2(200, 44 if narrow else 80), 34 if narrow else 38, UI.SNOW, 28)
		_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_name.position = Vector2(122, 8)
		add_child(_name)
		_points = UI.label("0", 40 if narrow else 50)
		_points.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_points.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_points.position = Vector2(308, 8)
		_points.size = Vector2(88, 80)
		add_child(_points)
		if narrow:  # nine or ten players: the points go under the name
			_name.position.y = 4
			_points.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			_points.position = Vector2(122, 44)
			_points.size = Vector2(88, 48)
		_badge = Control.new()
		_badge.position = Vector2(86, 62)
		_badge.draw.connect(_draw_badge)
		add_child(_badge)

		_flame = Control.new()
		_flame.position = Vector2(size.x - 62, 68) if narrow else Vector2(size.x - 128, 0)
		_flame.draw.connect(_draw_flame)
		add_child(_flame)

	## A run of right picks, on the upper edge.
	func _draw_flame() -> void:
		if streak < 2:
			return
		_flame.draw_style_box(UI.box(UI.EMBER, 20, 0, false), Rect2(-42, -20, 84, 40))
		UI.draw_emoji(_flame, "🔥", Vector2(-17, 0), 30)
		_flame.draw_string(UI.font(), Vector2(4, 12), str(streak), HORIZONTAL_ALIGNMENT_CENTER, 32, 34, UI.SNOW)

	func set_points(n: int) -> void:
		if n != score:
			UI.count_up(_points, score, n, 0.6)
		score = n

	func lead(on: bool) -> void:
		_avatar.crown = on

	func _draw() -> void:
		var online: bool = Room.p(pid).get("online", false)
		modulate.a = 1.0 if online or done else 0.45
		var c := Room.color_of(pid).darkened(0.12)
		var lit := done or pick != ""
		var s := StyleBoxFlat.new()
		s.set_corner_radius_all(int(size.y / 2.0))
		s.bg_color = c if lit else Color(UI.NIGHT.lightened(0.06), 0.86)
		s.border_color = UI.SNOW if lit else Color(UI.SNOW, 0.28)
		if verdict != 0:
			s.border_color = Color("#6fd39a") if verdict > 0 else Color("#ff8a75")
		s.set_border_width_all(7 if verdict != 0 else 3)
		s.anti_aliasing_size = 1.5
		draw_style_box(s, Rect2(Vector2.ZERO, size))
		if _name == null:
			return
		for l in [_name, _points]:
			l.add_theme_color_override("font_color", UI.on(c) if lit else UI.SNOW)
		_badge.queue_redraw()
		_flame.queue_redraw()

	func _draw_badge() -> void:
		if pick != "":
			_badge.draw_circle(Vector2.ZERO, 28, UI.SNOW, true, -1.0, true)
			arrow(_badge, Vector2.ZERO, 16.0, pick == "up", UI.INK)
		elif done:
			_badge.draw_circle(Vector2.ZERO, 22, UI.SNOW, true, -1.0, true)
			_badge.draw_polyline([Vector2(-10, 0), Vector2(-3, 8), Vector2(10, -8)], Color("#2c7a52"), 6.0, true)

	static func arrow(ci: CanvasItem, at: Vector2, r: float, up: bool, c: Color) -> void:
		var d := -1.0 if up else 1.0
		ci.draw_colored_polygon(PackedVector2Array([at + Vector2(0, d * r), at + Vector2(r, -d * r * 0.1), at + Vector2(-r, -d * r * 0.1)]), c)
		ci.draw_rect(Rect2(at.x - r * 0.38, at.y - r * (0.15 if up else 0.95), r * 0.76, r * 1.1), c)
