extends SceneTree
## godot --headless --path godot -s ../tests/skating_demo.gd
## Exercise the exact projected outlines even when running the dummy renderer.

func _initialize() -> void:
	var phone = load("res://games/gratwanderung/tilt_demo.gd").new()
	for step in 241:
		var t := step / 60.0
		var cycle := fmod(t, 2.0)
		var tilt := (smoothstep(0.24, 0.76, cycle) - smoothstep(1.18, 1.72, cycle)) * (-0.34 if t < 2.0 else 0.34)
		var pitch := 0.49 + 0.52 * (1.0 - smoothstep(0, 0.8, t))
		phone.view = Basis(Vector3.RIGHT, pitch) * Basis(Vector3.BACK, -tilt)
		var drop: float = phone._point(112, 0, 0).y - phone._point(-112, 0, 0).y
		if absf(tilt) > 0.01 and signf(drop) != signf(tilt):
			push_error("Wrong side of phone lowered")
			quit(1)
			return
		for face in [[112,201,-22,24], [112,201,0,24], [103,191,1,18], [30,9,2,8,-171], [36,3,2,2,177],
				[78,5,2,5,52], [3,16,2,3,52], [78,5,2,5,-52], [3,16,2,3,-52]]:
			var points: PackedVector2Array = phone.callv("_outline", face)
			if Geometry2D.triangulate_polygon(points).size() != (points.size() - 2) * 3:
				push_error("Invalid phone outline at %s, %s" % [t, face])
				quit(1)
				return
	print("OK phone faces and tilt direction across 241 tutorial frames")
	quit()
