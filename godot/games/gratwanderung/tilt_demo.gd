extends RefCounted
## A phone seen from the charging port. All details lie on the same screen
## plane and turn around the long axis before the perspective projection.
const ORIGIN := Vector2(420, 311)
var view: Basis


func _point(x: float, y: float, z: float) -> Vector2:
	var p := view * Vector3(x, y, z)
	return ORIGIN + Vector2(p.x, -p.y) * (900.0 / (900.0 - p.z))


func _outline(w: float, length: float, height: float, radius: float, z := 0.0) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 4:
		var centre := Vector2(1 if i in [0, 3] else -1, 1 if i < 2 else -1) * Vector2(w - radius, length - radius)
		# A capsule has no straight edge between two of the arcs. Give
		# their shared endpoint to just one arc so triangulation stays valid.
		var joined := w == radius if i % 2 == 0 else length == radius
		for j in (6 if joined else 7):
			var v := centre + Vector2.RIGHT.rotated((i + j / 6.0) * PI / 2) * radius
			points.append(_point(v.x, height, v.y + z))
	return points


func _face(c: Control, w: float, length: float, height: float, radius: float, ink: Color, z := 0.0) -> void:
	c.draw_colored_polygon(_outline(w, length, height, radius, z), ink)


func _gauge(c: Control, z: float, x: float, color: Color) -> void:
	_face(c, 78, 5, 2, 5, Color("#738ba9"), z)
	_face(c, 3, 16, 2, 3, UI.SNOW, z)
	var disc := PackedVector2Array()
	for i in 32:
		var p := Vector2.RIGHT.rotated(i * TAU / 32.0) * 19
		disc.append(_point(x + p.x, 3, z + p.y))
	c.draw_colored_polygon(disc, color)


func draw(c: Control, tilt: float, pitch: float) -> void:
	view = Basis(Vector3.RIGHT, pitch) * Basis(Vector3.BACK, -tilt)
	c.draw_line(ORIGIN - Vector2(186, 0), ORIGIN + Vector2(186, 0), Color(UI.SNOW, 0.22), 3, true)
	_face(c, 112, 201, -22, 24, Color("#0d1831"))
	for layer in 6:
		_face(c, 112, 201, -18 + 3 * layer, 24, Color("#58728f").lerp(Color("#adc6da"), layer / 5.0))
	_face(c, 112, 201, 0, 24, Color("#091427"))
	_face(c, 103, 191, 1, 18, Color("#283c60"))
	_face(c, 30, 9, 2, 8, Color("#0b1729"), -171)
	_face(c, 36, 3, 2, 2, UI.SNOW, 177)
	_gauge(c, -52, tilt * 180, UI.SNOW)
	_gauge(c, 52, tilt * 180, Color("#75deca"))
	c.draw_line(_point(-16, -10, 201), _point(16, -10, 201), Color("#091427"), 6, true)
	if absf(tilt) < 0.08:
		return
	var side := signf(tilt)
	var start := ORIGIN + Vector2(side * 189, -59)
	var end := start + Vector2(0, 90 + 100 * absf(tilt))
	c.draw_line(start, end, UI.HONEY, 13, true)
	for s in [-1, 1]:
		c.draw_line(end + Vector2(s * 27, -28), end + Vector2(0, 4), UI.HONEY, 12, true)
