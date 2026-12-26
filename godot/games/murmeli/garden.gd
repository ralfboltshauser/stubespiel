extends Node3D
## The snowy vegetable garden: beds, holes, fence, shed, and the meshes of the marmots,
## the heaps of snow above their heads and the gardener's hammer. All built once.

const Lake := preload("res://assets/winter/lake.gd")
const G := 0.32                # height of the ground
const HALF := Vector2(5.9, 3.5)  # where everybody may go

var lake: Lake
var holes: Array[Vector3] = []
var marmot: ArrayMesh          # surface 0 takes the player's colour
var paws: ArrayMesh
var carrot: ArrayMesh
var heap: ArrayMesh            # surface 0 takes the player's colour
var hammer: ArrayMesh          # surface 0 takes the player's colour
var _m := {}


func setup(p_lake: Lake, people: int) -> void:
	lake = p_lake
	_materials()
	var rows: Array = [3, 3, 3] if people <= 4 else ([3, 4, 3] if people <= 7 else [4, 4, 4])
	for r in 3:
		var n: int = rows[r]
		for i in n:
			var gap := 3.75 if n == 3 else 3.15
			holes.append(Vector3((i - (n - 1) / 2.0) * gap + [0.25, -0.2, 0.25][r], G, (r - 1) * 2.75))
	_models()
	_ground()
	_beds()
	_fence()
	_shed()
	_lights()


# --- helpers -------------------------------------------------------------------------------

func _materials() -> void:
	var fur := lake.plain(Color("#a8693a"), 0.85)
	fur.rim_enabled = true
	fur.rim = 0.55
	fur.rim_tint = 0.6
	_m.fur = fur
	_m.light = lake.plain(Color("#f0cf9c"), 0.85)
	_m.dark = lake.plain(Color("#20150f"), 0.25)
	_m.white = lake.plain(Color("#fffdf5"), 0.35)
	_m.pink = lake.plain(Color("#e58a86"), 0.7)
	_m.orange = lake.plain(Color("#ff7a18"), 0.5)
	_m.orange.emission_enabled = true
	_m.orange.emission = Color("#ff6a10")
	_m.orange.emission_energy_multiplier = 0.22
	_m.green = lake.plain(Color("#4fa04a"), 0.7)
	_m.cabbage = lake.plain(Color("#86b86a"), 0.65)
	_m.snow = lake.snow_mat(0.6, 0.9, 0.8)
	_m.wood = lake.pbr("planks", Color(0.86, 0.62, 0.42))
	_m.wood.uv1_triplanar = true
	_m.old = lake.pbr("planks", Color(0.62, 0.46, 0.36), 0.8)
	_m.old.uv1_triplanar = true
	_m.rubber = lake.plain(Color("#d3382c"), 0.45)
	_m.soil = lake.pbr("bark", Color(0.50, 0.33, 0.23), 0.8)
	_m.soil.uv1_triplanar = true
	_m.tint = lake.plain(Color.WHITE)


## parts: [material name, mesh, transform]. One surface per material, in order of appearance.
func _merge(parts: Array) -> ArrayMesh:
	var by := {}
	for q: Array in parts:
		if not by.has(q[0]):
			by[q[0]] = [PackedVector3Array(), PackedVector3Array(), PackedVector2Array(), PackedInt32Array()]
		var b: Array = by[q[0]]
		var a: Array = (q[1] as PrimitiveMesh).get_mesh_arrays()
		var xf: Transform3D = q[2]
		var nb := xf.basis.inverse().transposed()
		var from: int = b[0].size()
		for v: Vector3 in a[Mesh.ARRAY_VERTEX]:
			b[0].append(xf * v)
		for v: Vector3 in a[Mesh.ARRAY_NORMAL]:
			b[1].append((nb * v).normalized())
		b[2].append_array(a[Mesh.ARRAY_TEX_UV])
		for k: int in a[Mesh.ARRAY_INDEX]:
			b[3].append(from + k)
	var out := ArrayMesh.new()
	for key: String in by:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = by[key][0]
		arr[Mesh.ARRAY_NORMAL] = by[key][1]
		arr[Mesh.ARRAY_TEX_UV] = by[key][2]
		arr[Mesh.ARRAY_INDEX] = by[key][3]
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		out.surface_set_material(out.get_surface_count() - 1, _m[key])
	return out


func _ball(at: Vector3, size: Vector3, rot := Vector3.ZERO, seg := 20) -> Array:
	var s := SphereMesh.new()
	s.radius = 0.5
	s.height = 1.0
	s.radial_segments = seg
	s.rings = seg / 2
	return [s, Transform3D(Basis.from_euler(rot) * Basis.from_scale(size), at)]


func _tube(at: Vector3, r_top: float, r_bot: float, h: float, rot := Vector3.ZERO, seg := 20) -> Array:
	var c := CylinderMesh.new()
	c.top_radius = r_top
	c.bottom_radius = r_bot
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return [c, Transform3D(Basis.from_euler(rot), at)]


func _ring(at: Vector3, r_in: float, r_out: float, squash := 1.0, rot := Vector3.ZERO) -> Array:
	var t := TorusMesh.new()
	t.inner_radius = r_in
	t.outer_radius = r_out
	t.rings = 28
	t.ring_segments = 12
	return [t, Transform3D(Basis.from_euler(rot) * Basis.from_scale(Vector3(1, squash, 1)), at)]


func _box(at: Vector3, size: Vector3, rot := Vector3.ZERO) -> Array:
	var b := BoxMesh.new()
	b.size = size
	return [b, Transform3D(Basis.from_euler(rot), at)]


# --- figures ---------------------------------------------------------------------------------

func _models() -> void:
	# marmot, 1.45 high, looks towards +Z
	var p := []
	p.append(["tint"] + _ring(Vector3(0, 0.74, 0.02), 0.20, 0.40, 0.8))                 # scarf
	p.append(["tint"] + _ball(Vector3(0.16, 0.60, 0.33), Vector3(0.17, 0.36, 0.10), Vector3(-0.15, 0, 0.12)))
	p.append(["tint"] + _ball(Vector3(0, 1.30, -0.04), Vector3(0.60, 0.46, 0.58)))      # hat
	p.append(["white"] + _ring(Vector3(0, 1.25, -0.03), 0.235, 0.345, 0.9, Vector3(-0.08, 0, 0)))
	p.append(["white"] + _ball(Vector3(0, 1.57, -0.05), Vector3.ONE * 0.19))
	p.append(["fur"] + _ball(Vector3(0, 0.36, 0), Vector3(0.84, 1.0, 0.76)))
	p.append(["fur"] + _ball(Vector3(0, 1.03, 0.02), Vector3(0.68, 0.62, 0.62)))
	for s: float in [-1.0, 1.0]:
		p.append(["fur"] + _ball(Vector3(s * 0.33, 1.20, -0.02), Vector3(0.18, 0.20, 0.10)))
		p.append(["pink"] + _ball(Vector3(s * 0.335, 1.20, 0.035), Vector3(0.11, 0.13, 0.05)))
		p.append(["light"] + _ball(Vector3(s * 0.12, 0.93, 0.27), Vector3(0.27, 0.23, 0.22)))
		p.append(["white"] + _ball(Vector3(s * 0.145, 1.10, 0.275), Vector3(0.155, 0.18, 0.09)))
		p.append(["dark"] + _ball(Vector3(s * 0.138, 1.095, 0.315), Vector3(0.095, 0.125, 0.06)))
		p.append(["white"] + _ball(Vector3(s * 0.138 + 0.022, 1.125, 0.343), Vector3.ONE * 0.034))
		p.append(["white"] + _box(Vector3(s * 0.037, 0.815, 0.345), Vector3(0.066, 0.12, 0.03), Vector3(0.1, 0, 0)))
	p.append(["dark"] + _ball(Vector3(0, 1.005, 0.385), Vector3(0.13, 0.09, 0.08)))
	p.append(["light"] + _ball(Vector3(0, 0.36, 0.14), Vector3(0.58, 0.78, 0.54)))
	marmot = _merge(p)

	p = []
	for s: float in [-1.0, 1.0]:
		p.append(["fur"] + _ball(Vector3(s * 0.23, 0.02, -0.06), Vector3(0.17, 0.17, 0.36), Vector3(0, s * -0.55, 0)))
		p.append(["fur"] + _ball(Vector3(s * 0.12, 0.03, 0.08), Vector3(0.15, 0.14, 0.15)))
	paws = _merge(p)

	p = []
	p.append(["orange"] + _tube(Vector3(0, 0.0, 0), 0.115, 0.018, 0.52))
	p.append(["orange"] + _ball(Vector3(0, 0.26, 0), Vector3(0.23, 0.11, 0.23)))
	for i in 4:
		var a := TAU * i / 4.0 + 0.4
		p.append(["green"] + _ball(Vector3(cos(a) * 0.07, 0.43, sin(a) * 0.07), Vector3(0.07, 0.34, 0.07), Vector3(sin(a) * 0.42, 0, -cos(a) * 0.42), 10))
	carrot = _merge(p)

	p = []
	p.append(["tint"] + _ball(Vector3(0, 0.26, 0), Vector3(0.50, 0.44, 0.50)))
	p.append(["white"] + _ball(Vector3(0, 0.50, 0), Vector3.ONE * 0.17))
	p.append(["white"] + _ring(Vector3(0, 0.27, 0), 0.20, 0.30, 0.8))
	p.append(["snow"] + _ball(Vector3(0, 0.02, 0), Vector3(1.05, 0.46, 0.95)))
	for i in 6:
		var a := i * 1.1
		p.append(["snow"] + _ball(Vector3(cos(a) * 0.46, 0.03, sin(a) * 0.42), Vector3(0.36, 0.22, 0.34), Vector3.ZERO, 12))
	heap = _merge(p)

	# hammer: handle along +Y from the hands, head across
	p = []
	p.append(["tint"] + _ball(Vector3(0, 0.02, 0), Vector3(0.25, 0.23, 0.25)))
	p.append(["tint"] + _ball(Vector3(0, 0.36, 0), Vector3(0.25, 0.23, 0.25)))
	p.append(["wood"] + _tube(Vector3(0, 0.55, 0), 0.055, 0.07, 1.5))
	var across := Vector3(PI / 2, 0, 0)
	p.append(["wood"] + _tube(Vector3(0, 1.35, 0), 0.36, 0.36, 0.66, across, 28))
	for s: float in [-1.0, 1.0]:
		p.append(["rubber"] + _tube(Vector3(0, 1.35, s * 0.40), 0.40, 0.40, 0.22, across, 28))
		p.append(["rubber"] + _ring(Vector3(0, 1.35, s * 0.49), 0.24, 0.42, 1.0, across))
		p.append(["dark"] + _ring(Vector3(0, 1.35, s * 0.24), 0.33, 0.385, 1.0, across))
	p.append(["white"] + _ball(Vector3(0, 1.35, 0), Vector3(0.12, 0.12, 0.12)))
	hammer = _merge(p)


func knit(c: Color) -> Material:
	return lake.shader_mat("knit", {"color": c, "stripes": 0.0})


# --- place -----------------------------------------------------------------------------------

func _height(x: float, z: float) -> float:
	var e := pow(pow(absf(x) / 9.4, 4.0) + pow(absf(z) / 6.6, 4.0), 0.25)
	var wild := smoothstep(0.72, 0.95, e)
	return lerpf(-0.25, G, smoothstep(1.12, 0.9, e)) + wild * 0.10 * (sin(x * 1.7 + z) + sin(z * 2.3 - x * 0.6)) * smoothstep(1.12, 0.95, e)


func _ground() -> void:
	var nx := 110
	var nz := 80
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for iz in nz + 1:
		for ix in nx + 1:
			var x := lerpf(-11.0, 11.0, float(ix) / nx)
			var z := lerpf(-7.8, 7.8, float(iz) / nz)
			st.set_uv(Vector2(x, z) * 0.2)
			st.set_normal(Vector3(_height(x - 0.1, z) - _height(x + 0.1, z), 0.2, _height(x, z - 0.1) - _height(x, z + 0.1)).normalized())
			st.add_vertex(Vector3(x, _height(x, z), z))
	for iz in nz:
		for ix in nx:
			var a := iz * (nx + 1) + ix
			for k: int in [a, a + 1, a + nx + 1, a + 1, a + nx + 2, a + nx + 1]:
				st.add_index(k)
	st.set_material(lake.snow_mat(0.28, 1.0, 0.8))
	lake.place(st.commit(), Transform3D.IDENTITY, self)


func _beds() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var bed := CapsuleMesh.new()
	bed.radius = 0.85
	bed.height = 13.2
	bed.radial_segments = 32
	bed.material = _m.soil
	var clods := []
	var snowy := []
	var tops := []
	var heads := []
	for r in 3:
		var z := (r - 1) * 2.75
		lake.place(bed, Transform3D(Basis.from_scale(Vector3(1, 0.085, 1)) * Basis(Vector3.FORWARD, PI / 2), Vector3(0, G, z)), self)
		for i in 46:
			var side := -1.0 if i % 2 == 0 else 1.0
			var at := Vector3(rng.randf_range(-6.4, 6.4), G + 0.02, z + side * rng.randf_range(0.74, 0.92))
			var s := rng.randf_range(0.22, 0.6)
			snowy.append(Transform3D(Basis.from_scale(Vector3(s * 1.6, s * 0.35, s * 0.8)), at))
		for i in 26:
			var s := rng.randf_range(0.06, 0.16)
			clods.append(Transform3D(Basis.from_scale(Vector3(s, s * 0.7, s)), Vector3(rng.randf_range(-6.3, 6.3), G + 0.07, z + rng.randf_range(-0.6, 0.6))))
		for x: float in [-6.35, 6.35]:
			heads.append(Transform3D(Basis(Vector3.UP, rng.randf() * 6.0), Vector3(x, G + 0.05, z)))
	for h in holes:
		for i in 13:
			var a := TAU * i / 13.0 + rng.randf() * 0.2
			var s := rng.randf_range(0.20, 0.34)
			clods.append(Transform3D(Basis(Vector3.UP, a).scaled(Vector3(s, s * 0.62, s)), h + Vector3(cos(a) * 0.70, 0.04, sin(a) * 0.60)))
		for q: Array in [[-1.12, -0.12], [1.10, -0.2], [0.98, 0.34]]:
			tops.append(Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.2, 0.2), rng.randf() * 6.0, rng.randf_range(-0.2, 0.2))).scaled(Vector3.ONE * rng.randf_range(0.95, 1.25)), h + Vector3(q[0], -0.06, q[1])))
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 14
	ball.rings = 7
	var dirt := ball.duplicate() as SphereMesh
	dirt.material = _m.soil
	var white := ball.duplicate() as SphereMesh
	white.material = _m.snow
	lake._multi(dirt, clods, false)
	lake._multi(white, snowy, false)
	lake._multi(carrot, tops, true)
	# cabbages at the ends of the beds
	var p := []
	p.append(["cabbage"] + _ball(Vector3(0, 0.26, 0), Vector3(0.52, 0.48, 0.52)))
	for i in 7:
		var a := TAU * i / 7.0
		p.append(["cabbage"] + _ball(Vector3(cos(a) * 0.31, 0.17, sin(a) * 0.31), Vector3(0.40, 0.10, 0.36), Vector3(sin(a) * -0.9, 0, cos(a) * 0.9), 12))
	p.append(["snow"] + _ball(Vector3(0, 0.46, 0), Vector3(0.40, 0.16, 0.40)))
	lake._multi(_merge(p), heads, true)
	# holes: dark in the middle, earth at the edge
	var g := Gradient.new()
	g.set_color(0, Color(0.012, 0.008, 0.008))
	g.set_color(1, Color(0.20, 0.12, 0.08))
	g.add_point(0.72, Color(0.03, 0.018, 0.014))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.56)
	t.fill_to = Vector2(0.5, 0.0)
	var hm := StandardMaterial3D.new()
	hm.albedo_texture = t
	hm.roughness = 1.0
	hm.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	var quad := PlaneMesh.new()
	quad.size = Vector2(1.42, 1.26)
	quad.material = hm
	var disc := ArrayMesh.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 32:
		for a: float in [-1.0, TAU * i / 32.0, TAU * (i + 1) / 32.0]:
			var v := Vector2.ZERO if a < 0.0 else Vector2.from_angle(a)
			st.set_normal(Vector3.UP)
			st.set_uv(v * 0.5 + Vector2(0.5, 0.5))
			st.add_vertex(Vector3(v.x * 0.70, 0, v.y * 0.60))
	st.set_material(hm)
	st.commit(disc)
	var spots := []
	for h in holes:
		spots.append(Transform3D(Basis.IDENTITY, h + Vector3(0, 0.085, 0)))
	lake._multi(disc, spots, false)


func _fence() -> void:
	var p := []
	p.append(["old"] + _box(Vector3(0, 0.5, 0), Vector3(0.20, 1.0, 0.06)))
	var tip := PrismMesh.new()
	tip.size = Vector3(0.20, 0.18, 0.06)
	p.append(["old", tip, Transform3D(Basis.IDENTITY, Vector3(0, 1.09, 0))])
	p.append(["snow"] + _ball(Vector3(0, 1.14, 0), Vector3(0.24, 0.13, 0.16), Vector3.ZERO, 12))
	var picket := _merge(p)
	var at := []
	for i in 41:
		var x := -7.8 + i * 0.39
		at.append(Transform3D(Basis(Vector3.FORWARD, sin(i * 2.7) * 0.05), Vector3(x, _height(x, -4.9) - 0.05 + 0.04 * sin(i * 1.9), -4.9)))
	for s: float in [-1.0, 1.0]:
		for i in 18:
			var z := -4.7 + i * 0.39
			at.append(Transform3D(Basis(Vector3.UP, PI / 2) * Basis(Vector3.FORWARD, sin(i * 1.7) * 0.05), Vector3(s * 7.95, _height(7.95, z) - 0.05, z)))
	lake._multi(picket, at, true)
	for y: float in [0.62, 1.02]:
		var q := _box(Vector3(0, y, -4.96), Vector3(15.9, 0.09, 0.06))
		lake.place(_merge([["old"] + q]), Transform3D.IDENTITY, self)
		for s: float in [-1.0, 1.0]:
			lake.place(_merge([["old"] + _box(Vector3(s * 8.01, y, -1.5), Vector3(0.06, 0.09, 6.9))]), Transform3D.IDENTITY, self)


func _shed() -> void:
	var glow := lake.plain(Color(1.0, 0.72, 0.36))
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.62, 0.26)
	glow.emission_energy_multiplier = 2.6
	_m.glow = glow
	var p := []
	p.append(["old"] + _box(Vector3(0, 1.1, 0), Vector3(3.0, 2.2, 2.2)))
	for s: float in [-1.0, 1.0]:
		p.append(["wood"] + _box(Vector3(s * 1.46, 1.1, 1.08), Vector3(0.16, 2.2, 0.16)))
		p.append(["wood"] + _box(Vector3(s * 0.90, 2.62, 0), Vector3(2.15, 0.10, 2.9), Vector3(0, 0, -s * 0.62)))
		p.append(["snow"] + _box(Vector3(s * 0.88, 2.76, 0), Vector3(2.12, 0.20, 2.85), Vector3(0, 0, -s * 0.62)))
		for i in 7:
			p.append(["snow"] + _ball(Vector3(s * 1.74, 2.13, -1.3 + i * 0.43), Vector3(0.36, 0.30, 0.56), Vector3.ZERO, 12))
	for i in 6:
		p.append(["snow"] + _ball(Vector3(0, 3.35, -1.2 + i * 0.48), Vector3(0.55, 0.30, 0.6), Vector3.ZERO, 12))
	for i in 4:                    # gable
		p.append(["old"] + _box(Vector3(0, 2.3 + i * 0.24, 0.0), Vector3(2.5 - i * 0.66, 0.25, 2.18)))
	p.append(["wood"] + _box(Vector3(-0.65, 0.9, 1.12), Vector3(0.95, 1.75, 0.08)))
	p.append(["glow"] + _box(Vector3(0.72, 1.35, 1.12), Vector3(0.86, 0.76, 0.05)))
	for q: Array in [[0.0, 0.40, 1.02, 0.08], [0.0, -0.40, 1.02, 0.08], [0.0, 0.0, 0.05, 0.76], [0.0, 0.0, 0.86, 0.05], [0.47, 0.0, 0.08, 0.86], [-0.47, 0.0, 0.08, 0.86]]:
		p.append(["white"] + _box(Vector3(0.72 + q[0], 1.35 + q[1], 1.16), Vector3(q[2], q[3], 0.06)))
	p.append(["snow"] + _ball(Vector3(0.72, 0.93, 1.2), Vector3(1.05, 0.16, 0.26)))
	lake.place(_merge(p), Transform3D(Basis(Vector3.UP, -0.32), Vector3(6.0, 0.0, -7.6)), self)
	lake.omni(Vector3(5.6, 1.9, -5.4), 5.5, 2.2)
	# scarecrow by the fence
	p = []
	p.append(["old"] + _tube(Vector3(0, 0.9, 0), 0.06, 0.07, 1.9))
	p.append(["old"] + _tube(Vector3(0, 1.35, 0), 0.05, 0.05, 1.7, Vector3(0, 0, PI / 2)))
	p.append(["rubber"] + _tube(Vector3(0, 1.10, 0), 0.24, 0.42, 0.85))
	p.append(["light"] + _ball(Vector3(0, 1.78, 0), Vector3(0.46, 0.48, 0.44)))
	p.append(["orange"] + _tube(Vector3(0, 1.76, 0.32), 0.0, 0.05, 0.26, Vector3(PI / 2, 0, 0)))
	for s: float in [-1.0, 1.0]:
		p.append(["dark"] + _ball(Vector3(s * 0.09, 1.86, 0.20), Vector3.ONE * 0.06))
		p.append(["rubber"] + _tube(Vector3(s * 0.5, 1.33, 0), 0.13, 0.13, 0.7, Vector3(0, 0, PI / 2)))
		p.append(["light"] + _ball(Vector3(s * 0.90, 1.33, 0), Vector3(0.22, 0.26, 0.2)))
	p.append(["wood"] + _tube(Vector3(0, 1.97, 0), 0.46, 0.50, 0.05))
	p.append(["wood"] + _tube(Vector3(0, 2.12, 0), 0.20, 0.27, 0.28))
	p.append(["snow"] + _ball(Vector3(0, 2.26, 0), Vector3(0.42, 0.14, 0.42)))
	lake.place(_merge(p), Transform3D(Basis(Vector3.UP, 0.35).scaled(Vector3.ONE * 1.1), Vector3(-5.2, 0.1, -5.7)), self)


func _lights() -> void:
	var back: Array[Vector3] = []
	for x: float in [-7.6, -2.6, 2.6, 7.6]:
		lake.lantern_post(Vector3(x, 0.32, -4.6), PI if x > 0 else 0.0)
		back.append(Vector3(x, 2.5, -4.6))
	lake.string_lights(back, 0.35)
	for s: float in [-1.0, 1.0]:
		lake.lantern_post(Vector3(s * 7.7, 0.3, 1.9), PI if s > 0 else 0.0)
		lake.string_lights([Vector3(s * 7.6, 2.5, -4.6), Vector3(s * 7.7, 2.5, 1.9)] as Array[Vector3], 0.4)
	var lamp := lake.omni(Vector3(-2.5, 7.0, 4.5), 17.0, 5.0, true)   # warm light over the beds
	lamp.omni_attenuation = 0.7
	lamp.light_volumetric_fog_energy = 0.0
	lamp.shadow_blur = 1.5
