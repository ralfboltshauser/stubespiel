extends Control
## Timber frame with a snow cap around a sheet. Added by UI.framed() as a child of
## the sheet: the wood is drawn behind it, the snow lies on its upper edge.

var radius := 34.0
var snow := true


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	show_behind_parent = true
	texture_repeat = TEXTURE_REPEAT_ENABLED
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	resized.connect(queue_redraw)
	if snow:
		var c := Cap.new()
		add_child(c)


## How large everything is for a sheet of this height.
static func weight(h: float) -> float:
	return clampf(h / 290.0, 0.55, 1.0)


static func rounded(r: Rect2, rad: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	rad = minf(rad, minf(r.size.x, r.size.y) / 2.0)
	for k in 4:
		var c: Vector2 = [r.position + Vector2(rad, rad), r.position + Vector2(r.size.x - rad, rad), r.end - Vector2(rad, rad), r.position + Vector2(rad, r.size.y - rad)][k]
		for i in 9:
			var a := PI + k * PI / 2.0 + i * PI / 16.0
			out.append(c + Vector2(cos(a), sin(a)) * rad)
	return out


func _draw() -> void:
	var k := weight(size.y)
	var t := 15.0 * k
	var outer := Rect2(Vector2.ZERO, size).grow(t)
	var sh := UI.box(Color(0.10, 0.06, 0.05), int(radius))
	sh.shadow_color = Color(0.01, 0.02, 0.06, 0.5)
	sh.shadow_size = int(26 * k)
	sh.shadow_offset = Vector2(0, 14 * k)
	draw_style_box(sh, Rect2(outer.position + Vector2(0, 6 * k), outer.size))
	var pts := rounded(outer, radius)
	var uv := PackedVector2Array()
	var col := PackedColorArray()
	for p in pts:
		uv.append(p / 430.0)
		col.append(Color(1.0, 0.80, 0.60).lerp(Color(0.62, 0.44, 0.34), clampf((p.y - outer.position.y) / outer.size.y, 0.0, 1.0)))
	draw_polygon(pts, col, uv, preload("res://assets/winter/tex/planks_a.jpg"))
	pts.append(pts[0])
	draw_polyline(pts, Color(1.0, 0.82, 0.58, 0.35), 2.5, true)


class Cap extends Control:
	func _ready() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		resized.connect(queue_redraw)

	func _draw() -> void:
		var k := clampf(size.y / 290.0, 0.55, 1.0)
		var from := -20.0 * k
		var to := size.x + 20.0 * k
		var n := maxi(12, int((to - from) / 14.0))
		var seed_ := size.x * 0.013
		var up := PackedVector2Array()
		var low := PackedVector2Array()
		for i in n + 1:
			var u := float(i) / n
			var x := lerpf(from, to, u)
			var end := pow(clampf(minf(x - from, to - x) / (34.0 * k), 0.0, 1.0), 0.5)
			var hump := 0.5 + 0.5 * sin(x / 71.0 + seed_) * sin(x / 37.0 + seed_ * 2.0)
			var drip := pow(0.5 + 0.5 * sin(x / 29.0 + seed_ * 3.0), 3.0) * (0.5 + 0.5 * sin(x / 83.0 + seed_))
			up.append(Vector2(x, (-11.0 - (13.0 + 9.0 * hump) * end) * k))
			low.append(Vector2(x, (-11.0 + (6.0 + 13.0 * drip) * end) * k))
		var under := low.duplicate()
		for i in under.size():
			under[i] += Vector2(0, 5.0 * k)
		_band(up, under, Color(0.05, 0.08, 0.18, 0.22), Color(0.05, 0.08, 0.18, 0.22))
		_band(up, low, Color("#ffffff"), Color("#b9cdf0"))
		draw_polyline(up, Color(1, 1, 1, 0.9), 2.0, true)

	func _band(a: PackedVector2Array, b: PackedVector2Array, ca: Color, cb: Color) -> void:
		for i in a.size() - 1:
			if a[i].distance_to(b[i]) + a[i + 1].distance_to(b[i + 1]) < 0.5:
				continue
			draw_primitive([a[i], a[i + 1], b[i + 1]], [ca, ca, cb], [])
			draw_primitive([a[i], b[i + 1], b[i]], [ca, cb, cb], [])
