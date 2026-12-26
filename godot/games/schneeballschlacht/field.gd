extends Node3D
## The place: two snowy banks with a frozen brook between them, houses, forts that crumble,
## and pools for everything that flies about (balls, snow puffs, parachutes).

const G := 0.24                # height of the snow the men stand on
const X_IN := 1.95             # a man may go from here ...
const X_OUT := 8.3             # ... to here, on his side
const Z_MAX := 3.8
const WALL_X := 3.7
const COL_W := 0.58
const LEVELS := 3
const LEVEL_H := 0.47
const TEAM := [Color("#ff4a3d"), Color("#3f8cff")]
const MAX_BALLS := 40
const TRAIL := 7

var lake: Node3D
var cols: Array = [[], []]     # per team: {z, hp, max}
var block_hp := 1
var ball_mesh: ArrayMesh
var snow: ShaderMaterial
var _walls: MultiMesh
var _balls: MultiMesh
var _trail: MultiMesh
var _dots: MultiMesh           # shadow of each ball and where it lands
var _puffs: Array[CPUParticles3D] = []
var _lumps: Array[CPUParticles3D] = []
var _pi := 0
var _li := 0


func setup(p_lake: Node3D) -> void:
	lake = p_lake
	snow = lake.snow_mat(0.5, 0.9, 0.8)
	_night()
	_banks()
	_houses()
	_deco()
	_make_walls()
	_make_balls()
	_make_puffs()


static func side(team: int) -> float:
	return -1.0 if team == 0 else 1.0


# --- the place ------------------------------------------------------------------------------

func _night() -> void:
	lake.key.light_energy = 0.3
	lake.key.light_color = Color(0.72, 0.80, 1.0)
	lake.env.ambient_light_energy = 0.42
	(lake.env.sky.sky_material as ShaderMaterial).set_shader_parameter("energy", 0.5)


func _height(x: float, z: float, wob: float) -> float:
	var edge := 1.22 + 0.13 * sin(z * 1.3 + wob) + 0.07 * sin(z * 3.1 + wob * 2.0)
	var y := G * sqrt(smoothstep(edge - 0.02, edge + 0.42, x)) - 0.03
	y += 0.09 * exp(-pow((x - edge - 0.42) * 4.0, 2.0)) * (0.7 + 0.3 * sin(z * 2.3 + wob))
	var out := maxf(maxf(x - 8.9, absf(z) - 4.45), 0.0)
	y += 0.42 * smoothstep(0.0, 0.7, out) * (0.8 + 0.2 * sin(x * 1.9 + z * 1.4)) * smoothstep(edge, edge + 1.0, x)
	return y - 0.65 * smoothstep(3.6, 6.5, maxf(x - 8.9, absf(z) - 4.45))


func _banks() -> void:
	for t in 2:
		var s := side(t)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var nx := 90
		var nz := 96
		for i in nx + 1:
			var x := 1.0 + 15.0 * pow(float(i) / nx, 1.6)
			for k in nz + 1:
				var z := lerpf(-11.5, 11.5, float(k) / nz)
				st.set_uv(Vector2(x, z))
				st.add_vertex(Vector3(s * x, _height(x, z, t * 1.9), z))
		for i in nx:
			for k in nz:
				var a := i * (nz + 1) + k
				var b := a + nz + 1
				var q := [a, b, a + 1, a + 1, b, b + 1] if s > 0.0 else [a, a + 1, b, a + 1, b + 1, b]
				for v in q:
					st.add_index(v)
		st.generate_normals()
		var me := st.commit()
		if me.surface_get_arrays(0)[Mesh.ARRAY_NORMAL][0].y < 0.0:
			push_warning("bank normals point down")
		me.surface_set_material(0, lake.snow_mat(0.22, 1.0, 0.9))
		lake.place(me, Transform3D.IDENTITY)


func _houses() -> void:
	for h: Array in [["chalet_b", -11.5, -13.5, 0.35, 0.62], ["chalet_a", -3.6, -14.8, 0.08, 0.6], ["chalet_c", 4.6, -14.4, -0.10, 0.62], ["chalet_b", 12.6, -13.0, -0.4, 0.62]]:
		var b := Basis(Vector3.UP, h[3]).scaled(Vector3.ONE * float(h[4]))
		var at := Vector3(h[1], 0.1, h[2])
		lake.place(lake.mesh_cached(h[0]), Transform3D(b, at))
		var l: OmniLight3D = lake.omni(at + b * Vector3(0, 3.0, 8.0), 9.0, 2.6)
		l.light_volumetric_fog_energy = 0.6
	var firs := {"fir_a": [], "fir_b": []}
	for f: Array in [[-7.6, -11.0, 0.34], [0.6, -11.4, 0.40], [8.9, -10.6, 0.36], [-13.2, -7.0, 0.42], [13.6, -6.4, 0.42], [-14.6, -2.0, 0.36], [15.0, -1.0, 0.4]]:
		firs["fir_a" if firs.fir_a.size() <= firs.fir_b.size() else "fir_b"].append(Transform3D(Basis(Vector3.UP, f[0]).scaled(Vector3.ONE * float(f[2])), Vector3(f[0], 0.1, f[1])))
	for k in firs:
		lake._multi(lake.mesh_cached(k), firs[k], true)


func _deco() -> void:
	for t in 2:
		var s := side(t)
		lake.lantern_post(Vector3(s * 1.9, G, -4.7), PI if s > 0 else 0.0, t == 0)
		lake.lantern_post(Vector3(s * 8.9, G + 0.1, -4.6), PI if s > 0 else 0.0)
		lake.lantern_post(Vector3(s * 9.3, G + 0.1, 3.4), PI if s > 0 else 0.0)
		_flag(Vector3(s * 4.9, G, -4.75), t)
		var l: OmniLight3D = lake.omni(Vector3(s * 5.4, 4.2, 1.0), 9.0, 1.5)
		l.light_color = Color(1.0, 0.80, 0.58).lerp(TEAM[t], 0.16)
	# garlands over the street, hung on tall poles
	var wood: Material = lake.material("beam")
	for x: float in [-10.6, -3.4, 3.4, 10.6]:
		var c := CylinderMesh.new()
		c.top_radius = 0.05
		c.bottom_radius = 0.08
		c.height = 4.0
		c.material = wood
		lake.place(c, Transform3D(Basis.IDENTITY, Vector3(x, 2.0, -6.2)))
	var line: Array[Vector3] = [Vector3(-10.6, 3.9, -6.2), Vector3(-3.4, 3.9, -6.2), Vector3(3.4, 3.9, -6.2), Vector3(10.6, 3.9, -6.2)]
	lake.string_lights(line, 0.55, 0.38)
	var back: Array[Vector3] = [Vector3(-3.4, 3.9, -6.2), Vector3(-2.2, 3.4, -10.4), Vector3(3.4, 3.9, -6.2), Vector3(5.0, 3.4, -10.2), Vector3(10.6, 3.9, -6.2)]
	lake.string_lights(back, 0.4, 0.42)
	_bridge()


func _bridge() -> void:
	var m: Material = lake.material("planks")
	var plank := BoxMesh.new()
	plank.size = Vector3(0.27, 0.07, 1.3)
	plank.material = m
	var rail := BoxMesh.new()
	rail.size = Vector3(0.36, 0.08, 0.08)
	rail.material = lake.material("beam")
	var post := BoxMesh.new()
	post.size = Vector3(0.08, 0.6, 0.08)
	post.material = rail.material
	var cap := SphereMesh.new()
	cap.radius = 0.16
	cap.height = 0.14
	cap.material = snow
	var a := []
	var b := []
	var c := []
	var e := []
	for i in 13:
		var k := (i - 6) / 6.0
		var x := k * 1.85
		var y := G + 0.62 * (1.0 - k * k)
		var tilt := Basis(Vector3.BACK, atan(-0.67 * k))
		a.append(Transform3D(tilt, Vector3(x, y, -6.0)))
		for z: float in [-6.6, -5.4]:
			b.append(Transform3D(tilt, Vector3(x, y + 0.58, z)))
			if i % 3 == 0:
				c.append(Transform3D(Basis.IDENTITY, Vector3(x, y + 0.3, z)))
			e.append(Transform3D(tilt.scaled(Vector3(1.35, 0.7, 0.7)), Vector3(x, y + 0.63, z)))
	for q: Array in [[plank, a], [rail, b], [post, c], [cap, e]]:
		lake._multi(q[0], q[1], false)


func _flag(at: Vector3, team: int) -> void:
	var pole := CylinderMesh.new()
	pole.top_radius = 0.035
	pole.bottom_radius = 0.05
	pole.height = 3.0
	pole.material = lake.material("beam")
	lake.place(pole, Transform3D(Basis.IDENTITY, at + Vector3(0, 1.5, 0)))
	var foot := lake.place(ball_shape(), Transform3D(Basis.from_scale(Vector3(0.5, 0.3, 0.45)), at)) as MeshInstance3D
	foot.material_override = snow
	var p := PlaneMesh.new()
	p.size = Vector2(1.5, 0.95)
	p.subdivide_width = 14
	p.subdivide_depth = 2
	p.orientation = PlaneMesh.FACE_Z
	var sh := Shader.new()
	sh.code = "shader_type spatial;\nrender_mode cull_disabled;\nuniform vec3 col : source_color;\nvoid vertex() {\n\tfloat k = UV.x;\n\tVERTEX.z += sin(k * 7.0 - TIME * 4.5) * 0.13 * k;\n\tVERTEX.y += sin(k * 5.0 - TIME * 3.6) * 0.05 * k;\n}\nvoid fragment() {\n\tvec2 p = (UV - 0.5) * vec2(1.5, 0.95);\n\tfloat star = smoothstep(0.27, 0.25, length(p));\n\tALBEDO = mix(col, vec3(0.95), star);\n\tEMISSION = ALBEDO * 0.35;\n\tROUGHNESS = 0.9;\n}\n"
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("col", TEAM[team])
	p.material = m
	lake.place(p, Transform3D(Basis.IDENTITY, at + Vector3(0.77, 2.45, 0)))


## A sphere pushed towards a cube (k < 1) and made lumpy, for blocks and balls of snow.
func lumpy(k: float, lump: float, rings := 12) -> ArrayMesh:
	var s := SphereMesh.new()
	s.radius = 1.0
	s.height = 2.0
	s.radial_segments = rings * 2
	s.rings = rings
	var arr := s.get_mesh_arrays()
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	for i in v.size():
		var p := v[i]
		p = Vector3(signf(p.x) * pow(absf(p.x), k), signf(p.y) * pow(absf(p.y), k), signf(p.z) * pow(absf(p.z), k))
		v[i] = p * (1.0 + lump * (sin(p.x * 5.0 + p.y * 3.0) + sin(p.y * 6.0 - p.z * 4.0) + sin(p.z * 5.3 + p.x * 2.0)) / 3.0)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_TANGENT] = null
	var st := SurfaceTool.new()
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	st.create_from(am, 0)
	st.generate_normals()
	return st.commit()


func ball_shape() -> ArrayMesh:
	if ball_mesh == null:
		ball_mesh = lumpy(1.0, 0.05)
		ball_mesh.surface_set_material(0, lake.snow_mat(1.2, 0.9, 0.8, true))
	return ball_mesh


func _pool(me: Mesh, n: int, colors := false, shadows := false) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = colors
	mm.mesh = me
	mm.instance_count = n
	for i in n:
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3(0, -5, 0)))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.custom_aabb = AABB(Vector3(-20, -6, -20), Vector3(40, 30, 40))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mm


# --- walls ----------------------------------------------------------------------------------

func _make_walls() -> void:
	var b := lumpy(0.42, 0.05, 9)
	b.surface_set_material(0, lake.snow_mat(0.9, 1.0, 0.8))
	_walls = _pool(b, 2 * 9 * LEVELS, false, true)
	for t in 2:
		for i in 9:
			cols[t].append({"z": (i / 3 - 1) * 2.9 + (i % 3 - 1) * COL_W, "hp": 0})


func raise_walls(hp: int) -> void:
	block_hp = hp
	for t in 2:
		for i in 9:
			cols[t][i].hp = hp * (LEVELS if i % 3 != 1 else LEVELS)
			_show_col(t, i)


func _show_col(t: int, i: int) -> void:
	var c: Dictionary = cols[t][i]
	for l in LEVELS:
		var hp := clampi(int(c.hp) - l * block_hp, 0, block_hp)
		var k := 0.001 if hp == 0 else (1.0 if hp == block_hp else 0.8)
		var yaw := sin(i * 7.7 + l * 3.1 + t) * 0.09 + (0.35 if k == 0.8 else 0.0)
		var size := Vector3(0.31, LEVEL_H * 0.53, COL_W * 0.52) * k * (1.0 + 0.05 * sin(i * 3.3 + l * 5.0))
		var at := Vector3(side(t) * WALL_X + sin(i * 2.1 + l * 4.0) * 0.035, G + LEVEL_H * (l + 0.5 * k), float(c.z) + (COL_W * 0.25 if l == 1 and i % 3 == 0 else 0.0))
		_walls.set_instance_transform((t * 9 + i) * LEVELS + l, Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(size), at))


func top_of(t: int, i: int) -> float:
	return 0.0 if cols[t][i].hp <= 0 else G + LEVEL_H * ceilf(float(cols[t][i].hp) / block_hp)


## The column a ball at `at` runs into, or -1.
func wall_at(t: int, at: Vector3, r: float) -> int:
	for i in 9:
		if absf(cols[t][i].z - at.z) < COL_W * 0.5 + r * 0.4 and at.y - r * 0.3 < top_of(t, i):
			return i
	return -1


func smash(t: int, i: int, power: int) -> void:
	for k in range(maxi(0, i - (1 if power > 1 else 0)), mini(9, i + (2 if power > 1 else 1))):
		if absf(cols[t][k].z - cols[t][i].z) > COL_W * 1.5 or cols[t][k].hp <= 0:
			continue
		var y := top_of(t, k)
		cols[t][k].hp = maxi(0, cols[t][k].hp - power)
		_show_col(t, k)
		burst(Vector3(side(t) * WALL_X, y - 0.2, cols[t][k].z), 0.8, true)


## Keep a man out of the walls that still stand.
func keep_out(m: Node3D, t: int) -> void:
	var gap := absf(m.position.x) - WALL_X
	if absf(gap) > 0.72:
		return
	for i in 9:
		if cols[t][i].hp > 0 and absf(cols[t][i].z - m.position.z) < COL_W * 0.5 + 0.2:
			m.position.x = side(t) * (WALL_X + (0.72 if gap >= 0.0 else -0.72))
			return


# --- balls ----------------------------------------------------------------------------------

func _make_balls() -> void:
	_balls = _pool(ball_shape(), MAX_BALLS, false, true)
	var s := SphereMesh.new()
	s.radius = 1.0
	s.height = 2.0
	s.radial_segments = 12
	s.rings = 6
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	s.material = m
	_trail = _pool(s, MAX_BALLS * TRAIL, true)
	var q := PlaneMesh.new()
	q.size = Vector2.ONE * 2.0
	var dm := m.duplicate() as StandardMaterial3D
	dm.albedo_texture = lake.puff_texture()
	q.material = dm
	_dots = _pool(q, MAX_BALLS * 2, true)


static func along(b: Dictionary, t: float) -> Vector3:
	var k: float = t / b.dur
	var p: Vector3 = (b.from as Vector3).lerp(b.to, k)
	p.y += 4.0 * b.arc * k * (1.0 - k)
	return p


func show_balls(balls: Array) -> void:
	var gone := Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3(0, -5, 0))
	for i in MAX_BALLS:
		if i >= balls.size():
			if _balls.get_instance_transform(i).origin.y > -4.0:
				_balls.set_instance_transform(i, gone)
				_dots.set_instance_transform(i * 2, gone)
				_dots.set_instance_transform(i * 2 + 1, gone)
				for k in TRAIL:
					_trail.set_instance_transform(i * TRAIL + k, gone)
			continue
		var b: Dictionary = balls[i]
		var p := along(b, b.t)
		var c: Color = TEAM[b.team]
		_balls.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(b.t * 9.0, 0, b.t * 7.0)).scaled(Vector3.ONE * float(b.r)), p))
		_dots.set_instance_transform(i * 2, Transform3D(Basis.from_scale(Vector3.ONE * float(b.r) * 1.7), Vector3(p.x, G + 0.03, p.z)))
		_dots.set_instance_color(i * 2, Color(0.02, 0.04, 0.10, 0.6))
		var near := clampf(b.t / b.dur, 0.0, 1.0)
		_dots.set_instance_transform(i * 2 + 1, Transform3D(Basis.from_scale(Vector3.ONE * (float(b.r) * 1.6 + 0.9 * (1.0 - near) + 0.25)), Vector3(b.to.x, G + 0.035, b.to.z)))
		_dots.set_instance_color(i * 2 + 1, Color(c, 0.6 * near))
		for k in TRAIL:
			var t := maxf(0.0, float(b.t) - 0.018 * (k + 1))
			var f := 1.0 - float(k) / TRAIL
			_trail.set_instance_transform(i * TRAIL + k, Transform3D(Basis.from_scale(Vector3.ONE * float(b.r) * (0.35 + 0.6 * f)), along(b, t)))
			_trail.set_instance_color(i * TRAIL + k, Color(c.lightened(0.15), 0.5 * f))


# --- snow in the air --------------------------------------------------------------------------

func _make_puffs() -> void:
	var quad: Mesh = lake.particle_quad(0.42, Color(0.95, 0.97, 1.0, 0.8))
	var chunk := lumpy(1.0, 0.12, 4)
	chunk.surface_set_material(0, lake.snow_mat(1.5, 0.6, 0.6, true))
	var ramp := Curve.new()
	ramp.add_point(Vector2(0, 1))
	ramp.add_point(Vector2(0.6, 0.8))
	ramp.add_point(Vector2(1, 0))
	for i in 26:
		var p := CPUParticles3D.new()
		var soft := i < 14
		p.mesh = quad if soft else chunk
		p.amount = 20 if soft else 13
		p.one_shot = true
		p.explosiveness = 0.97
		p.lifetime = 0.75 if soft else 0.9
		p.direction = Vector3.UP
		p.spread = 80.0
		p.initial_velocity_min = 1.0 if soft else 2.0
		p.initial_velocity_max = 4.2 if soft else 5.6
		p.gravity = Vector3(0, -4.0 if soft else -14.0, 0)
		p.scale_amount_min = 0.5 if soft else 0.04
		p.scale_amount_max = 1.7 if soft else 0.13
		p.scale_amount_curve = ramp
		p.position = Vector3(0, -8, 0)
		p.emitting = true          # once below the ground, so nothing hitches later
		add_child(p)
		(_puffs if soft else _lumps).append(p)


func burst(at: Vector3, power := 1.0, chunks := true) -> void:
	var p := _puffs[_pi]
	_pi = (_pi + 1) % _puffs.size()
	p.position = at
	p.scale = Vector3.ONE * power
	p.restart()
	if chunks:
		p = _lumps[_li]
		_li = (_li + 1) % _lumps.size()
		p.position = at
		p.scale = Vector3.ONE * power
		p.restart()


# --- presents on parachutes -------------------------------------------------------------------

func make_gift() -> Node3D:
	var n := Node3D.new()
	add_child(n)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 40
	for i in seg:
		st.set_color(Color("#ffb52e") if (i / 5) % 2 == 0 else Color("#fff3dc"))
		for r in 6:
			var q := []
			for e: Vector2i in [Vector2i(i, r), Vector2i(i + 1, r), Vector2i(i, r + 1), Vector2i(i + 1, r + 1)]:
				var a := TAU * e.x / seg
				var b := PI * 0.5 * e.y / 6.0
				var bulge := 1.0 - 0.10 * pow(absf(cos(a * 4.0)), 3.0) * e.y / 6.0
				q.append(Vector3(cos(a) * sin(b) * bulge, cos(b) * 0.72, sin(a) * sin(b) * bulge))
			for v: int in [0, 1, 2, 1, 3, 2]:
				st.add_vertex(q[v])
	st.generate_normals()
	var cm := StandardMaterial3D.new()
	cm.vertex_color_use_as_albedo = true
	cm.cull_mode = BaseMaterial3D.CULL_DISABLED
	cm.emission_enabled = true
	cm.emission = Color(0.5, 0.3, 0.1)
	cm.emission_energy_multiplier = 0.5
	var chute := Node3D.new()
	chute.name = "Chute"
	n.add_child(chute)
	var dome := lake.place(st.commit(), Transform3D(Basis.IDENTITY, Vector3(0, 1.55, 0)), chute) as MeshInstance3D
	dome.material_override = cm
	var im := ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_LINES)
	for i in 8:
		im.surface_add_vertex(Vector3(0, 0.45, 0))
		im.surface_add_vertex(Vector3(cos(TAU * i / 8), 1.55, sin(TAU * i / 8)))
	im.surface_end()
	lake.place(im, Transform3D.IDENTITY, chute).material_override = lake.plain(Color(0.9, 0.85, 0.75))
	var big := Node3D.new()
	big.name = "Big"
	n.add_child(big)
	lake.place(ball_shape(), Transform3D(Basis.from_scale(Vector3.ONE * 0.52), Vector3.ZERO), big)
	var band := TorusMesh.new()
	band.inner_radius = 0.49
	band.outer_radius = 0.57
	band.material = lake.plain(Color("#e8402f"), 0.6)
	lake.place(band, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3.ZERO), big)
	lake.place(band, Transform3D(Basis(Vector3.BACK, PI / 2.0), Vector3.ZERO), big)
	var three := Node3D.new()
	three.name = "Three"
	n.add_child(three)
	for i in 3:
		lake.place(ball_shape(), Transform3D(Basis.from_scale(Vector3.ONE * 0.27), Vector3(cos(TAU * i / 3) * 0.3, -0.05, sin(TAU * i / 3) * 0.3)), three)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.56
	ring.outer_radius = 0.65
	ring.material = lake.plain(Color("#ffb52e"), 0.5)
	lake.place(ring, Transform3D(Basis.IDENTITY, Vector3(0, -0.12, 0)), three)
	var glow := MeshInstance3D.new()
	var gq: QuadMesh = lake.particle_quad(2.6, Color(1.0, 0.7, 0.25, 0.4), true)
	(gq.material as StandardMaterial3D).billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	glow.mesh = gq
	n.add_child(glow)
	n.position.y = -9.0
	return n
