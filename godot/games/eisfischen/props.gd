extends Object
## Funny things out of the lake, built from simple shapes. Everything hangs from its own origin.


static func _part(lake: Node3D, to: Node3D, me: Mesh, c: Color, at: Vector3, turn := Vector3.ZERO, size := Vector3.ONE, rough := 0.4) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = me
	var m: StandardMaterial3D = lake.plain(c, rough)
	m.emission_enabled = true          # reads against the dark ice
	m.emission = c
	m.emission_energy_multiplier = 0.16
	mi.material_override = m
	mi.position = at
	mi.rotation = turn
	mi.scale = size
	to.add_child(mi)
	return mi


static func _ball(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 28
	s.rings = 14
	return s


static func _tube(top: float, bottom: float, h: float) -> CylinderMesh:
	var s := CylinderMesh.new()
	s.top_radius = top
	s.bottom_radius = bottom
	s.height = h
	s.radial_segments = 28
	return s


static func _ring(inner: float, outer: float) -> TorusMesh:
	var s := TorusMesh.new()
	s.inner_radius = inner
	s.outer_radius = outer
	return s


static func _block(v: Vector3) -> BoxMesh:
	var s := BoxMesh.new()
	s.size = v
	return s


## Fills `n` with the thing, about 1 unit high, then scales it.
static func build(lake: Node3D, kind: String, n: Node3D, size: float) -> void:
	var b := Node3D.new()
	b.scale = Vector3.ONE * size
	n.add_child(b)
	match kind:
		"zwerg":
			_part(lake, b, _tube(0.0, 0.19, 0.42), Color("#d8332a"), Vector3(0, -0.21, 0), Vector3(0, 0, 0.06))
			_part(lake, b, _ball(0.17), Color("#f0b48c"), Vector3(0, -0.46, 0))
			_part(lake, b, _ball(0.055), Color("#e88a70"), Vector3(0, -0.47, 0.17))
			for x: float in [-0.07, 0.07]:
				_part(lake, b, _ball(0.022), Color("#16202c"), Vector3(x, -0.42, 0.155))
				_part(lake, b, _ball(0.08), Color("#5a3a26"), Vector3(x * 1.3, -0.97, 0.06), Vector3.ZERO, Vector3(1, 0.7, 1.4))
				_part(lake, b, _ball(0.07), Color("#2f6fb8"), Vector3(x * 3.0, -0.70, 0.06), Vector3(0.3, 0, x * 4.0), Vector3(1, 2.0, 1))
			_part(lake, b, _tube(0.02, 0.16, 0.30), Color("#f4f1ea"), Vector3(0, -0.66, 0.10), Vector3(PI + 0.12, 0, 0), Vector3(1, 1, 0.6), 0.9)
			_part(lake, b, _tube(0.15, 0.21, 0.40), Color("#2f6fb8"), Vector3(0, -0.76, 0))
			_part(lake, b, _tube(0.205, 0.21, 0.06), Color("#4a2d1c"), Vector3(0, -0.82, 0))
		"gebiss":
			for up: float in [1.0, -1.0]:
				var y := -0.5 + up * 0.19
				for i in 9:
					var a := lerpf(-0.15, PI + 0.15, i / 8.0)
					var at := Vector3(cos(a) * 0.36, y, sin(a) * 0.40)
					_part(lake, b, _ball(0.11), Color("#ee7f8e"), at, Vector3.ZERO, Vector3(1, 0.9, 1))
					_part(lake, b, _block(Vector3(0.115, 0.17, 0.07)), Color("#fffdf2"), at * Vector3(1.10, 1, 1.10) + Vector3(0, -up * 0.10, 0), Vector3(0, PI / 2 - a, 0), Vector3.ONE, 0.15)
		"caquelon":
			_part(lake, b, _tube(0.42, 0.33, 0.36), Color("#c8372c"), Vector3(0, -0.55, 0), Vector3.ZERO, Vector3.ONE, 0.2)
			_part(lake, b, _ring(0.37, 0.45), Color("#a92a22"), Vector3(0, -0.37, 0))
			_part(lake, b, _tube(0.38, 0.38, 0.03), Color("#ffd45a"), Vector3(0, -0.38, 0))
			_part(lake, b, _tube(0.05, 0.07, 0.42), Color("#7b4a2c"), Vector3(0.58, -0.48, 0), Vector3(0, 0, -1.35))
			_part(lake, b, _block(Vector3(0.13, 0.13, 0.13)), Color("#c98a45"), Vector3(-0.12, -0.32, 0.10), Vector3(0.4, 0.5, 0.2), Vector3.ONE, 0.9)
			_part(lake, b, _tube(0.012, 0.012, 0.55), Color("#c9ccd2"), Vector3(-0.24, -0.12, 0.10), Vector3(0, 0, 0.5))
			for q: Array in [[0.30, 0.22], [-0.34, 0.18], [0.02, 0.30]]:       # it dripped
				_part(lake, b, _ball(0.05), Color("#ffd45a"), Vector3(q[0], -0.44, sqrt(0.18 - q[0] * q[0])), Vector3.ZERO, Vector3(1, 2.4 + q[1], 0.6))
		"alphorn":
			for i in 7:
				var u := i / 6.0
				_part(lake, b, _tube(0.022 + 0.045 * u, 0.028 + 0.052 * u, 0.15), Color("#b9793f"), Vector3(0, -0.07 - 0.13 * i, 0.10 * maxf(0.0, u - 0.7)))
			_part(lake, b, _tube(0.085, 0.19, 0.24), Color("#c98a4a"), Vector3(0, -0.94, 0.17), Vector3(-1.05, 0, 0))
			_part(lake, b, _ring(0.16, 0.205), Color("#f4f1ea"), Vector3(0, -1.0, 0.27), Vector3(-1.05, 0, 0))
			for i in 3:
				_part(lake, b, _ring(0.035 + 0.012 * i, 0.055 + 0.015 * i), Color("#d8332a"), Vector3(0, -0.22 - 0.22 * i, 0))
		"kaese":
			var w := PrismMesh.new()
			w.size = Vector3(0.95, 0.75, 0.42)
			_part(lake, b, w, Color("#ffd04a"), Vector3(0, -0.45, 0))
			_part(lake, b, _block(Vector3(0.97, 0.07, 0.44)), Color("#c98a35"), Vector3(0, -0.84, 0))
			for q: Array in [[-0.10, -0.62, 0.09], [0.16, -0.70, 0.07], [0.03, -0.38, 0.06], [-0.27, -0.75, 0.05]]:
				for z: float in [-0.205, 0.205]:
					_part(lake, b, _ball(q[2]), Color("#c98f1e"), Vector3(q[0], q[1], z), Vector3.ZERO, Vector3(1, 1, 0.2))


## Diving mask and snorkel, in the sheep model's own measure.
static func mask(lake: Node3D, sheep: Node3D) -> void:
	_part(lake, sheep, _ring(0.27, 0.36), Color("#ff6a2b"), Vector3(-0.72, 1.25, 0.98), Vector3(PI / 2, 0, 0), Vector3(1.15, 1, 0.75))
	var g := _part(lake, sheep, _ball(0.29), Color("#9fdcf0"), Vector3(-0.72, 1.25, 0.96), Vector3.ZERO, Vector3(1.1, 0.72, 0.14), 0.05)
	var m := g.material_override as StandardMaterial3D
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color.a = 0.28
	_part(lake, sheep, _tube(0.05, 0.05, 0.85), Color("#ff6a2b"), Vector3(-0.27, 1.52, 0.86))
	_part(lake, sheep, _tube(0.058, 0.058, 0.16), Color("#fff3d0"), Vector3(-0.27, 1.96, 0.86))
	_part(lake, sheep, _tube(0.045, 0.045, 0.34), Color("#ff6a2b"), Vector3(-0.42, 1.05, 0.93), Vector3(0, 0, 1.2))


## Robbi, the thief. Origin at the water line when he is up; his mouth is at (0, 0.62, 0.34).
static func seal(lake: Node3D) -> Node3D:
	var n := Node3D.new()
	var skin := Color("#76879a")
	_part(lake, n, _ball(0.33), skin, Vector3(0, 0.05, 0), Vector3.ZERO, Vector3(1, 1.7, 1), 0.25)
	_part(lake, n, _ball(0.25), skin, Vector3(0, 0.66, 0.05), Vector3.ZERO, Vector3(1.05, 0.95, 1.05), 0.25)
	_part(lake, n, _ball(0.21), Color("#c5ced6"), Vector3(0, 0.18, 0.16), Vector3.ZERO, Vector3(1, 1.6, 1), 0.3)
	_part(lake, n, _ball(0.05), Color("#10151d"), Vector3(0, 0.67, 0.40), Vector3.ZERO, Vector3(1.3, 0.9, 0.8), 0.1)
	_part(lake, n, _ring(0.20, 0.29), Color("#d8332a"), Vector3(0, 0.43, 0.03), Vector3(0.1, 0, 0), Vector3(1, 1.3, 1), 0.9)
	_part(lake, n, _ball(0.07), Color("#d8332a"), Vector3(0.17, 0.30, 0.24), Vector3(0, 0, 0.3), Vector3(0.9, 2.2, 0.5), 0.9)
	for x: float in [-1.0, 1.0]:
		_part(lake, n, _ball(0.052), Color("#0b0f16"), Vector3(x * 0.115, 0.76, 0.255), Vector3.ZERO, Vector3.ONE, 0.05)
		_part(lake, n, _ball(0.015), Color.WHITE, Vector3(x * 0.115 + 0.018, 0.782, 0.302))
		_part(lake, n, _ball(0.095), Color("#aeb9c4"), Vector3(x * 0.075, 0.60, 0.285), Vector3.ZERO, Vector3(1.1, 0.85, 1))
		_part(lake, n, _ball(0.10), skin, Vector3(x * 0.34, 0.14, 0.10), Vector3(0.3, 0, x * 0.8), Vector3(0.6, 2.2, 1), 0.25)
		for k in 3:
			_part(lake, n, _tube(0.004, 0.004, 0.24), Color("#f4f1ea"), Vector3(x * 0.22, 0.60 + 0.03 * (k - 1), 0.33), Vector3(0, 0, PI / 2 + x * 0.16 * (k - 1)))
	return n
