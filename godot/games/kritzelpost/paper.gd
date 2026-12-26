extends Control
## A sheet of paper that shows a phone drawing, whole or stroke by stroke.
## Strokes come from the phone: {"c": "#hex", "w": width, "p": [x0, y0, …]} in a
## 1000 x 1000 square.

signal drawn

const SHEET := Color("#fffdf8")
const MAX_STROKES := 600
const MAX_NUMBERS := 40000

var _lines: Array = []      # Line2D per stroke
var _points: Array = []     # PackedVector2Array per stroke
var _ends: Array = []       # running length at the end of each stroke
var _total := 0.0
var _pen: Label
var _shown := 0             # strokes completely visible
var _inset := 0.0
var _scale := 1.0


## Only what can safely be drawn. Returns [] for an empty or broken drawing.
static func clean(value: Variant) -> Array:
	var out := []
	if not value is Dictionary or not value.get("strokes") is Array:
		return out
	var budget := MAX_NUMBERS
	for s in value.strokes:
		if out.size() >= MAX_STROKES or budget <= 0:
			break
		if not s is Dictionary or not s.get("p") is Array:
			continue
		var p := []
		for n in s.p:
			if n is float or n is int:
				p.append(clampf(float(n), 0.0, 1000.0) if is_finite(n) else 0.0)
		p.resize(mini(p.size() - p.size() % 2, budget - budget % 2))
		if p.size() < 2:
			continue
		budget -= p.size()
		var c := str(s.get("c", "#222222"))
		var w = s.get("w", 12)
		out.append({"c": c if Color.html_is_valid(c) else "#222222", "w": clampf(float(w) if w is float or w is int else 12.0, 2.0, 80.0), "p": p})
	return out


func setup(strokes: Array, side: float, visible_now := true) -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	size = Vector2(side, side)
	custom_minimum_size = size
	_inset = side * 0.035
	_scale = (side - 2.0 * _inset) / 1000.0
	for s in strokes:
		var pts := PackedVector2Array()
		for i in range(0, s.p.size(), 2):
			pts.append(Vector2(s.p[i], s.p[i + 1]) * _scale + Vector2(_inset, _inset))
		if pts.size() == 1:
			pts.append(pts[0] + Vector2(0.5, 0.5))  # a dot
		var l := Line2D.new()
		l.default_color = Color(s.c)
		l.width = maxf(1.5, s.w * _scale)
		l.joint_mode = Line2D.LINE_JOINT_ROUND
		l.begin_cap_mode = Line2D.LINE_CAP_ROUND
		l.end_cap_mode = Line2D.LINE_CAP_ROUND
		l.antialiased = true
		if visible_now:
			l.points = pts
		add_child(l)
		for i in range(1, pts.size()):
			_total += pts[i].distance_to(pts[i - 1])
		_total += side * 0.03  # lifting the pen takes a moment too
		_lines.append(l)
		_points.append(pts)
		_ends.append(_total)


func _draw() -> void:
	draw_style_box(UI.box(SHEET, 18), Rect2(Vector2.ZERO, size))


## Draws itself; emits `drawn` when done. Longer drawings go faster.
func play() -> void:
	_pen = UI.label("✏️", int(size.x * 0.13))
	_pen.z_index = 2
	add_child(_pen)
	var sec := clampf(1.4 + _total / size.x * 0.32, 2.2, 5.5)
	var t := create_tween()
	t.tween_method(_show_until, 0.0, _total, sec)
	t.tween_callback(func(): UI.pop_out(_pen))
	t.tween_callback(drawn.emit)


func _show_until(length: float) -> void:
	while _shown < _lines.size() and _ends[_shown] <= length:
		_lines[_shown].points = _points[_shown]
		_move_pen(_points[_shown][-1])
		_shown += 1
		if _shown < _lines.size():
			Sfx.play("tick", -14.0, randf_range(0.8, 1.2))
	if _shown >= _lines.size():
		return
	var left: float = length - (_ends[_shown - 1] if _shown > 0 else 0.0)
	var pts: PackedVector2Array = _points[_shown]
	var part := PackedVector2Array([pts[0]])
	for i in range(1, pts.size()):
		var d := pts[i].distance_to(pts[i - 1])
		if d >= left:
			part.append(pts[i - 1].lerp(pts[i], left / maxf(d, 0.001)))
			break
		left -= d
		part.append(pts[i])
	_lines[_shown].points = part
	_move_pen(part[-1])


func _move_pen(at: Vector2) -> void:
	_pen.position = at + Vector2(-_pen.size.x * 0.12, -_pen.size.y * 0.8)
