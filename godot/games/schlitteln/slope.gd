extends "res://assets/winter/lake.gd"
## The mountain: groomed run, forest, lanterns, chalets and the finish, built
## from a course with the materials of the lake.

const Course := preload("res://games/schlitteln/course.gd")
const NEAR := 3          # rows of a strip that is dense enough to bend

var course: Course
var _run: Node3D         # everything that belongs to this run
var _peaks: Node3D
var _flakes: Node3D
var _wood := {}
var _banners := {}


func setup(_rink := true, _clearing := Vector4.ZERO) -> void:
	_noise = tex("noise.png")
	_quality(true)
	_sky_and_light()
	env.volumetric_fog_enabled = false
	env.fog_height_density = 0.0
	env.fog_density = 0.0016
	env.ambient_light_energy = 0.8
	key.light_energy = 1.0
	key.directional_shadow_max_distance = 80.0
	_peaks = Node3D.new()
	add_child(_peaks)
	var m := mesh("mountains")
	m.surface_set_material(0, shader_mat("mountain", {"nmap": tex("mountain_normal.png"), "cavity": tex("mountain_cavity.png"), "rock": tex("rock_a.jpg"), "noise": _noise}))
	place(m, Transform3D.IDENTITY, _peaks).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_peaks.position = Vector3(0, -30, -Course.LONG - 150.0)
	var n := get_child_count()
	_snowfall()
	_flakes = get_child(n)
	cam = Camera3D.new()
	cam.fov = 50.0
	cam.near = 0.2
	cam.far = 4000.0
	attrs = CameraAttributesPractical.new()
	cam.attributes = attrs
	add_child(cam)
	cam.make_current()


## Late in the evening the lanterns take over from the sun.
func mood(night: float) -> void:
	env.ambient_light_energy = lerpf(0.8, 0.5, night)
	key.light_energy = lerpf(1.0, 0.35, night)
	env.background_energy_multiplier = lerpf(1.0, 0.45, night)


func build(c: Course, seed_: int) -> void:
	course = c
	if _run:
		_run.queue_free()
		lanterns.clear()
		_banners.clear()
	_run = Node3D.new()
	add_child(_run)
	_ground()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_ + 5
	_trees(rng)
	_sides(rng)
	_poles()
	_things()
	_gate(17.0, Locale.t("START"), Color("#2c7a52"))
	_gate(Course.LONG, Locale.t("ZIEL"), Color("#d8433a"))


func _process(delta: float) -> void:
	super(delta)
	if cam and _flakes:
		_flakes.position = cam.position + Vector3(0, 0, -14)


# --- ground --------------------------------------------------------------------------------

func _ground() -> void:
	var cols: Array[float] = []
	for q: float in [-300, -180, -125, -95, -70, -50, -37, -28, -22, -18, -15, -13, -11.5, -10.5, -9.5, -7, -4.5, -2]:
		cols.append(q)
	cols.append(0.0)
	for i in range(cols.size() - 2, -1, -1):
		cols.append(-cols[i])
	var from := -40.0
	var snow := snow_mat(0.16, 1.1, 0.8)
	while from < Course.LONG + 240.0:
		_strip(cols, from, from + 60.0, snow)
		from += 60.0
	# groomed snow is smoother and catches the light
	var piste := snow_mat(0.5, 0.45, 1.0)
	piste.set_shader_parameter("tint", Color(0.80, 0.90, 1.0))
	from = -6.0
	while from < Course.LONG + 60.0:
		_strip([-9.3, -6.0, -3.0, 0.0, 3.0, 6.0, 9.3], from, from + 66.0, piste, 0.05)
		from += 66.0


func _strip(cols: Array, from: float, to: float, m: Material, lift := 0.0) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := int((to - from) / 3.0)
	for j in rows + 1:
		var s := from + j * 3.0
		var mid := course.middle(clampf(s, 0.0, Course.LONG))
		for q in cols:
			var x: float = mid + q
			var p := course.at(s, x, lift)
			var dx := course.height(s, x + 0.5) - course.height(s, x - 0.5)
			var ds := course.height(s + 0.5, x) - course.height(s - 0.5, x)
			st.set_normal(Vector3(-dx, 1.0, ds).normalized())
			st.add_vertex(p)
	var n := cols.size()
	for j in rows:
		for i in n - 1:
			var a := j * n + i
			for k in [a, a + n, a + 1, a + 1, a + n, a + n + 1]:
				st.add_index(k)
	var me := st.commit()
	me.surface_set_material(0, m)
	var mi := place(me, Transform3D.IDENTITY, _run)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# --- beside the run --------------------------------------------------------------------------

func _trees(rng: RandomNumberGenerator) -> void:
	var kinds: Array[Mesh] = [mesh_cached("fir_a"), mesh_cached("fir_b"), mesh_cached("fir_c")]
	var far := mesh_cached("fir_far")
	far.surface_set_material(surface_named(far, "fir"), shader_mat("fir_far", {"tex": tex("fir_branch.png")}))
	var tiles := {}
	for i in 900:
		var s := rng.randf_range(-30.0, Course.LONG + 130.0)
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		var off := 15.0 + pow(rng.randf(), 1.7) * 72.0
		if s > Course.LONG - 5.0 and off < 34.0:
			continue
		var x := course.middle(clampf(s, 0.0, Course.LONG)) + side * off
		var size := rng.randf_range(0.55, 1.05)
		var kind := 3 if off > 27.0 else rng.randi() % 3
		var id := Vector2i(kind, floori(s / 80.0))
		if not tiles.has(id):
			tiles[id] = []
		tiles[id].append(Transform3D(Basis(Vector3.UP, rng.randf_range(0, TAU)).scaled(Vector3.ONE * size), course.at(s, x, -0.2)))
	for id in tiles:
		var n := get_child_count()
		_multi(far if id.x == 3 else kinds[id.x], tiles[id], id.x != 3)
		get_child(n).reparent(_run)


func _sides(rng: RandomNumberGenerator) -> void:
	var s := 8.0
	var side := 1.0
	while s < Course.LONG:   # lanterns show the way
		var x := course.middle(s) + side * (Course.HALF + 1.6)
		var post := lantern_post(course.at(s, x), 0.0 if side < 0.0 else PI)
		post.scale = Vector3.ONE * 1.5
		post.reparent(_run)
		side = -side
		s += 27.0
	for q: Array in [[70.0, -1], [190.0, 1], [300.0, -1], [430.0, 1], [560.0, -1]]:
		_chalet(q[0] + rng.randf_range(-20, 20), q[1] * 25.0, rng.randi() % 3)
	for q: Array in [[24.0, -31], [40.0, -19], [52.0, -4], [50.0, 13], [36.0, 27], [18.0, 34]]:
		_chalet(Course.LONG + q[0] + 14.0, q[1], rng.randi() % 3, true)


## Red poles with a bright top: this is where the run ends.
func _poles() -> void:
	var rod := CylinderMesh.new()
	rod.top_radius = 0.07
	rod.bottom_radius = 0.07
	rod.height = 1.5
	rod.radial_segments = 8
	rod.rings = 1
	rod.material = _glow(Color("#e0342b"))
	var top := CylinderMesh.new()
	top.top_radius = 0.085
	top.bottom_radius = 0.085
	top.height = 0.3
	top.radial_segments = 8
	top.rings = 1
	top.material = _glow(Color("#ffd23e"))
	var low := []
	var high := []
	var s := 6.0
	while s < Course.LONG - 2.0:
		for q in [-1, 1]:
			var x: float = course.middle(s) + q * (Course.HALF + 0.35)
			low.append(Transform3D(Basis.IDENTITY, course.at(s, x, 0.6)))
			high.append(Transform3D(Basis.IDENTITY, course.at(s, x, 1.45)))
		s += 8.0
	for q: Array in [[rod, low], [top, high]]:
		var n := get_child_count()
		_multi(q[0], q[1], false)
		get_child(n).reparent(_run)


func _chalet(s: float, off: float, kind: int, end := false) -> void:
	var x := course.middle(clampf(s, 0.0, Course.LONG)) + off
	var yaw := 0.0 if end else (-0.9 if off > 0.0 else 0.9)
	var p := course.at(s, x, -0.4)
	var b := Basis(Vector3.UP, yaw)
	place(mesh_cached(["chalet_a", "chalet_b", "chalet_c"][kind]), Transform3D(b, p), _run)
	omni(p + b * Vector3(0, 3.4, 7.2), 15.0, 3.2, false, _run)


func _gate(s: float, text: String, c: Color) -> void:
	var mid := course.middle(s)
	var beam := material("beam")
	for q in [-1, 1]:
		var post := CylinderMesh.new()
		post.top_radius = 0.2
		post.bottom_radius = 0.26
		post.height = 6.4
		post.material = beam
		place(post, Transform3D(Basis.IDENTITY, course.at(s, mid + q * 10.6, 2.6)), _run)
	var banner := Node3D.new()
	_run.add_child(banner)
	_banners[s] = banner
	var y := course.height(s, mid) + 5.0
	var cloth := BoxMesh.new()
	cloth.size = Vector3(21.4, 1.9, 0.12)
	var m := plain(c, 0.8)
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = 0.35
	cloth.material = m
	place(cloth, Transform3D(Basis.IDENTITY, Vector3(mid, y, -s)), banner)
	var snow := BoxMesh.new()
	snow.size = Vector3(21.8, 0.28, 0.5)
	snow.material = snow_mat(0.75, 0.8, 0.7)
	place(snow, Transform3D(Basis.IDENTITY, Vector3(mid, y + 1.05, -s)), banner)
	var l := Label3D.new()
	l.text = text
	l.font = UI.font()
	l.font_size = 200
	l.pixel_size = 0.0075
	l.outline_size = 0
	l.modulate = UI.SNOW
	l.position = Vector3(mid, y - 0.05, -s + 0.09)
	banner.add_child(l)
	if s > 1.0:   # chequered line on the snow
		for i in 38:
			var tile := BoxMesh.new()
			tile.size = Vector3(0.5, 0.03, 0.5)
			tile.material = _paint(Color(0.05, 0.06, 0.10) if i % 2 == 0 else Color(0.95, 0.95, 0.95))
			for k in 2:
				var x := mid - 9.25 + ((i + k) % 38) * 0.5
				place(tile, Transform3D(Basis.IDENTITY, course.at(s + k * 0.5, x, 0.07)), _run)


# Lift the crossbar out of the camera path as the first sledge approaches.
func update_banners(front: float) -> void:
	for s: float in _banners:
		_banners[s].position.y = 16.0 * smoothstep(s - 8.0, s + 6.0, front)


func _paint(c: Color) -> StandardMaterial3D:
	if not _wood.has(c):
		_wood[c] = plain(c, 0.6)
	return _wood[c]


# --- on the run --------------------------------------------------------------------------------

func _things() -> void:
	for th in course.things:
		var n := Node3D.new()
		_run.add_child(n)
		n.position = course.at(th.s, th.x)
		th["node"] = n
		match th.kind:
			"fir":
				place(mesh_cached("fir_c"), Transform3D(Basis(Vector3.UP, th.phase).scaled(Vector3.ONE * 0.38), Vector3.ZERO), n)
			"man":
				var b := place(mesh_cached("snowman"), Transform3D(Basis(Vector3.UP, 0.0), Vector3.ZERO), n)
				var me := b.mesh as ArrayMesh
				for i in me.get_surface_count():
					match me.surface_get_name(i).get_slice(".", 0):
						"scarf", "hat", "hatband": b.set_surface_override_material(i, _paint(Color(0.16, 0.17, 0.22)))
						"snow": b.set_surface_override_material(i, snow_mat(0.75, 0.8, 0.7, true))
			"sheep":
				_sheep(n)
			"cookie":
				th.base_y = n.position.y
				_cookie(n)
			"pad":
				for k in 3:
					for q in [-1, 1]:
						var bar := BoxMesh.new()
						bar.size = Vector3(2.0, 0.05, 0.55)
						bar.material = _glow(Color("#ffb52e"))
						var d := 1.3 - k * 1.3
						place(bar, Transform3D(Basis(Vector3.UP, q * -0.62), Vector3(q * 0.78, course.height(th.s - d, th.x + q * 0.78) - course.height(th.s, th.x) + 0.10, d)), n)
			"ramp":
				var w := PrismMesh.new()
				w.left_to_right = 1.0
				w.size = Vector3(4.6, 1.15, 5.6)
				w.material = snow_mat(0.6, 0.5, 1.0)
				# the prism's triangle lies in x/y: turned so that it rises down the run
				place(w, Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(0, 0.12, 0.4)), n)
				for q in [-1, 1]:
					var edge := BoxMesh.new()
					edge.size = Vector3(0.12, 0.12, 4.75)
					edge.material = _glow(Color("#ff5a3c"))
					place(edge, Transform3D(Basis(Vector3.RIGHT, 0.244), Vector3(q * 2.75, 0.72, 0.4)), n)


func _glow(c: Color) -> StandardMaterial3D:
	var k := "g" + c.to_html()
	if not _wood.has(k):
		var m := plain(c, 0.5)
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = 1.1
		_wood[k] = m
	return _wood[k]


func _cookie(n: Node3D) -> void:
	var star := Node3D.new()   # a Mailänderli: two crossed squares and a glazed top
	star.name = "Spin"
	star.position.y = 1.0
	star.rotation.x = 0.0
	n.add_child(star)
	for i in 2:
		var b := BoxMesh.new()
		b.size = Vector3(0.82, 0.82, 0.2)
		b.material = _glow(Color("#e9a23a"))
		place(b, Transform3D(Basis(Vector3.BACK, i * PI / 4.0), Vector3.ZERO), star)
		var g := BoxMesh.new()
		g.size = Vector3(0.62, 0.62, 0.24)
		g.material = _glow(Color("#ffe39a"))
		place(g, Transform3D(Basis(Vector3.BACK, i * PI / 4.0), Vector3.ZERO), star)


func _sheep(n: Node3D) -> void:
	var b := place(mesh_cached("sheep"), Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3.ZERO), n)
	b.name = "Body"
	var me := b.mesh as ArrayMesh
	for i in me.get_surface_count():
		var c: Color = {"wool": Color(0.98, 0.95, 0.89), "face": Color(0.075, 0.065, 0.10), "eye": Color.WHITE, "pupil": Color(0.01, 0.01, 0.015), "nose": Color(0.86, 0.42, 0.48)}.get(me.surface_get_name(i).get_slice(".", 0), Color("#e8413c"))
		b.set_surface_override_material(i, _paint(c))


## A wooden sledge with the player's snowman on it.
func sledge(c: Color) -> Node3D:
	var n := Node3D.new()
	add_child(n)
	var tilt := Node3D.new()
	tilt.name = "Tilt"
	n.add_child(tilt)
	var wood := _glow(Color("#b9773c"))
	wood.emission_energy_multiplier = 0.12
	var iron := plain(Color(0.35, 0.38, 0.45), 0.3, 0.8)
	for q in [-1, 1]:
		var runner := BoxMesh.new()
		runner.size = Vector3(0.09, 0.10, 1.75)
		runner.material = iron
		place(runner, Transform3D(Basis.IDENTITY, Vector3(q * 0.42, 0.06, 0)), tilt)
		var horn := BoxMesh.new()
		horn.size = Vector3(0.09, 0.09, 0.62)
		horn.material = wood
		place(horn, Transform3D(Basis(Vector3.RIGHT, 0.85), Vector3(q * 0.42, 0.29, -1.05)), tilt)
		for z in [-0.6, 0.55]:
			var leg := BoxMesh.new()
			leg.size = Vector3(0.09, 0.32, 0.09)
			leg.material = wood
			place(leg, Transform3D(Basis.IDENTITY, Vector3(q * 0.42, 0.24, z)), tilt)
	for i in 5:
		var slat := BoxMesh.new()
		slat.size = Vector3(0.16, 0.07, 1.65)
		slat.material = _glow(c) if i % 2 == 1 else wood
		place(slat, Transform3D(Basis.IDENTITY, Vector3(-0.42 + i * 0.21, 0.42, -0.05)), tilt)
	var man := snowman(Vector3(0, 0.40, 0.12), PI, c, 0.80)
	man.name = "Man"
	man.reparent(tilt, false)
	var spray := CPUParticles3D.new()   # snow behind the runners
	spray.name = "Spray"
	spray.mesh = particle_quad(0.34, Color(0.95, 0.97, 1.0, 0.8))
	spray.amount = 14
	spray.lifetime = 0.55
	spray.local_coords = false
	spray.position = Vector3(0, 0.1, 0.9)
	spray.direction = Vector3(0, 1, 0.6)
	spray.spread = 38.0
	spray.initial_velocity_min = 1.5
	spray.initial_velocity_max = 3.6
	spray.gravity = Vector3(0, -7, 0)
	spray.scale_amount_min = 0.3
	spray.scale_amount_max = 1.1
	spray.emitting = false
	n.add_child(spray)
	var trail := CPUParticles3D.new()
	trail.name = "Trail"
	trail.mesh = particle_quad(0.52, Color("#ffd361"), true)
	trail.amount = 18
	trail.lifetime = 0.34
	trail.position = Vector3(0, 0.3, 0.9)
	trail.direction = Vector3(0, 0.6, 1)
	trail.spread = 35.0
	trail.initial_velocity_min = 1.0
	trail.initial_velocity_max = 3.0
	trail.gravity = Vector3(0, -4, 0)
	trail.scale_amount_min = 0.4
	trail.scale_amount_max = 1.25
	trail.color_ramp = fade_ramp(0.12, 0.92).gradient
	trail.emitting = false
	n.add_child(trail)
	return n


## A puff of snow.
func puff(at: Vector3, amount := 26, power := 1.0) -> void:
	var p := CPUParticles3D.new()
	p.mesh = particle_quad(0.42, Color(0.95, 0.97, 1.0, 0.85))
	p.amount = amount
	p.one_shot = true
	p.explosiveness = 0.95
	p.lifetime = 0.8
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = 1.5 * power
	p.initial_velocity_max = 5.0 * power
	p.gravity = Vector3(0, -8, 0)
	p.scale_amount_min = 0.4
	p.scale_amount_max = 1.5
	p.position = at
	add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)
