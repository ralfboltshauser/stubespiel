extends Node3D
## Everything you can see of the Eisstock rink. No rules here; eisstock.gd drives it.

const Lake := preload("res://assets/winter/lake.gd")
const START_Z := 25.2
const BACK_Z := -3.75
const HALF_W := 2.5

var lake: Lake
var fans: Array[Node3D] = []
var stones: Array[Node3D] = []
var _colors: Array = []


func setup(colors: Array) -> void:
	_colors = colors
	lake = Lake.new()
	add_child(lake)
	lake.setup(true)
	var bank := lake.mesh("bank")
	lake.place(bank, Transform3D(Basis.IDENTITY, Vector3(2.62, 0, 12.2)))
	lake.place(bank, Transform3D(Basis(Vector3.UP, PI), Vector3(-2.62, 0, 12.2)))
	lake.place(bank, Transform3D(Basis(Vector3.UP, PI / 2).scaled(Vector3(1.25, 1.5, 0.27)), Vector3(0, 0, BACK_Z - 0.12)))
	var kerb := lake.mesh("kerb")
	for i in 8:
		for s in [-1, 1]:
			lake.place(kerb, Transform3D(Basis(Vector3.UP, 0.0 if s > 0 else PI), Vector3(s * (HALF_W + 0.07), 0, -1.7 + i * 4.0)))
	var tops_l: Array[Vector3] = []
	var tops_r: Array[Vector3] = []
	for i in 6:
		var z := -3.6 + i * 6.0
		for s in [-1, 1]:
			lake.lantern_post(Vector3(s * 3.45, 0.22, z), PI if s > 0 else 0.0, i == 0)
			(tops_r if s > 0 else tops_l).append(Vector3(s * 3.45, 2.46, z))
	lake.string_lights(tops_l)
	lake.string_lights(tops_r)
	lake.string_lights([tops_l[0], tops_r[0]] as Array[Vector3], 0.5)
	var n := colors.size()
	for i in n:
		var s := -1.0 if i % 2 == 0 else 1.0
		var z := -1.6 + (i / 2) * 1.75
		var p := Vector3(s * (4.75 + 0.25 * sin(i * 2.4)), 0.02, z)
		fans.append(lake.snowman(p, atan2(-p.x, 0.6 - p.z), colors[i], 0.92 + 0.10 * sin(i * 1.7)))
	_moving_setup()


## The stone model in a colour. Its node sits on the ice at the given point.
func add_stone(color_index: int, p: Vector2) -> Node3D:
	var me := lake.mesh_cached("stone")
	var n := lake.place(me, Transform3D(Basis.IDENTITY, Vector3(p.x, 0.001, p.y)))
	var col: Color = _colors[color_index % _colors.size()]
	for k in me.get_surface_count():
		match (me as ArrayMesh).surface_get_name(k).get_slice(".", 0):
			"granite": n.set_surface_override_material(k, _granite(1.0))
			"band": n.set_surface_override_material(k, _granite(0.0))
			"handle":
				var m := lake.plain(col, 0.28)
				m.clearcoat_enabled = true
				m.clearcoat_roughness = 0.08
				n.set_surface_override_material(k, m)
			"metal": n.set_surface_override_material(k, lake.plain(Color(0.75, 0.76, 0.78), 0.25, 1.0))
	var shade := MeshInstance3D.new()       # contact shadow; the ice takes no ambient occlusion
	shade.mesh = _shade_mesh()
	shade.position.y = 0.004
	shade.layers = Lake.L_ICE
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(shade)
	stones.append(n)
	return n


var _gran := {}
func _granite(polish: float) -> ShaderMaterial:
	if not _gran.has(polish):
		_gran[polish] = lake.shader_mat("granite", {"polish": polish, "base": Color(0.33, 0.35, 0.37) if polish > 0.5 else Color(0.48, 0.50, 0.52)})
	return _gran[polish]


var _shade: PlaneMesh
func _shade_mesh() -> PlaneMesh:
	if _shade == null:
		_shade = PlaneMesh.new()
		_shade.size = Vector2.ONE * 0.62
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(0.01, 0.03, 0.07, 0.75)
		m.albedo_texture = lake.puff_texture()
		_shade.material = m
	return _shade


# --- polished tracks ------------------------------------------------------------------------
const WEAR := Vector2i(96, 592)
var _wear: Image
var _wear_tex: ImageTexture
var _wear_dirty := false


func _wear_setup() -> void:
	_wear = Image.create_empty(WEAR.x, WEAR.y, false, Image.FORMAT_L8)
	_wear_tex = ImageTexture.create_from_image(_wear)
	lake.ice_mat.set_shader_parameter("wear", _wear_tex)


## Stones and brooms polish the pebble away; the track shows as a clearer line.
func polish(p: Vector2, width: float, amount: float) -> void:
	var c := Vector2((p.x + HALF_W) / (HALF_W * 2.0) * WEAR.x, (p.y - (11.6 - 15.4)) / 30.8 * WEAR.y)
	var r := width / (HALF_W * 2.0) * WEAR.x
	for y in range(maxi(0, int(c.y - 1)), mini(WEAR.y, int(c.y) + 2)):
		for x in range(maxi(0, int(c.x - r)), mini(WEAR.x, int(c.x + r) + 1)):
			var k := clampf(1.0 - absf(x + 0.5 - c.x) / r, 0.0, 1.0) * amount
			_wear.set_pixel(x, y, Color.from_hsv(0, 0, minf(1.0, _wear.get_pixel(x, y).r + k * 0.30)))
	_wear_dirty = true


# --- moving bits ----------------------------------------------------------------------------
var spray: GPUParticles3D
var broom: Node3D
var _broom_a := 0.0
var _broom_t := 0.0


func _moving_setup() -> void:
	_wear_setup()
	spray = GPUParticles3D.new()
	spray.amount = 160
	spray.lifetime = 0.8
	spray.emitting = false
	spray.local_coords = false
	spray.layers = Lake.L_ICE
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	m.emission_ring_axis = Vector3.UP
	m.emission_ring_radius = 0.19
	m.emission_ring_inner_radius = 0.12
	m.emission_ring_height = 0.01
	m.direction = Vector3(0, 0.6, 1)
	m.spread = 40.0
	m.initial_velocity_min = 0.2
	m.initial_velocity_max = 0.9
	m.gravity = Vector3(0, -1.6, 0)
	m.damping_min = 0.6
	m.damping_max = 1.6
	m.scale_min = 0.3
	m.scale_max = 1.0
	m.color_ramp = lake.fade_ramp(0.08, 0.35)
	spray.process_material = m
	spray.draw_pass_1 = lake.particle_quad(0.05, Color(0.90, 0.95, 1.0, 0.55))
	add_child(spray)
	broom = Node3D.new()
	broom.visible = false
	add_child(broom)
	var me := lake.mesh_cached("broom")
	var bb := me.get_aabb()
	var b := lake.place(me, Transform3D(Basis.IDENTITY, -Vector3(bb.get_center().x, bb.position.y, bb.get_center().z)), broom)
	b.scale = Vector3.ONE


## Draw everything once while the title is up, so no effect hitches on first use.
func prewarm() -> void:
	burst(Vector3(0, -0.4, -2.0), 8, 0.3)
	animate(Vector2(0, 20), Vector2(0, -3), 1.0, 0.05)
	tape(Vector2(0, 0.05), 1.0)
	lake.firework(Vector3(-4, -14, -330), Color.BLACK, 0.0)     # behind the hill


## Call every frame with the running stone. sweep 0..1 shows the broom working ahead of it.
func animate(pos: Vector2, vel: Vector2, sweep: float, dt: float) -> void:
	var v := vel.length()
	spray.emitting = v > 0.5
	spray.amount_ratio = clampf(v / 6.0 + sweep * 0.7, 0.05, 1.0)
	spray.position = Vector3(pos.x, 0.02, pos.y)
	_broom_a = move_toward(_broom_a, 1.0 if sweep > 0.08 and v > 0.0 else 0.0, dt * 5.0)
	broom.visible = _broom_a > 0.01
	if broom.visible:
		_broom_t += dt * (9.0 + 15.0 * sweep)
		var dir := vel.normalized() if v > 0.0 else Vector2(0, -1)
		var side := sin(_broom_t) * 0.20
		broom.position = Vector3(pos.x + dir.x * 0.42 + side, 0.004 + (1.0 - _broom_a) * 0.5, pos.y + dir.y * 0.42)
		broom.rotation = Vector3(-0.42, 0.35 + side * 0.6, side * 0.8)
		if v > 0.0:
			polish(Vector2(broom.position.x, broom.position.z), 0.17, 0.5 * sweep)
	if v > 0.0:
		polish(pos, 0.13, 0.55)
	if _wear_dirty:
		_wear_dirty = false
		_wear_tex.update(_wear)


## A burst of ice or snow.
func burst(at: Vector3, amount: int, power: float, size := 0.06) -> void:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = 1.1
	p.one_shot = true
	p.explosiveness = 0.95
	p.layers = Lake.L_ICE
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	m.emission_sphere_radius = 0.08
	m.direction = Vector3.UP
	m.spread = 75.0
	m.initial_velocity_min = 0.3 * power
	m.initial_velocity_max = 1.6 * power
	m.gravity = Vector3(0, -3.2, 0)
	m.damping_min = 0.4
	m.damping_max = 1.4
	m.scale_min = 0.3
	m.scale_max = 1.0
	m.color_ramp = lake.fade_ramp(0.04, 0.4)
	p.process_material = m
	p.draw_pass_1 = lake.particle_quad(size, Color(0.93, 0.96, 1.0, 0.8))
	p.position = at
	p.emitting = true
	add_child(p)
	p.finished.connect(p.queue_free)


func marker(p: Vector2, strength: float, color := Color.WHITE) -> void:
	lake.ice_mat.set_shader_parameter("marker", Vector4(p.x, p.y, 0.26, strength))
	lake.ice_mat.set_shader_parameter("marker_color", color)


# --- aiming ---------------------------------------------------------------------------------
var _way: MeshInstance3D


## The planned path as a glowing dashed ribbon on the ice; an empty path hides it.
func way(points: PackedVector2Array, color := Color.WHITE) -> void:
	if _way == null:
		_way = MeshInstance3D.new()
		_way.mesh = ImmediateMesh.new()
		_way.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.vertex_color_use_as_albedo = true
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_way.material_override = m
		add_child(_way)
	var im: ImmediateMesh = _way.mesh
	im.clear_surfaces()
	if points.size() < 3:
		return
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var gone := 0.0
	for i in points.size() - 1:
		var a := points[i]
		var b := points[i + 1]
		var l := a.distance_to(b)
		gone += l
		if l < 0.001 or fmod(gone, 1.0) > 0.68:
			continue
		var side := (b - a).orthogonal() / l
		# wider with distance, so it reads the same all the way down the sheet
		var u := gone / 25.0
		var w := side * lerpf(0.035, 0.085, u)
		var c := Color(color, clampf(gone * 0.6 - 0.3, 0.0, 0.85))
		for q: Vector2 in [a - w, a + w, b + w, a - w, b + w, b - w]:
			im.surface_set_color(c)
			im.surface_add_vertex(Vector3(q.x, 0.02, q.y))
	im.surface_end()


# --- measuring ------------------------------------------------------------------------------
var _tape: MeshInstance3D


## Brass measuring rod from the centre to the stone's near edge, t = 0..1 while it extends.
func tape(to: Vector2, t: float) -> void:
	if _tape == null:
		var m := BoxMesh.new()
		m.size = Vector3(0.030, 0.012, 1.0)
		var mat := lake.plain(Color(1.0, 0.78, 0.36), 0.25, 0.6)
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.70, 0.28)
		mat.emission_energy_multiplier = 1.1
		m.material = mat
		_tape = lake.place(m, Transform3D.IDENTITY)
	var l := to.length() * t
	_tape.visible = l > 0.02
	if _tape.visible:
		var d := to.normalized()
		_tape.transform = Transform3D(Basis.looking_at(Vector3(d.x, 0, d.y)).scaled_local(Vector3(1, 1, l)), Vector3(d.x, 0.0, d.y) * l * 0.5 + Vector3(0, 0.25, 0))


func hide_tape() -> void:
	if _tape:
		_tape.visible = false
