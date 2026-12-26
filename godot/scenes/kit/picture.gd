extends Control
## A picture with round corners in a timber frame.

const Frame := preload("res://scenes/kit/frame.gd")

var texture: Texture2D


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	UI.framed(self, 40)


func _draw() -> void:
	var pts := Frame.rounded(Rect2(Vector2.ZERO, size), 34.0)
	var uv := PackedVector2Array()
	for p in pts:
		uv.append(p / size)
	draw_colored_polygon(pts, Color.WHITE, uv, texture)
