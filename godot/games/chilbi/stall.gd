extends Node3D
## The market stall with its cans, the snowball and the cheeky snowman: everything you
## see plus the physics (Jolt rigid bodies). Points and turns live in chilbi.gd.

signal smash(at: Vector3, strength: float)   # the ball hits something for the first time
signal fell(gold: bool, at: Vector3)          # one can is down
signal cheeky_hit(at: Vector3)
signal clink(at: Vector3, strength: float)

const Lake := preload("res://assets/winter/lake.gd")
const TOP := 0.9               # counter height
const R := 0.155               # can
const H := 0.38
const GAP := 0.314             # between can centres
const BALL_R := 0.17
const HAND := Vector3(0, 1.55, 7.2)
const PLANE_Z := 0.18          # the ball should cross the front of the cans here
const AIM_X := 1.5             # full aim points this far beside the middle
const IDEAL_POWER := 0.58
const CURVE := 0.75            # metres a fully turned wrist bends the throw
const LIFT := 2.1              # metres higher per unit of power; a weak throw drops less
const HIT_MASS := 1.5
const CHEEKY_X := 0.0
const CHEEKY_Z := -0.62
const TICKS := 120
const COLORS := [Color("#d9402f"), Color("#2f7d5b"), Color("#2f6fc0"), Color("#e8a02c"), Color("#8a4fa8")]

var lake: Lake
var fans: Array[Node3D] = []
var cans: Array[Dictionary] = []   # {body, home, down, gold}
var ball: RigidBody3D = null
var ball_hit := false
var ball_t := 0.0
var height := 1.5              # of the present tower
var cheeky_on := false
var cheeky_up := 0.0           # 0 hidden .. 1 fully up
var _cheeky_want := false
var _cheeky_t := 0.0
var _cheeky_hold := false
var _cheeky_dizzy := 0.0
var _cheeky: Node3D
var _sign: Node3D
var _sign_text: Label3D
var _curve := 0.0
var _trail: GPUParticles3D
var _t := 0.0
var _old_ticks := 60


func _enter_tree() -> void:
	_old_ticks = Engine.physics_ticks_per_second
	Engine.physics_ticks_per_second = TICKS


func _exit_tree() -> void:
	Engine.physics_ticks_per_second = _old_ticks


func setup(colors: Array) -> void:
	lake = Lake.new()
	add_child(lake)
	lake.setup(false, Vector4(0, 2.5, 8.5, 0))
	_build_stall()
	_build_ground()
	for i in colors.size():
		var s := -1.0 if i % 2 == 0 else 1.0
		var r := i / 2
		var p := Vector3(s * (3.05 + 0.72 * (r % 2)), 0.0, 0.3 + r * 0.5)
		fans.append(lake.snowman(p, atan2(-p.x * 0.8, 4.6 - p.z), colors[i], 0.62 + 0.05 * sin(i * 1.7)))
	_build_cheeky()


# --- building ---------------------------------------------------------------------------------

func _wood(n: String, tint: Color, scale_ := 0.7) -> StandardMaterial3D:
	var m := lake.pbr(n, tint)
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * scale_
	return m


func _box(size: Vector3, at: Vector3, m: Material, rot := Vector3.ZERO, parent: Node = self) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	b.material = m
	return lake.place(b, Transform3D(Basis.from_euler(rot), at), parent)


func _static(size: Vector3, at: Vector3, bounce := 0.1) -> void:
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	b.add_child(c)
	b.position = at
	var pm := PhysicsMaterial.new()
	pm.friction = 0.7
	pm.bounce = bounce
	b.physics_material_override = pm
	add_child(b)


func _build_ground() -> void:
	_static(Vector3(40, 1, 40), Vector3(0, -0.5, 0))
	_static(Vector3(4.4, TOP, 0.72), Vector3(0, TOP / 2.0, 0))
	_static(Vector3(4.8, 5, 0.2), Vector3(0, 2.5, -1.85), 0.25)
	for s: float in [-1.0, 1.0]:
		_static(Vector3(0.2, 5, 1.6), Vector3(s * 2.35, 2.5, -1.05), 0.25)


func _build_stall() -> void:
	var planks := _wood("planks", Color(0.72, 0.52, 0.38))
	var dark := _wood("planks", Color(0.36, 0.25, 0.20))
	var beam := _wood("beam", Color(0.70, 0.55, 0.42), 1.2)
	var red := lake.plain(Color("#b5281f"), 0.85)
	var cream := lake.plain(Color("#f3e6cd"), 0.85)
	# counter with a cloth
	_box(Vector3(4.4, TOP - 0.06, 0.66), Vector3(0, (TOP - 0.06) / 2.0, 0), planks)
	_box(Vector3(4.6, 0.06, 0.76), Vector3(0, TOP - 0.03, 0), beam)
	for i in 14:
		var x := -2.145 + i * 0.33
		var m: Material = red if i % 2 == 0 else cream
		_box(Vector3(0.33, 0.26, 0.025), Vector3(x, TOP - 0.19, 0.36), m)
		_scallop(Vector3(x, TOP - 0.32, 0.36), 0.165, m)
	# back and sides
	_box(Vector3(4.7, 3.9, 0.1), Vector3(0, 1.95, -1.76), dark)
	for s: float in [-1.0, 1.0]:
		_box(Vector3(0.08, 3.6, 1.5), Vector3(s * 2.3, 1.8, -1.02), dark)
		_box(Vector3(0.15, 3.7, 0.15), Vector3(s * 2.3, 1.85, 0.42), beam)
		_box(Vector3(0.12, 0.12, 0.9), Vector3(s * 2.3, 3.05, 0.62), beam, Vector3(-0.7, 0, 0))
	# striped roof
	var tilt := atan2(0.75, 2.9)
	for i in 16:
		var x := -2.625 + i * 0.35
		var m: Material = red if i % 2 == 0 else cream
		_box(Vector3(0.35, 0.05, 3.0), Vector3(x, 3.92, -0.45), m, Vector3(tilt, 0, 0))
		_box(Vector3(0.35, 0.26, 0.03), Vector3(x, 3.42, 1.02), m)
		_scallop(Vector3(x, 3.29, 1.02), 0.175, m)
	# snow on the roof
	var snow := lake.snow_mat(0.6, 0.9, 1.0)
	_box(Vector3(5.6, 0.10, 2.9), Vector3(0, 4.0, -0.5), snow, Vector3(tilt, 0, 0))
	for i in 13:
		var sp := SphereMesh.new()
		sp.radius = 0.34 + 0.07 * sin(i * 2.3)
		sp.height = sp.radius * 0.95
		sp.material = snow
		lake.place(sp, Transform3D(Basis.IDENTITY, Vector3(-2.65 + i * 0.44, 3.62 + 0.03 * sin(i * 3.1), 0.90)), self)
	# the name above the roof
	_box(Vector3(2.9, 0.62, 0.08), Vector3(0, 4.12, 1.0), beam)
	_text(Locale.t("Büchsenwerfen"), Vector3(0, 4.12, 1.05), 0.36, Color("#ffe3a6"))
	# prizes on a board at the back
	for s: float in [-1.0, 1.0]:
		_box(Vector3(1.2, 0.06, 0.32), Vector3(s * 1.6, 2.45, -1.55), beam)
		for k in 3:
			lake.place(lake.mesh_cached("duck"), Transform3D(Basis(Vector3.UP, 0.4 * (k - 1)).scaled(Vector3.ONE * (1.15 + 0.2 * (k % 2))), Vector3(s * 1.6 + (k - 1) * 0.36, 2.48, -1.52)), self)
	# light: two lanterns at the front, one soft lamp over the cans
	lake.hang_lantern(self, Vector3(-2.05, 2.72, 0.62), false, 2.4, 6.0)
	lake.hang_lantern(self, Vector3(2.05, 2.72, 0.62), false, 2.4, 6.0)
	var lamp := lake.omni(Vector3(0.7, 3.05, 1.6), 5.5, 3.6, true)
	lamp.light_specular = 0.5
	lake.omni(Vector3(0, 2.6, -1.0), 3.6, 1.5)
	lake.string_lights([Vector3(-2.75, 3.22, 1.1), Vector3(-0.9, 3.22, 1.1), Vector3(0.9, 3.22, 1.1), Vector3(2.75, 3.22, 1.1)] as Array[Vector3], 0.12, 0.3)
	var l: Array[Vector3] = [Vector3(-2.75, 3.5, 0.9)]
	var r: Array[Vector3] = [Vector3(2.75, 3.5, 0.9)]
	for z: float in [4.2, 8.4]:
		for s: float in [-1.0, 1.0]:
			lake.lantern_post(Vector3(s * 4.6, 0.0, z), PI if s > 0 else 0.0)
			(l if s < 0 else r).append(Vector3(s * 4.6, 2.24, z))
	lake.string_lights(l)
	lake.string_lights(r)
	for q: Array in [[-4.3, -1.6, 0.36], [4.4, -1.9, 0.42], [-6.2, -3.4, 0.5], [6.4, -3.0, 0.48]]:
		var k: float = q[2]
		lake.place(lake.mesh_cached("fir_a"), Transform3D(Basis(Vector3.UP, k * 9.0).scaled(Vector3.ONE * k), Vector3(q[0], 0.5 * k, q[1])))


func _scallop(at: Vector3, r: float, m: Material) -> void:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = 0.024
	c.radial_segments = 24
	c.rings = 0
	c.material = m
	lake.place(c, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), at), self)


func _text(t: String, at: Vector3, size: float, c: Color, parent: Node = self) -> Label3D:
	var l := Label3D.new()
	l.text = t
	l.font = UI.font()
	l.font_size = 128
	l.outline_size = 0
	l.pixel_size = size / 128.0
	l.modulate = c
	l.position = at
	parent.add_child(l)
	return l


# --- cans -------------------------------------------------------------------------------------

var _paint := {}
func _label_mat(c: Color, gold: bool) -> StandardMaterial3D:
	var key := "gold" if gold else c.to_html()
	if not _paint.has(key):
		var m := lake.plain(Color.WHITE, 0.28 if gold else 0.42, 0.75 if gold else 0.15)
		m.albedo_texture = _face_texture(c, gold)
		m.uv1_scale = Vector3(3, 2, 1)
		m.uv1_offset = Vector3(0.5, 0, 0)
		if gold:
			m.emission_enabled = true
			m.emission = Color(1.0, 0.62, 0.12)
			m.emission_energy_multiplier = 0.35
		_paint[key] = m
	return _paint[key]


## Every can has a painted face; the golden one wears a grin.
func _face_texture(c: Color, gold: bool) -> Texture2D:
	var w := 96
	var h := 80
	var img := Image.create_empty(w, h, true, Image.FORMAT_RGB8)
	var cream := Color("#fff0cf")
	var ink := Color("#2a1d1a")
	for y in h:
		for x in w:
			var p := Vector2(x + 0.5 - w / 2.0, y + 0.5 - h / 2.0)
			var o := c
			var zig := 5.0 + absf(fmod(x + 0.5, 16.0) - 8.0) * 0.8
			if y < zig or y > h - zig:
				o = cream if not gold else Color("#fff3b8")
			var d := p.length()
			if d < 25.0:
				o = cream if not gold else Color("#ffe680")
				if (p - Vector2(-9, -6)).length() < 4.0 or (p - Vector2(9, -6)).length() < 4.0:
					o = ink
				if p.y > 2.0 and absf((p - Vector2(0, 0)).length() - 13.0) < (2.6 if gold else 1.8):
					o = ink
				if absf(absf(p.x) - 16.0) < 3.5 and absf(p.y - 3.0) < 3.0:
					o = Color("#f29a86")
			img.set_pixel(x, y, o)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


var _can_meshes := {}
func _can_visual(c: Color, gold: bool) -> Node3D:
	if _can_meshes.is_empty():
		var tin := lake.plain(Color(0.78, 0.80, 0.84), 0.28, 0.9)
		var au := lake.plain(Color(1.0, 0.76, 0.28), 0.22, 0.95)
		for k: Array in [["tin", tin], ["gold", au]]:
			var b := CylinderMesh.new()
			b.top_radius = R - 0.006
			b.bottom_radius = R - 0.006
			b.height = H - 0.012
			b.radial_segments = 32
			b.rings = 1
			b.material = k[1]
			var t := TorusMesh.new()
			t.inner_radius = R - 0.018
			t.outer_radius = R + 0.002
			t.rings = 32
			t.ring_segments = 8
			t.material = k[1]
			_can_meshes[k[0]] = [b, t]
		var lab := CylinderMesh.new()
		lab.top_radius = R - 0.002
		lab.bottom_radius = R - 0.002
		lab.height = H * 0.72
		lab.radial_segments = 32
		lab.rings = 1
		lab.cap_top = false
		lab.cap_bottom = false
		_can_meshes["label"] = lab
	var n := Node3D.new()
	var set_: Array = _can_meshes["gold" if gold else "tin"]
	lake.place(set_[0], Transform3D.IDENTITY, n)
	for s: float in [-1.0, 1.0]:
		lake.place(set_[1], Transform3D(Basis.IDENTITY, Vector3(0, s * (H / 2.0 - 0.010), 0)), n)
	var l := lake.place(_can_meshes["label"], Transform3D.IDENTITY, n)
	l.material_override = _label_mat(c, gold)
	return n


## Sets up the cans of a round (0..2). They sleep until something hits them.
func build(round_: int) -> void:
	clear()
	var spots: Array[Vector3] = []   # x, row, colour
	match round_:
		0: _pyramid(spots, 0.0, 4)
		1:
			_pyramid(spots, -0.98, 3)
			_pyramid(spots, 0.98, 3)
		_: _pyramid(spots, 0.0, 5)
	height = [4, 3, 5][round_] * H
	for i in spots.size():
		var s := spots[i]
		_add_can(Vector3(s.x, TOP + H / 2.0 + s.y * H, 0.0), COLORS[int(s.y + round_ + s.z) % COLORS.size()],
			round_ == 2 and int(s.y) == 4, 0.05 * s.y + 0.02 * i)
	cheeky_on = round_ == 1
	_cheeky_want = false
	_cheeky_t = 1.2
	_cheeky_hold = false


func _pyramid(out: Array[Vector3], x: float, base: int) -> void:
	for row in base:
		for i in base - row:
			out.append(Vector3(x + (i - (base - row - 1) / 2.0) * GAP, row, 0))


func _add_can(at: Vector3, c: Color, gold: bool, delay: float) -> void:
	var b := RigidBody3D.new()
	b.mass = 0.22
	b.can_sleep = true
	b.angular_damp = 0.35
	b.continuous_cd = true
	b.contact_monitor = true
	b.max_contacts_reported = 3
	var pm := PhysicsMaterial.new()
	pm.friction = 0.45
	pm.bounce = 0.18
	b.physics_material_override = pm
	var col := CollisionShape3D.new()
	var s := CylinderShape3D.new()
	s.radius = R
	s.height = H
	s.margin = 0.01
	col.shape = s
	b.add_child(col)
	var v := _can_visual(c, gold)
	b.add_child(v)
	b.position = at
	add_child(b)
	b.sleeping = true
	b.body_entered.connect(func(_o: Node) -> void:
		var sp := b.linear_velocity.length()
		if sp > 0.5:
			clink.emit(b.global_position, clampf(sp / 6.0, 0.0, 1.0)))
	cans.append({"body": b, "home": at, "down": false, "gold": gold, "calm": 0.0})
	v.scale = Vector3.ONE * 0.01
	var tw := v.create_tween()
	tw.tween_property(v, "scale", Vector3.ONE, 0.32).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func clear() -> void:
	for c in cans:
		(c.body as Node).queue_free()
	cans.clear()
	drop_ball()


## Between two throws of one turn: fallen cans leave, the others stand still again.
func tidy() -> void:
	drop_ball()
	_cheeky_hold = false
	var keep: Array[Dictionary] = []
	for c in cans:
		var b: RigidBody3D = c.body
		if c.down:
			b.queue_free()
		else:
			b.linear_velocity = Vector3.ZERO
			b.angular_velocity = Vector3.ZERO
			b.sleeping = true
			keep.append(c)
	cans = keep


func standing() -> int:
	return cans.filter(func(c: Dictionary) -> bool: return not c.down).size()


## True once every can that still stands has come to rest.
func calm() -> bool:
	for c in cans:
		if not c.down and c.calm < 0.25:
			return false
	return true


# --- the throw --------------------------------------------------------------------------------

## Where a throw would cross the front of the cans, without the curve.
func target(angle: float, power: float) -> Vector3:
	var off := power - IDEAL_POWER
	var up := minf(height * 0.25, 0.46) + off * (LIFT if off > 0.0 else 0.75)
	if power > 0.3:        # only a really limp throw hits the counter
		up = maxf(up, BALL_R + 0.03)
	return Vector3(angle * AIM_X, TOP + up, PLANE_Z)


static func flight_time(power: float) -> float:
	return (HAND.z - PLANE_Z) / lerpf(7.5, 16.5, power)


func path(angle: float, power: float, u: float) -> Vector3:
	var to := target(angle, power)
	var t := flight_time(power)
	var p := HAND.lerp(to, u)
	p.y += 0.5 * 9.8 * t * t * u * (1.0 - u)
	return p


func throw(angle: float, power: float, spin: float, color: Color) -> void:
	drop_ball()
	var t := flight_time(power)
	var to := target(angle, power)
	ball = RigidBody3D.new()
	ball.mass = HIT_MASS
	ball.continuous_cd = true
	ball.contact_monitor = true
	ball.max_contacts_reported = 4
	ball.can_sleep = false
	var pm := PhysicsMaterial.new()
	pm.friction = 0.5
	pm.bounce = 0.05
	ball.physics_material_override = pm
	var col := CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = BALL_R
	col.shape = s
	ball.add_child(col)
	var me := SphereMesh.new()
	me.radius = BALL_R
	me.height = BALL_R * 2.0
	me.material = lake.snow_mat(1.6, 1.2, 0.6, true)
	var v := lake.place(me, Transform3D.IDENTITY, ball)
	v.name = "V"
	_trail = _make_trail(color)
	ball.add_child(_trail)
	ball.position = HAND
	ball.linear_velocity = Vector3((to.x - HAND.x) / t, (to.y - HAND.y) / t + 0.5 * 9.8 * t, (to.z - HAND.z) / t)
	ball.angular_velocity = Vector3(-9, spin * -14.0, 0)
	_curve = 2.0 * CURVE * spin / (t * t)
	add_child(ball)
	ball.body_entered.connect(_on_ball_hit)
	ball_hit = false
	ball_t = 0.0
	if cheeky_on:           # up when the ball leaves the hand is up when it arrives: fair for slow phones
		_cheeky_hold = true
		_cheeky_want = _cheeky_want or cheeky_up > 0.4


func drop_ball() -> void:
	if ball and is_instance_valid(ball):
		ball.queue_free()
	ball = null


func _on_ball_hit(_o: Node) -> void:
	_ball_smash()


func _ball_smash() -> void:
	if ball_hit or ball == null:
		return
	ball_hit = true
	_curve = 0.0
	_trail.emitting = false
	smash.emit(ball.global_position, clampf(ball.linear_velocity.length() / 12.0, 0.2, 1.0))
	var v: Node3D = ball.get_node("V")
	var tw := v.create_tween()
	tw.tween_property(v, "scale", Vector3.ONE * 0.6, 0.25)


func _physics_process(d: float) -> void:
	if ball:
		ball_t += d
		if not ball_hit:
			ball.linear_velocity.x += _curve * d
		# also after a bounce on the counter or a can: a hit is a hit
		if cheeky_on and _cheeky_hold and cheeky_up > 0.5 and _cheeky_dizzy <= 0.0 and ball_t < 1.6:
			var q := ball.global_position - Vector3(CHEEKY_X, TOP + 0.45, CHEEKY_Z)
			if absf(q.z) < 0.46 and absf(q.x) < 0.46 and q.y < 0.75:
				_boing()
		if ball_hit and ball.linear_velocity.length() < 0.4 and ball.get_node("V").scale.x < 0.65:
			_melt()
	for c in cans:
		if c.down:
			continue
		var b: RigidBody3D = c.body
		var v := b.linear_velocity.length() + b.angular_velocity.length() * 0.2
		c.calm = c.calm + d if b.sleeping or v < 0.08 else 0.0
		var home: Vector3 = c.home
		if b.global_basis.y.y < 0.6 or b.global_position.y < home.y - H * 0.5:
			c.down = true
			fell.emit(c.gold, b.global_position)


func _melt() -> void:
	var v: Node3D = ball.get_node("V")
	v.scale = Vector3.ONE * 0.64999
	v.create_tween().tween_property(v, "scale", Vector3(0.7, 0.1, 0.7), 0.5)
	ball.freeze = true


func _make_trail(color: Color) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 90
	p.lifetime = 0.7
	p.local_coords = false
	p.layers = Lake.L_ICE
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	m.emission_sphere_radius = 0.07
	m.spread = 180.0
	m.initial_velocity_max = 0.25
	m.gravity = Vector3(0, -0.6, 0)
	m.scale_min = 0.4
	m.color_ramp = lake.fade_ramp(0.02, 0.3)
	p.process_material = m
	p.draw_pass_1 = lake.particle_quad(0.12, Color(color.lightened(0.45), 0.75))
	return p


func burst(at: Vector3, amount: int, power: float, size := 0.06, color := Color(0.93, 0.96, 1.0, 0.85), glow := false) -> void:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = 1.1
	p.one_shot = true
	p.explosiveness = 0.95
	p.layers = Lake.L_ICE
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	m.emission_sphere_radius = 0.1
	m.direction = Vector3(0, 0.5, 0.8)
	m.spread = 85.0
	m.initial_velocity_min = 0.4 * power
	m.initial_velocity_max = 2.4 * power
	m.gravity = Vector3(0, -3.6, 0)
	m.damping_min = 0.4
	m.damping_max = 1.4
	m.scale_min = 0.3
	m.scale_max = 1.0
	m.color_ramp = lake.fade_ramp(0.04, 0.4)
	p.process_material = m
	p.draw_pass_1 = lake.particle_quad(size, color, glow)
	p.position = at
	p.emitting = true
	add_child(p)
	p.finished.connect(p.queue_free)


func prewarm() -> void:
	burst(Vector3(0, -0.6, -2.4), 8, 0.3)
	burst(Vector3(0, -0.6, -2.4), 8, 0.3, 0.1, Color(1, 0.8, 0.3), true)
	lake.firework(Vector3(-4, -14, -330), Color.BLACK, 0.0)


# --- the cheeky snowman -----------------------------------------------------------------------

func _build_cheeky() -> void:
	_cheeky = lake.snowman(Vector3(CHEEKY_X, -1.6, CHEEKY_Z), 0.0, Color("#8a4fa8"), 0.56, true)
	_sign = Node3D.new()
	_cheeky.add_child(_sign)
	_sign.position = Vector3(0.0, 2.35, 0.25)
	_box(Vector3(0.07, 0.9, 0.05), Vector3(0.0, -0.45, -0.05), lake.plain(Color("#6b4a32")), Vector3.ZERO, _sign)
	_box(Vector3(2.6, 0.62, 0.06), Vector3.ZERO, lake.plain(Color("#fff3d8"), 0.8), Vector3.ZERO, _sign)
	_sign_text = _text(Locale.t("Triff mich!"), Vector3(0, 0, 0.04), 0.36, UI.INK, _sign)
	_cheeky.visible = false


func _process(d: float) -> void:
	_t += d
	if _cheeky == null:
		return
	_cheeky_dizzy = maxf(0.0, _cheeky_dizzy - d)
	if cheeky_on and not _cheeky_hold and _cheeky_dizzy <= 0.0:
		_cheeky_t -= d
		if _cheeky_t <= 0.0:
			_cheeky_want = not _cheeky_want
			_cheeky_t = randf_range(1.9, 2.8) if _cheeky_want else randf_range(0.9, 1.7)
			if _cheeky_want:
				say(Locale.t(["Triff mich!", "Kuckuck!", "Hier bin ich!", "Na los!"].pick_random()))
	var up := cheeky_on and (_cheeky_want or _cheeky_dizzy > 0.0)
	cheeky_up = move_toward(cheeky_up, 1.0 if up else 0.0, d * 4.0)
	_cheeky.visible = cheeky_up > 0.01
	var e := 1.0 - pow(1.0 - cheeky_up, 3.0)
	_cheeky.position.y = lerpf(-0.75, 0.72, e)
	var dz := minf(_cheeky_dizzy, 1.0)
	_cheeky.rotation = Vector3(0, sin(_t * 1.7) * 0.18 + dz * _t * 13.0, sin(_t * 4.0) * 0.06 + sin(_t * 17.0) * 0.28 * dz)
	_sign.rotation.z = sin(_t * 5.0) * 0.07


func say(t: String) -> void:
	_sign_text.text = t


func taunt() -> void:
	if cheeky_on and _cheeky_dizzy <= 0.0:
		_cheeky_want = true
		_cheeky_t = 3.0
		say(Locale.t("Ätsch!"))


## A hit makes him spin and swing his sign, and cans on both sides go flying.
func _boing() -> void:
	var at := ball.global_position
	ball.linear_velocity = Vector3(randf_range(-1, 1), 2.0, 2.0)
	_ball_smash()
	_cheeky_dizzy = 2.6
	say(Locale.t("Autsch!"))
	for c in cans:
		var b: RigidBody3D = c.body
		var dx := b.global_position.x - CHEEKY_X
		if absf(dx) < 1.15:
			b.sleeping = false
			b.apply_central_impulse(Vector3(signf(dx) * randf_range(0.3, 0.9), randf_range(0.1, 0.4), randf_range(0.1, 0.8)))
	cheeky_hit.emit(at)


# --- aiming -----------------------------------------------------------------------------------
var _way: MeshInstance3D
var _ring: MeshInstance3D


## Dotted arc for a throw with the right power and a straight wrist.
func way(angle: float, color: Color, on := true) -> void:
	if _way == null:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.vertex_color_use_as_albedo = true
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_way = MeshInstance3D.new()
		_way.mesh = ImmediateMesh.new()
		_way.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_way.material_override = m
		add_child(_way)
		var t := TorusMesh.new()
		t.inner_radius = 0.17
		t.outer_radius = 0.21
		_ring = lake.place(t, Transform3D.IDENTITY, self)
		_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var rm := StandardMaterial3D.new()
		rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		rm.no_depth_test = true
		_ring.material_override = rm
	var im: ImmediateMesh = _way.mesh
	im.clear_surfaces()
	_ring.visible = on
	if not on:
		return
	(_ring.material_override as StandardMaterial3D).albedo_color = Color(color, 0.9)
	_ring.transform = Transform3D(Basis(Vector3.RIGHT, PI / 2.0).scaled(Vector3.ONE * (1.0 + 0.07 * sin(_t * 5.0))), target(angle, IDEAL_POWER) + Vector3(0, 0, 0.08))
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(2, 21):
		var u := (i + fmod(_t * 1.2, 1.0)) / 21.5
		var a := path(angle, IDEAL_POWER, u)
		var b := path(angle, IDEAL_POWER, u + 0.024)
		var w := Vector3(0.035, 0, 0)
		im.surface_set_color(Color(color, 0.85 * smoothstep(0.05, 0.3, u)))
		for q: Vector3 in [a - w, a + w, b + w, a - w, b + w, b - w]:
			im.surface_add_vertex(q)
	im.surface_end()
