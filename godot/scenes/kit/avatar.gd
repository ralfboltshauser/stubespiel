extends Control
## Round avatar in the player's color. Made with UI.avatar(pid, diameter).

var pid := ""
var emoji := "🙂"
var fill := Color.WHITE
var ring := UI.SNOW
var crown := false:
	set(v):
		crown = v
		queue_redraw()


func setup(p_pid: String, diameter: float) -> void:
	pid = p_pid
	custom_minimum_size = Vector2.ONE * diameter
	size = custom_minimum_size
	mouse_filter = MOUSE_FILTER_IGNORE
	refresh()


func refresh() -> void:
	emoji = str(Room.p(pid).get("avatar", "🙂"))
	fill = Room.color_of(pid)
	queue_redraw()


func _draw() -> void:
	var d := minf(size.x, size.y)
	var c := size / 2.0
	draw_circle(c + Vector2(0, d * 0.03), d * 0.5, Color(0, 0, 0, 0.22), true, -1.0, true)
	draw_circle(c, d * 0.5, ring, true, -1.0, true)
	draw_circle(c, d * 0.45, fill, true, -1.0, true)
	UI.draw_emoji(self, emoji, c, d * 0.56)
	if crown:
		UI.draw_emoji(self, "👑", c + Vector2(0, -d * 0.52), d * 0.42)
