extends "res://scenes/kit/arcade.gd"
## Steering and body checks work with one thumb. The button pushes in all directions,
## so even a player who has never used a stick can defend their patch of ice.

const HEIGHT := 0.54
const REACH := 2.35
const WAIT := 1.8
const SWIM := 1.7
const AQUA := Color("#8ee5ff")
var floe := Node3D.new()
var glaze := ShaderMaterial.new()
var radius := 5.0
var initial := 5.0
var final_size := 3.0
var last_sound := -1.0
var last_crack := 0
var floaters: Array[Node3D] = []
var pulse_mesh := TorusMesh.new()


func _init() -> void:
	title = Locale.t("Schollenkampf")
	slogan = Locale.t("Schubs die anderen ins kalte Wasser!")
	emoji = "🧊"
	steps = [
		[Locale.t("Aufs Eis!"), Locale.t("Zieh den Daumen dorthin, wo du hinwillst."), "👆"],
		[Locale.t("Schubs!"), Locale.t("Jemand in der Nähe? Tippe auf «Schubs»!"), "💥"],
		[Locale.t("Die Scholle schmilzt"), Locale.t("8 Sekunden trocken bleiben gibt 1 Punkt."), "💦"],
	]
	rounds = [[Locale.t("Warmrutschen"), Locale.t("Für jeden Schubs ins Wasser gibt es 3 Punkte.")],
		[Locale.t("Tauwetter"), Locale.t("Heute schmilzt die Scholle etwas schneller.")], [Locale.t("Eisbaden"), ""]]
	round_sec = 42.0
	phone = {"kind": "motion", "mode": "stick", "prompt": Locale.t("Schubs die anderen ins Wasser!"),
		"hint": Locale.t("Der Schubs trifft rundherum."), "button": {"label": Locale.t("Schubs"), "emoji": "💥", "wait": WAIT}}


func _disc(parent: Node3D, top: float, bottom: float, y: float, h: float, material: Material, sides := 48) -> void:
	var disc := CylinderMesh.new()
	disc.radial_segments = sides
	disc.rings = 1
	disc.height = h
	disc.top_radius = top
	disc.bottom_radius = bottom
	disc.material = material
	lake.place(disc, Transform3D(Basis.IDENTITY, Vector3.UP * y), parent)


func build() -> void:
	lake.add_child(floe)
	glaze.shader = preload("res://games/schollenkampf/floe.gdshader")
	glaze.set_shader_parameter("layers", lake.tex("ice_layers.jpg"))
	glaze.set_shader_parameter("surface_map", lake.tex("ice_surface.png"))
	var edge := lake.material("icewall")
	var snow := lake.material("snow")
	_disc(floe, 0.998, 0.96, 0.19, 0.52, edge, 24)
	_disc(floe, 1.002, 0.998, 0.46, 0.08, snow)
	_disc(floe, 1.0, 1.002, 0.52, 0.04, glaze)
	# Cut an actual opening in the lake, so a snowman can sink below the surface.
	var holes: Array[Vector4] = [Vector4(0, 0, 8.8, 1)]
	while holes.size() < 10:
		holes.append(Vector4.ZERO)
	lake.ice_mat.set_shader_parameter("holes", holes)
	var water := lake.shader_mat("water", {"noise": lake.tex("noise.png")})
	_disc(lake, 9.4, 9.4, -0.045, 0.02, water, 64)
	var cable: Array[Vector3] = []
	for p: Vector3 in [Vector3(-9.5,0,0),Vector3(-8,0,-6),Vector3(-4,0,-9.3),
			Vector3(4,0,-9.3),Vector3(8,0,-6),Vector3(9.5,0,0)]:
		lake.lantern_post(p, PI if p.x > 0 else 0.0)
		cable.append(p + Vector3.UP * 2.24)
	lake.string_lights(cable, 0.53)
	for i in 20:
		var rock := Node3D.new()
		lake.add_child(rock)
		rock.position = Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 20 + 0.1) * (7.35 + 0.57 * sin(i * 7.3))
		var r := 0.25 + 0.19 * cos(i * 1.7)
		_disc(rock, r, r * 1.15, 0.0, 0.23, edge, 6)
		_disc(rock, r * 0.85, r, 0.14, 0.065, snow, 6)
		rock.rotation.y = i * 2.4
		floaters.append(rock)
	pulse_mesh.inner_radius = 0.89
	pulse_mesh.outer_radius = 1.0
	pulse_mesh.rings = 44
	pulse_mesh.ring_segments = 6


func _ring(m: Man, c: Color) -> MeshInstance3D:
	var ring := lake.place(pulse_mesh, Transform3D.IDENTITY, m)
	var light := lake.plain(c)
	light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = light
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return ring


func line_up(i: int) -> void:
	initial = 4.15 + men.size() * 0.17
	final_size = 2.2 + men.size() * 0.105
	last_crack = 0
	radius = initial
	var k := 0
	for m: Man in men.values():
		m.floor_y = HEIGHT
		m.position = Vector3.UP * HEIGHT + Vector3.RIGHT.rotated(Vector3.UP, TAU * k / men.size() + i * 0.75) * initial * 0.64
		k += 1
		var halo := _ring(m, m.color * 1.6)
		var wave := _ring(m, m.color * 3.0)
		wave.hide()
		m.bag = {"wet": 0.0, "next": 0.0, "tap": false, "dry": 0.0, "outs": 0, "dips": 0,
			"by": "", "until": 0.0, "halo": halo, "wave": wave, "aim": Vector2.ZERO,
			"think": randf_range(0, 0.4), "last": -5.0, "impulse": Vector3.ZERO, "strongest": 0.0}
	_update_ice()


func _update_ice() -> void:
	floe.scale = Vector3(radius, 1, radius)
	glaze.set_shader_parameter("warning", (0.7 + 0.3 * sin(clock * 8.0)) if left < 10.0 else 0.0)
	frame(Vector3(-0.47, 1.13, 0.35), radius * 0.70 + 1.45, 34.0)


func pressed(pid: String) -> void:
	var m: Man = men[pid]
	if m.bag.wet <= 0.0 and clock + 0.1 >= m.bag.next:
		m.bag.tap = true


func pilot(pid: String, _d: float) -> Vector2:
	var m: Man = men[pid]
	if clock < m.bag.think:
		return m.bag.aim
	m.bag.think = clock + randf_range(0.14, 0.38)
	var at := Vector2(m.position.x, m.position.z)
	var best := INF
	var target := -at
	for q: Man in men.values():
		if q == m or q.bag.wet > 0.0 or q.safe > 0.0:
			continue
		var dir := Vector2(q.position.x, q.position.z) - at
		if dir.length() < best:
			target = dir
			best = dir.length()
	if best < REACH and randf() < 0.63:
		pressed(pid)
	if at.length() > radius * 0.74 or (clock < m.bag.next and at.length() > 0.9):
		target = -at
	m.bag.aim = target.normalized().rotated(randf_range(-0.6,0.6)) * randf_range(0.58, 0.92)
	return m.bag.aim


func _shove(m: Man, active: Array) -> void:
	m.bag.tap = false
	m.bag.next = clock + WAIT
	m.bag.last = clock
	m.safe = 0.0
	m.squash(0.42)
	var hits := 0
	for q: Man in active:
		if q == m or q.safe > 0.0:
			continue
		var offset := q.position - m.position
		offset.y = 0.0
		var dist := offset.length()
		if dist > REACH:
			continue
		# A close hit carries further. Multiple simultaneous shoves add as vectors.
		var force := lerpf(9.8, 6.7, smoothstep(1.0, REACH, dist))
		q.bag.impulse += offset.normalized() * force
		if force > q.bag.strongest:
			q.bag.strongest = force
			q.bag.by = m.pid
			q.bag.until = clock + 1.35
		hits += 1
	if hits > 0:
		puff(m.position, 18, 0.78)
		shake(0.14)
	if clock - last_sound > 0.08:
		snd.play("thud" if hits else "whoosh", -6 if hits else -13, randf_range(0.9, 1.25))
		last_sound = clock


func _fall(m: Man) -> void:
	var by: String = m.bag.by
	if men.has(by) and clock < m.bag.until:
		var source: Man = men[by]
		source.bag.outs += 1
		count(by, "outs")
		award(by, 3, m.position + Vector3.UP * 1.5)
	m.bag.dips += 1
	m.bag.dry = 0.0
	m.bag.wet = SWIM
	m.bag.by = ""
	m.bag.tap = false
	count(m.pid, "dips")
	m.vel = m.vel.limit_length(2.6)
	m.vy = 1.5
	m.dizzy = 1.0
	m.floor_y = -2.0
	Room.fx(m.pid, "vibrate", {"ms": 170})


func _swim(m: Man, d: float) -> void:
	m.bag.wet -= d
	if m.bag.wet <= 0.0:
		_rescue(m)
		snd.play("plop", -10.0, 1.4)
	elif m.visible:
		var before := m.position.y
		m.move(Vector2.ZERO, 0, 1, d)
		if before >= 0.0 and m.position.y < 0.0:
			puff(m.position, 26, 1.25, AQUA)
			snd.play("splash1" if randf() < 0.5 else "splash2", -4.0, randf_range(0.84, 1.2))
		if m.position.y <= -1.7:
			m.spray.emitting = false
			m.hide()


func _rescue(m: Man) -> void:
	# Pick the biggest gap on the inner ring, away from the edge and other players.
	var best := -1.0
	var spot := Vector3.ZERO
	for k in 12:
		var p := Vector3.RIGHT.rotated(Vector3.UP, k * TAU / 12) * radius * 0.49 + Vector3.UP * HEIGHT
		var gap := INF
		for q: Man in men.values():
			if q != m and q.bag.wet <= 0.0:
				gap = minf(gap, p.distance_squared_to(q.position))
		if gap > best:
			best = gap
			spot = p
	m.position = spot + Vector3.UP * 0.85
	m.floor_y = HEIGHT
	m.vel = Vector3.ZERO
	m.vy = 0.0
	m.safe = 1.12
	m.dizzy = 0.0
	m.bag.wet = 0.0
	m.bag.next = clock
	m.show()


func step(d: float) -> void:
	var melt := smoothstep(0.12, 1.0 - round_no * 0.1, 1.0 - left / round_sec)
	radius = lerpf(initial, final_size, melt)
	_update_ice()
	if int(melt * 3.0) > last_crack:
		last_crack += 1
		snd.play("crack2", -9.0)
		for i in 5:
			puff(Vector3.RIGHT.rotated(Vector3.UP, 1.25 * i + clock) * radius, 7, 0.55)
	var active := []
	for m: Man in men.values():
		if m.bag.wet > 0.0:
			_swim(m, d)
			continue
		var aim := stick(m.pid, d)
		# Ease off near the lip. An outside impulse still slides through this brake.
		var pos := Vector2(m.position.x, m.position.z)
		var n := pos.normalized()
		aim -= n * maxf(aim.dot(n), 0) * smoothstep(radius - 1.25, radius, pos.length()) * 0.95
		m.move(aim, 4.65, 4.5, d)
		if m.bag.tap and clock >= m.bag.next:
			m.safe = 0.0
		active.append(m)
	for m: Man in active:
		if m.bag.tap and clock >= m.bag.next:
			_shove(m, active)
	for m: Man in active:
		var impulse: Vector3 = m.bag.impulse
		if impulse.length() > 0.1:
			m.vel = (impulse + m.vel * 0.36).limit_length(13.0)
			m.dizzy = 0.35
			m.squash(0.4)
		m.bag.impulse = Vector3.ZERO
		m.bag.strongest = 0.0
	for b in Man.bump_all(active, 0.93):
		var a: Man = b[0]
		var q: Man = b[1]
		if b[2] > 3.0:
			puff((a.position + q.position) * 0.5 + Vector3.UP * 0.42, 7, 0.55)
			if clock - last_sound > 0.16:
				last_sound = clock
				snd.play("clack1", -10.0, randf_range(0.9, 1.3))
			for pair in [[a,q],[q,a]]:
				var victim: Man = pair[0]
				if clock > victim.bag.until:
					victim.bag.by = pair[1].pid
					victim.bag.until = clock + 0.85
	for m: Man in active:
		if Vector2(m.position.x, m.position.z).length() > radius + 0.08:
			_fall(m)
			continue
		m.bag.dry += d
		if m.bag.dry >= 8.0:
			m.bag.dry -= 8.0
			award(m.pid, 1)


func draw(_d: float) -> void:
	for i in floaters.size():
		floaters[i].position.y = 0.045 * sin(clock * 1.5 + i)
		floaters[i].rotation.z = 0.13 * sin(clock * 1.9 + i * 0.7)
	for m: Man in men.values():
		var halo: MeshInstance3D = m.bag.halo
		var wave: MeshInstance3D = m.bag.wave
		halo.visible = m.bag.wet <= 0.0
		var s := 0.52 + 0.15 * smoothstep(0.0, WAIT, WAIT + clock - m.bag.next)
		halo.scale = Vector3(s,0.45,s)
		halo.position.y = HEIGHT + 0.04 - m.position.y
		var t: float = (clock - m.bag.last) / 0.29
		wave.visible = t < 1.0 and halo.visible
		if wave.visible:
			var r := lerpf(0.55, REACH, 1.0 - (1.0 - t) * (1.0 - t))
			wave.scale = Vector3(r, maxf(0.01,1.0 - t), r)
			wave.position.y = halo.position.y + 0.11


func settle() -> void:
	for m: Man in men.values():
		if m.bag.wet > 0.0:
			_rescue(m)
		m.position.y = HEIGHT
		m.safe = 0.0
		m.dizzy = 0.0
		m.face = 0.0
		m.vel = Vector3.ZERO
	frame(Vector3.UP, radius * 0.66 + 1.15, 23.0)


func row_text(pid: String) -> String:
	return Locale.t("%d versenkt · %d× nass") % [men[pid].bag.outs, men[pid].bag.dips]


func honours() -> Array:
	return [["outs", "💥", "Eisbrecher", Locale.t("%s hat %d Schneemänner versenkt."), 3],
		["dips", "🛁", "Badenixe", Locale.t("%s war %d Mal im Eiswasser."), 3]]


func paint_step(h: Hud, ci: Control, i: int, t: float) -> void:
	var u := fmod(t, 2.0)
	var push := i == 1 and u > 0.72
	h.draw_stick_phone(ci, Vector2(350,350), Vector2.RIGHT * sin(t * 3.14) if i == 0 else Vector2.ZERO, "💥", push and u < 1.15)
	var w := 290.0 - (105.0 * u if i == 2 else 0.0)
	ci.draw_style_box(UI.box(Color("#4391ba"), 28, 0, false), Rect2(890-w,472,w*2,72))
	ci.draw_style_box(UI.box(AQUA, 16, 0, false), Rect2(890-w,468,w*2,30))
	h.draw_man(ci, Vector2(871 + (170*sin(t*3.14) if i == 0 else -27),470), UI.EMBER, 1.23, 0.15*cos(t*3.14))
	if i == 1:
		var k := smoothstep(0.72, 1.48, u)
		if k < 1.0:
			h.draw_man(ci, Vector2(1040 + 250*k,470 - sin(k*PI)*72 + 60*k), Color("#5eb9ea"), 1.0, 1.4*k)
		else:
			UI.draw_emoji(ci, "💦", Vector2(1310,482), 132)
			ci.draw_string(UI.font(), Vector2(1250,340), "+3", HORIZONTAL_ALIGNMENT_CENTER, 120, 76, UI.HONEY)
		if push and u < 1.13:
			UI.draw_emoji(ci, "💥", Vector2(940,374), 105)
