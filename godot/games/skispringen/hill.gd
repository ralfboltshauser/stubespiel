extends "res://assets/winter/lake.gd"
## The ski-jumping hill at night: snow, inrun, floodlights, forest, judges and the
## marks in the snow. Built around sim.gd; `at(s, x)` turns its metres into places.

const Sim := preload("res://games/skispringen/sim.gd")
const HALF := 9.0
const JUDGES := Sim.END + 14.0
const PULSE := 0.6               # seconds between the lights before the lip

var low := 0.0                   # height of the valley
var fans := {}                   # pid -> Node3D
var _flakes: Node3D
var _lights: Array[StandardMaterial3D] = []
var _boards: Array[Node3D] = []
var _sheep: Array[Node3D] = []
var _best: Node3D
var _best_text: Label3D
var _glows := {}
var _streaks: CPUParticles3D


func setup(_rink := true, _clearing := Vector4.ZERO) -> void:
	low = Sim.ground(199.0)
	_noise = tex("noise.png")
	_quality(true)
	_sky_and_light()
	env.volumetric_fog_enabled = false
	env.fog_height_density = 0.0
	env.fog_density = 0.0013
	env.ambient_light_energy = 0.62
	env.background_energy_multiplier = 0.6
	key.light_energy = 0.5
	key.directional_shadow_max_distance = 80.0
	var peaks := mesh("mountains")
	peaks.surface_set_material(0, shader_mat("mountain", {"nmap": tex("mountain_normal.png"), "cavity": tex("mountain_cavity.png"), "rock": tex("rock_a.jpg"), "noise": _noise}))
	place(peaks, Transform3D(Basis.IDENTITY, Vector3(0, low + 27.0, -100.0))).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ground()
	_inrun()
	_wood_and_houses()
	_floodlights()
	_metre_lines()
	_jury()
	_wind_streaks()
	var n := get_child_count()
	_snowfall()
	_flakes = get_child(n)
	cam = Camera3D.new()
	cam.fov = 45.0
	cam.near = 0.2
	cam.far = 4000.0
	attrs = CameraAttributesPractical.new()
	cam.attributes = attrs
	add_child(cam)
	cam.make_current()


func _process(delta: float) -> void:
	super(delta)
	if cam and _flakes:
		_flakes.position = cam.position + cam.basis * Vector3(0, 0, -12)


# --- shape --------------------------------------------------------------------------------------

func height(s: float, x: float) -> float:
	var y := Sim.ground(maxf(s, -60.0))
	if s < -60.0:
		y = lerpf(y, low, smoothstep(-78.0, -230.0, s))
	var side := absf(x) - HALF
	if side > 0.0:
		y += (1.0 if x < 0.0 else 0.3) * smoothstep(0.0, 3.5, side)
		if x < 0.0:
			y += 0.14 * minf(side, 34.0) + 0.5 * sin(x * 0.3 + s * 0.09) * smoothstep(4.0, 14.0, side)
		y = lerpf(y, low, smoothstep(34.0, 150.0, side))
	return y


func at(s: float, x: float, up := 0.0) -> Vector3:
	return Vector3(x, height(s, x) + up, -s)


## Basis lying on the slope, -Z pointing down the hill.
func along(s: float, on_track := false) -> Basis:
	var a := Sim.track(s - 0.5) if on_track else Sim.ground(s - 0.5)
	var b := Sim.track(minf(s + 0.5, 0.0)) if on_track else Sim.ground(s + 0.5)
	return Basis.looking_at(Vector3(0, b - a, -1.0))


func _ground() -> void:
	var cols: Array[float] = [-170, -130, -100, -76, -58, -44, -34, -26, -20, -16, -13.5, -12, -10.5, -9, -6, -3, 0, 3, 6, 9, 10.5, 12, 14, 18, 24, 34, 46, 62, 80, 105, 135, 170]
	var snow := snow_mat(0.16, 1.1, 0.8)
	var from := -240.0
	while from < 360.0:
		_strip(cols, from, from + 40.0, snow, 0.0)
		from += 40.0
	var piste := snow_mat(0.5, 0.4, 1.0)       # groomed: smooth and bright
	piste.set_shader_parameter("tint", Color(0.82, 0.91, 1.0))
	from = 0.0
	while from < 200.0:
		_strip([-8.8, -5.0, -2.0, 2.0, 5.0, 8.8] as Array[float], from, from + 40.0, piste, 0.05)
		from += 40.0


func _strip(cols: Array[float], from: float, to: float, m: Material, lift: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := int((to - from) / 2.0)
	for j in rows + 1:
		var s := from + j * 2.0
		for x in cols:
			var dx := height(s, x + 0.5) - height(s, x - 0.5)
			var ds := height(s + 0.5, x) - height(s - 0.5, x)
			st.set_normal(Vector3(-dx, 1.0, ds).normalized())
			st.add_vertex(at(s, x, lift))
	var n := cols.size()
	for j in rows:
		for i in n - 1:
			var a := j * n + i
			for k in [a, a + n, a + 1, a + 1, a + n, a + n + 1]:
				st.add_index(k)
	var me := st.commit()
	me.surface_set_material(0, m)
	place(me, Transform3D.IDENTITY).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func glow(c: Color, power := 1.6) -> StandardMaterial3D:
	var k := "%s%.1f" % [c.to_html(), power]
	if not _glows.has(k):
		var m := plain(c, 0.5)
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = power
		_glows[k] = m
	return _glows[k]


func box(size_: Vector3, m: Material, xf: Transform3D, parent: Node = self) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size_
	b.material = m
	return place(b, xf, parent)


# --- the inrun ------------------------------------------------------------------------------------

static func passes(sec: float) -> float:
	var k := Sim.RUN_SEC - sec
	return -Sim.RUN + Sim.V0 * k + (Sim.V1 - Sim.V0) * k * k / Sim.RUN_SEC * 0.5


func _inrun() -> void:
	var deck := []
	var rail := []
	var post := []
	var s := -Sim.RUN - 6.0
	while s < -0.01:
		var a := Vector3(0, Sim.track(s), -s)
		var b := Vector3(0, Sim.track(s + 2.0), -s - 2.0)
		var way := b - a
		var turn := Basis.looking_at(way)
		var mid := (a + b) * 0.5
		var long := Vector3(1, 1, way.length() + 0.04)
		deck.append(Transform3D(turn.scaled_local(long), mid - turn.y * 0.24))
		for q in [-1.0, 1.0]:
			rail.append(Transform3D(turn.scaled_local(long), mid + turn.y * 0.28 + Vector3(q * 1.72, 0, 0)))
			if int(s + 64.0) % 6 == 0:
				post.append(Transform3D(Basis.IDENTITY, a + Vector3(q * 1.4, -1.7, 0)))
		s += 2.0
	var top := BoxMesh.new()
	top.size = Vector3(3.4, 0.46, 1.0)
	top.material = snow_mat(0.6, 0.4, 1.0)
	_multi(top, deck, true)
	var line := BoxMesh.new()
	line.size = Vector3(0.09, 0.09, 1.0)
	line.material = glow(Color("#7fd4ff"), 1.8)
	_multi(line, rail, false)
	var leg := BoxMesh.new()
	leg.size = Vector3(0.3, 3.0, 0.3)
	leg.material = material("beam")
	_multi(leg, post, true)
	box(Vector3(3.4, 2.6, 0.3), material("planks"), Transform3D(Basis.IDENTITY, Vector3(0, -1.75, 0.2)))
	# three pairs of lamps light up one after the other, then the lip itself
	for i in 4:
		var m := plain(Color(0.12, 0.12, 0.15), 0.4)
		m.emission_enabled = true
		m.emission = Color.BLACK
		_lights.append(m)
		var q := passes(PULSE * (3 - i))
		if i < 3:
			for side in [-1.0, 1.0]:
				var p := Vector3(side * 2.05, Sim.track(q), -q)
				box(Vector3(0.12, 1.6, 0.12), material("beam"), Transform3D(Basis.IDENTITY, p + Vector3(0, 0.4, 0)))
				var lamp := SphereMesh.new()
				lamp.radius = 0.26
				lamp.height = 0.52
				lamp.material = m
				place(lamp, Transform3D(Basis.IDENTITY, p + Vector3(0, 1.4, 0)))
		else:
			box(Vector3(3.9, 0.16, 0.26), m, Transform3D(Basis.IDENTITY, Vector3(0, 0.02, 0.1)))
	lamps(-1)


## Lamps 0..i are on; 3 is the lip. -1: all off, the lip glows red.
func lamps(i: int) -> void:
	for k in _lights.size():
		var c := Color.BLACK
		if k <= i:
			c = Color("#ffb52e") if k < 3 else Color("#4dff9a")
		elif k == 3:
			c = Color("#ff3a2e")
		_lights[k].emission = c
		_lights[k].emission_energy_multiplier = 3.0


# --- surroundings ---------------------------------------------------------------------------------

func _wood_and_houses() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var kinds: Array[Mesh] = [mesh_cached("fir_a"), mesh_cached("fir_b"), mesh_cached("fir_c")]
	var far := mesh_cached("fir_far")
	far.surface_set_material(surface_named(far, "fir"), shader_mat("fir_far", {"tex": tex("fir_branch.png")}))
	var tiles := {}
	for i in 760:
		var s := rng.randf_range(-190.0, 330.0)
		var left := rng.randf() < 0.68
		var off := 23.0 + pow(rng.randf(), 1.6) * 110.0 if left else 56.0 + rng.randf() * 90.0
		if s > Sim.FLAT and off < 60.0:
			continue
		var x := -off if left else off
		var kind := 3 if off > 42.0 else rng.randi() % 3
		var id := Vector2i(kind, floori(s / 70.0))
		if not tiles.has(id):
			tiles[id] = []
		tiles[id].append(Transform3D(Basis(Vector3.UP, rng.randf_range(0, TAU)).scaled(Vector3.ONE * rng.randf_range(0.6, 1.1)), at(s, x, -0.2)))
	for id: Vector2i in tiles:
		_multi(far if id.x == 3 else kinds[id.x], tiles[id], id.x != 3)
	for q: Array in [[-74.0, 0.0, PI, "chalet_b"], [212.0, -34.0, 0.0, "chalet_a"], [226.0, -15.0, 0.0, "chalet_c"], [232.0, 6.0, 0.0, "chalet_a"], [222.0, 27.0, 0.0, "chalet_b"], [205.0, 44.0, -0.5, "chalet_c"], [262.0, -6.0, 0.0, "church"]]:
		var b := Basis(Vector3.UP, q[2])
		var p := at(q[0], q[1], -0.4)
		place(mesh_cached(q[3]), Transform3D(b, p))
		omni(p + b * Vector3(0, 3.4, 7.2), 15.0, 3.2)
	# warm bulbs on both edges of the landing hill
	for side in [-1.0, 1.0]:
		var line: Array[Vector3] = []
		var s := 2.0
		while s < 150.0:
			line.append(at(s, side * (HALF + 1.6), 1.7 if side < 0.0 else 0.7))
			s += 8.0
		string_lights(line, 0.3, 1.1)


func _floodlights() -> void:
	for q: Array in [[-52.0, 1.0], [-22.0, 1.0], [12.0, 1.1], [44.0, 1.1], [76.0, 1.2], [106.0, 1.2], [140.0, 1.1], [174.0, 1.0]]:
		var foot := at(q[0], -14.0)
		var mast := CylinderMesh.new()
		mast.top_radius = 0.12
		mast.bottom_radius = 0.2
		mast.height = 11.0
		mast.radial_segments = 10
		mast.material = material("metal")
		place(mast, Transform3D(Basis.IDENTITY, foot + Vector3(0, 5.0, 0)))
		var head := foot + Vector3(0.7, 10.4, 0)
		box(Vector3(0.3, 1.1, 2.6), glow(Color(1.0, 0.95, 0.84), 4.0), Transform3D(Basis(Vector3.BACK, -0.5), head))
		var l := omni(head + Vector3(2.0, -0.6, 0), 44.0, 15.0 * q[1])
		l.light_color = Color(1.0, 0.93, 0.82)


func _metre_lines() -> void:
	for m in range(50, 131, 10):
		var red := m == int(Sim.RECORD)
		_line(float(m), glow(Color("#ff4a3a") if red else Color("#3f9cff"), 1.1), 0.30 if red else 0.16)
		var p := at(Sim.at_metres(m), -HALF - 2.6, 1.5)
		box(Vector3(0.12, 1.5, 3.0), plain(Color(0.05, 0.09, 0.17), 0.7), Transform3D(Basis.IDENTITY, p))
		_text(str(m), p + Vector3(0.09, 0, 0), 150, Color("#ff9a8a") if red else UI.SNOW)
	_best = Node3D.new()
	_best.visible = false
	add_child(_best)
	box(Vector3(HALF * 2.0, 0.10, 0.34), glow(Color("#5dff9d"), 2.0), Transform3D.IDENTITY, _best)
	_best_text = _text("", Vector3.ZERO, 150, Color("#8dffb8"))


func _line(m: float, mat: Material, wide: float) -> void:
	var s := Sim.at_metres(m)
	box(Vector3(HALF * 2.0 - 1.0, 0.06, wide), mat, Transform3D(along(s), at(s, 0.0, 0.08)))


## Writing beside the hill, to be read from the camera on the right.
func _text(t: String, p: Vector3, size_: int, c: Color) -> Label3D:
	var l := Label3D.new()
	l.text = t
	l.font = UI.font()
	l.font_size = size_
	l.pixel_size = 0.010
	l.outline_size = 24
	l.outline_modulate = Color(0.03, 0.05, 0.12)
	l.modulate = c
	l.transform = Transform3D(Basis(Vector3.UP, PI / 2.0), p)
	add_child(l)
	return l


func best(m: float, who: String) -> void:
	var s := Sim.at_metres(m)
	_best.visible = true
	_best.transform = Transform3D(along(s), at(s, 0.0, 0.12))
	_best_text.text = "%s  %s m" % [who, num(m)]
	_best_text.position = at(s, -HALF - 2.4, 3.4)


static func num(m: float) -> String:
	var value := ("%.1f" % m).trim_suffix(".0")
	return value if Locale.code == "en" else value.replace(".", ",")


## A small flag where somebody landed.
func flag(m: float, c: Color, i: int) -> void:
	var n := Node3D.new()
	add_child(n)
	n.position = at(Sim.at_metres(m), -4.6 - (i % 6) * 0.75)
	box(Vector3(0.07, 1.7, 0.07), plain(Color(0.9, 0.9, 0.9), 0.5), Transform3D(Basis.IDENTITY, Vector3(0, 0.85, 0)), n)
	box(Vector3(0.05, 0.6, 0.95), glow(c, 0.7), Transform3D(Basis.IDENTITY, Vector3(0, 1.4, -0.5)), n)
	n.scale = Vector3(1, 0.01, 1)
	n.create_tween().tween_property(n, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# --- people and sheep -----------------------------------------------------------------------------

func seat(pid: String, c: Color) -> void:
	if fans.has(pid):
		return
	var i := fans.size()
	fans[pid] = _fan(i, c)


func _fan(i: int, c: Color) -> Node3D:
	var s := 72.0 + i * 3.1
	return snowman(at(s, -HALF - 4.6 - (i % 3) * 1.0), PI / 2.0 - 0.25, c, 1.15 + 0.12 * sin(i * 1.7))


func _jury() -> void:
	box(Vector3(12.4, 1.0, 0.7), material("planks"), Transform3D(Basis.IDENTITY, at(JUDGES - 1.6, 0.0, 0.3)))
	box(Vector3(12.8, 0.18, 1.0), snow_mat(0.75, 0.8, 0.7), Transform3D(Basis.IDENTITY, at(JUDGES - 1.6, 0.0, 0.88)))
	var paint := {"wool": Color(0.98, 0.95, 0.89), "face": Color(0.075, 0.065, 0.10), "eye": Color.WHITE, "pupil": Color(0.01, 0.01, 0.015), "nose": Color(0.86, 0.42, 0.48)}
	for i in 3:
		var n := Node3D.new()
		add_child(n)
		n.position = at(JUDGES, -4.0 + i * 4.0, 0.1)
		var b := place(mesh_cached("sheep"), Transform3D(Basis.from_scale(Vector3.ONE * 1.25), Vector3(0.4, 0, 0)), n)
		b.name = "Body"
		var me := b.mesh as ArrayMesh
		for k in me.get_surface_count():
			var c: Color = paint.get(me.surface_get_name(k).get_slice(".", 0), [Color("#e8413c"), Color("#3f8de8"), Color("#46b37a")][i])
			b.set_surface_override_material(k, plain(c, 0.8))
		_sheep.append(n)
		var sign_ := Node3D.new()
		n.add_child(sign_)
		sign_.position = Vector3(0.9, 1.1, 1.0)
		box(Vector3(0.09, 1.5, 0.09), material("beam"), Transform3D(Basis.IDENTITY, Vector3(0, 0.6, -0.05)), sign_)
		box(Vector3(1.5, 1.3, 0.08), glow(Color("#fff6e2"), 0.35), Transform3D(Basis.IDENTITY, Vector3(0, 1.75, 0)), sign_)
		var l := Label3D.new()
		l.name = "No"
		l.font = UI.font()
		l.font_size = 200
		l.pixel_size = 0.0055
		l.outline_size = 0
		l.modulate = UI.INK
		l.position = Vector3(0, 1.75, 0.06)
		sign_.add_child(l)
		sign_.scale = Vector3.ONE * 0.01
		sign_.visible = false
		_boards.append(sign_)
	var lamp := omni(at(JUDGES - 6.0, 0.0, 6.0), 18.0, 9.0)
	lamp.light_color = Color(1.0, 0.88, 0.7)


func mark(i: int, n: int) -> void:
	var b := _boards[i]
	b.visible = true
	(b.get_node("No") as Label3D).text = str(n)
	b.create_tween().tween_property(b, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var body: Node3D = _sheep[i].get_node("Body")
	var t := body.create_tween()
	t.tween_property(body, "position:y", 0.25 + 0.05 * n, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(body, "position:y", 0.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func clear_marks() -> void:
	for b in _boards:
		b.visible = false
		b.scale = Vector3.ONE * 0.01


# --- air ------------------------------------------------------------------------------------------

func _wind_streaks() -> void:
	_streaks = CPUParticles3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(0.025, 0.025, 1.9)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.85, 0.94, 1.0, 0.6)
	b.material = m
	_streaks.mesh = b
	_streaks.amount = 46
	_streaks.lifetime = 0.5
	_streaks.local_coords = false
	_streaks.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_streaks.emission_box_extents = Vector3(3.0, 3.2, 7.0)
	_streaks.spread = 2.0
	_streaks.gravity = Vector3.ZERO
	_streaks.emitting = false
	add_child(_streaks)


## Positive wind comes from behind and pushes the nose down.
func blow(where: Vector3, wind: float, speed: float) -> void:
	_streaks.emitting = absf(wind) > 0.18
	_streaks.position = where
	_streaks.direction = Vector3(0, 0, -1)
	var v := speed + signf(wind) * (14.0 + 16.0 * absf(wind))
	_streaks.direction = Vector3(0, 0, -signf(v))
	_streaks.initial_velocity_min = absf(v) * 0.85
	_streaks.initial_velocity_max = absf(v) * 1.15


func puff(where: Vector3, amount := 26, power := 1.0) -> void:
	var p := CPUParticles3D.new()
	p.mesh = particle_quad(0.5, Color(0.95, 0.97, 1.0, 0.85))
	p.amount = amount
	p.one_shot = true
	p.explosiveness = 0.95
	p.lifetime = 0.9
	p.direction = Vector3(0, 1, -0.7)
	p.spread = 60.0
	p.initial_velocity_min = 1.5 * power
	p.initial_velocity_max = 6.0 * power
	p.gravity = Vector3(0, -8, 0)
	p.scale_amount_min = 0.4
	p.scale_amount_max = 1.6
	p.position = where
	add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)
