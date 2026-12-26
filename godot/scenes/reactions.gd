extends CanvasLayer
## Emoji the players send from their phones float up over whatever is on the TV.

const MOST := 28

var _live := 0


func _ready() -> void:
	layer = 80
	Room.reaction.connect(_fly)


func _fly(pid: String, emoji: String) -> void:
	if _live >= MOST:
		return
	_live += 1
	var f := Flyer.new()
	f.emoji = UI.CHEER_FACES.get(emoji, emoji)
	f.color = Room.color_of(pid)
	f.face = str(Room.p(pid).get("avatar", "🙂"))
	var view := get_viewport().get_visible_rect().size
	# along both edges, so nobody has to read around them
	var edge := randf_range(0.028, 0.065)
	f.position = Vector2(view.x * (edge if randf() < 0.5 else 1.0 - edge), view.y + 50.0)
	f.scale = Vector2.ONE * randf_range(0.85, 1.15)
	add_child(f)
	var sec := randf_range(2.0, 2.8)
	var t := f.create_tween().set_parallel()
	t.tween_property(f, "position:y", view.y * randf_range(0.30, 0.52), sec).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(f, "sway", randf_range(4.0, 7.0), sec)
	t.tween_property(f, "modulate:a", 0.0, 0.5).set_delay(sec - 0.5)
	t.chain().tween_callback(func(): _live -= 1; f.queue_free())
	Sfx.play("pop", -13.0, randf_range(1.0, 1.5))


class Flyer extends Node2D:
	var emoji := ""
	var face := ""
	var color := Color.WHITE
	var sway := 0.0:
		set(v):
			sway = v
			rotation = sin(v) * 0.16

	func _draw() -> void:
		draw_circle(Vector2(0, 4), 50, Color(0.02, 0.04, 0.1, 0.25), true, -1.0, true)
		UI.draw_emoji(self, emoji, Vector2.ZERO, 92)
		draw_circle(Vector2(38, 36), 25, UI.SNOW, true, -1.0, true)
		draw_circle(Vector2(38, 36), 22, color, true, -1.0, true)
		UI.draw_emoji(self, face, Vector2(38, 36), 27)
