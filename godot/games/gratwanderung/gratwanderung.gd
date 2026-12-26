extends "res://scenes/kit/arcade.gd"
## Each skater gets their own moving strip of ice. The camera tracks the
## whole row, so all ten players can see themselves even at different speeds.

const Scenery := preload("res://games/gratwanderung/scenery.gd")
const Wipeout := preload("res://games/gratwanderung/wipeout.gd")
const Ride := preload("res://games/gratwanderung/ride.gd")
const Ridge := preload("res://games/gratwanderung/ridge.gdshader")
const TOP := 1.05
const GAP := 2.92
const FRESH := 0.25
const PRACTICE_SIDE := 0.32 # about six degrees, or a small thumb movement
const MINT := Color("#75deca")
var demo := preload("res://games/gratwanderung/tilt_demo.gd").new()
var scenery: Scenery
var strips := Node3D.new()
var ribbon := BoxMesh.new()
var oval := SphereMesh.new()
var blade := BoxMesh.new()
var steel: Material
var parts := {"body": ArrayMesh.new(), "hat": ArrayMesh.new(), -1: ArrayMesh.new(), 1: ArrayMesh.new()}
var elapsed := 0.0
var weather_seed := randi() % 100000
var stage := 0
var next_chime := 0.0
var next_thud := 0.0
var next_slip := 0.0
var next_plop := 0.0
var lane_count := 0
var record_ring := UI.box(Color.TRANSPARENT, 24, 0, false)
var card := UI.box(Color(Hud.INK, 0.86), 24, 0, false)


func _init() -> void:
	title = Locale.t("Gratwanderung")
	slogan = Locale.t("Drei Versuche. Die weiteste Fahrt zählt!")
	emoji = "⛸️"
	steps = [
		[Locale.t("Schwung holen"), Locale.t("Ab «Los!» drei Sekunden locker schütteln."), "🚀"],
		[Locale.t("Jetzt ausprobieren"), Locale.t("Halte das Handy flach. Neige es nach links und rechts."), "⛸️"],
		[Locale.t("Folge dem Pfeil"), Locale.t("Senke die Seite mit dem Pfeil. Dann wieder flach halten."), "🏆"],
	]
	rounds = []
	for map in Ride.Course.MAPS:
		rounds.append([Locale.t(map.title), Locale.t(map.hint)])
	round_sec = -1
	last_double = false
	clearing = Vector4(0, 0, 24, 0)
	phone = {"kind": "motion", "mode": "run", "prompt": Locale.t("Bei «Los!» Schwung holen"),
		"hint": Locale.t("Schüttle locker bis zur Glocke."), "touchHint": Locale.t("Reib bis zur Glocke übers Feld. Dann loslassen."),
		"button": {"emoji": emoji, "label": Locale.t("Schwung")}}


func build() -> void:
	hud.tags = false
	record_ring.set_border_width_all(5)
	record_ring.border_color = UI.HONEY
	_skater_mesh()
	hud.paint.draw.connect(_overlay)
	lake.add_child(strips)
	ribbon.size = Vector3(2.0, 0.88, 56.0)
	ribbon.subdivide_depth = 255
	oval.radial_segments = 14
	oval.rings = 8
	blade.size = Vector3(0.04, 0.09, 0.58)
	steel = lake.plain(Color("#cad7eb"), 0.2, 0.55)
	snd.bed("glide", -70.0)


# The static snowman has a small heap of snow around its feet. Remove
# that skirt once for all skaters, then split off the moving parts.
func _skater_mesh() -> void:
	var model := lake.mesh_cached("snowman") as ArrayMesh
	for i in model.get_surface_count():
		var data := model.surface_get_arrays(i)
		if model.surface_get_name(i).get_slice(".", 0) == "snow":
			var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
			var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
			var keep := PackedInt32Array()
			for j in range(0, indices.size(), 3):
				var vi := indices[j]
				var v := vertices[vi]
				if v.y < 0.21 and Vector2(v.x, v.z).length() > 0.33 and normals[vi].y > 0:
					continue
				keep.append(indices[j])
				keep.append(indices[j + 1])
				keep.append(indices[j + 2])
			data[Mesh.ARRAY_INDEX] = keep
		# Split the knitted hat and the two twigs once. The ten players
		# share the same geometry and keep their individual knit colours.
		var part := model.surface_get_name(i).get_slice(".", 0)
		if part == "bark":
			var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
			var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
			for side in [-1, 1]:
				var arm := PackedInt32Array()
				for index in indices:
					if vertices[index].x * side > 0:
						arm.append(index)
				data[Mesh.ARRAY_INDEX] = arm
				_surface(parts[side], data, part, model.surface_get_material(i))
		else:
			_surface(parts.hat if part in ["hat", "hatband"] else parts.body, data, part, model.surface_get_material(i))


func _surface(mesh: ArrayMesh, data: Array, part: String, material: Material) -> void:
	var i := mesh.get_surface_count()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	mesh.surface_set_name(i, part)
	mesh.surface_set_material(i, material)


func _shoe(m: Man) -> Node3D:
	var shoe := Node3D.new()
	shoe.rotation.y = PI
	m.tilt.add_child(shoe)
	var leather := lake.plain(m.color.darkened(0.4), 0.32)
	for part in [[blade, Vector3.ONE, Vector3(0, 0.045, 0), steel],
			[oval, Vector3(0.32, 0.22, 0.59), Vector3(0, 0.18, 0.02), leather],
			[oval, Vector3(0.3, 0.18, 0.32), Vector3(0, 0.26, -0.08), leather],
			[oval, Vector3(0.27, 0.06, 0.07), Vector3(0, 0.265, 0.13), steel]]:
		var mesh := lake.place(part[0], Transform3D(Basis.from_scale(part[1]), part[2]), shoe)
		mesh.material_override = part[3]
	return shoe


func line_up(i: int) -> void:
	elapsed = 0
	stage = 1
	hud.board = false
	for old in strips.get_children():
		old.queue_free()
	lane_count = men.size()
	if scenery:
		scenery.hide()
		scenery.queue_free()
	scenery = Scenery.new()
	lake.add_child(scenery)
	scenery.build(lake, i, maxf(2.6, lane_count * GAP * 0.5 + 0.65))
	var events := Ride.weather(weather_seed + i)
	var course := Ride.Course.new(i)
	var profile := course.texture()
	var k := 0
	for pid in men:
		var m: Man = men[pid]
		var ride := Ride.new(course)
		ride.events = events
		var x := (k - (men.size() - 1) * 0.5) * GAP
		m.position = Vector3(x, TOP, 0)
		# Face down the track (-Z). Keep the lean pivot in screen coordinates.
		m.body.rotation.y = PI
		m.body.position.y = 0.26
		var mat := ShaderMaterial.new()
		mat.shader = Ridge
		mat.set_shader_parameter("course", profile)
		mat.set_shader_parameter("start", Ride.Course.START)
		mat.set_shader_parameter("density", float(Ride.Course.DENSITY))
		mat.set_shader_parameter("depth_scale", Ride.Course.DEPTH)
		mat.set_shader_parameter("noise_tex", lake.tex("noise.png"))
		mat.set_shader_parameter("team", m.color)
		mat.set_shader_parameter("ice_tint", scenery.tint)
		mat.set_shader_parameter("goal", Ride.GOAL)
		if total[pid] > 0 and total[pid] < Ride.GOAL:
			mat.set_shader_parameter("best", float(total[pid]))
		mat.set_shader_parameter("metres", ride.s)
		var lane := lake.place(ribbon, Transform3D(Basis.IDENTITY, Vector3(x, TOP - 0.44, -17)), strips)
		lane.material_override = mat
		lane.extra_cull_margin = 1.5
		m.bag = {"ride": ride, "x": x, "mat": mat, "boots": [_shoe(m), _shoe(m)], "lane": lane,
			"bump": -1, "record_at": -10.0, "skill": randf_range(0.2, 0.8), "style": UI.box(m.color, 19, 0, false)}
		var fall := Wipeout.new()
		fall.setup(m, lake, parts, oval, (k + i) % 3)
		m.bag.fall = fall
		m.spray.direction = Vector3(0, 0.6, 1)
		m.spray.position.y = 0.04
		m.spray.initial_velocity_max = 4
		_pose(m, ride)
		k += 1
	_follow(0.0)


func _follow(run: float) -> void:
	# Leave headroom for the correction arrow and keep feet above the gauges.
	var view := get_viewport().get_visible_rect().size
	var aspect := view.x / maxf(1, view.y)
	var radius := maxf(2.74, (lane_count * GAP * 0.52 + 0.52) / aspect)
	var aim := Vector3(0, TOP + 0.96 + maxf(radius - 2.55, 0.0) * 0.09, 0)
	var pitch := lerpf(30, 22, smoothstep(2, 5, lane_count))
	frame(aim, radius, lerpf(14, pitch, smoothstep(0, 5, run)))


func gone(pid: String) -> void:
	men[pid].bag.lane.queue_free()


func pilot(pid: String, d: float) -> Vector2:
	var m: Man = men[pid]
	return m.bag.ride.pilot(d, m.bag.skill)


func _balance_view(practice: bool) -> Dictionary:
	return {"kind": "motion", "mode": "balance", "skate": "practice" if practice else "ride",
		"prompt": Locale.t("Neigung testen") if practice else Locale.t("Halte die Balance"),
		"hint": Locale.t("Senke die linke oder rechte Kante leicht.") if practice else Locale.t("Handy flach halten. Neige es in Pfeilrichtung."),
		"touchHint": Locale.t("Zieh nach links oder rechts. Lass zum Zentrieren los.") if practice else Locale.t("Zieh in Pfeilrichtung. Lass zum Zentrieren los.")}


func teach(i: int, replay: bool) -> void:
	if i == 0:
		await super(i, replay)
		return
	if i == 2:
		# Keep the same phone control through the arrow demonstration.
		if not replay:
			hud.explain(i)
			snd.play("tick", -8.0)
			await sleep(4.0)
		return
	hud.explain(i)
	snd.play("tick", -8.0)
	for pid in men:
		show(pid, _balance_view(true))
	# One whole left/right cycle, then allow two more for permission prompts
	# and experimenting. Nobody needs to pass a test to join the round.
	await sleep(4.0)
	var until := clock + 8.0
	while clock < until and men.keys().any(_needs_practice):
		await tick


func _needs_practice(pid: String) -> bool:
	var bag: Dictionary = men[pid].bag
	return not Bots.is_bot(pid) and Room.p(pid).online and not (bag.get("left", false) and bag.get("right", false))


func on_player_joined(pid: String) -> void:
	# The same view can come back with a new page clock after a reload.
	_said.erase(pid)
	super(pid)


func on_player_left(pid: String) -> void:
	_said.erase(pid)
	super(pid)


func _fresh(pid: String) -> bool:
	return _said.has(pid) and clock - float(_said[pid].at) < FRESH


func on_motion(pid: String, data: Dictionary) -> void:
	if not men.has(pid):
		return
	var view: Dictionary = Room.p(pid).get("view", {})
	if view.get("kind") != "motion" or data.get("v", view.v) != view.v:
		return
	if view.get("mode") != "balance":
		if not data.has("x"):
			super(pid, data)
		return
	if not (data.get("x") is float or data.get("x") is int) or not is_finite(data.x):
		return
	# Older controllers send untagged motion and cannot display receipts.
	var tagged := data.has("v")
	if tagged:
		if not (data.get("stamp") is float or data.get("stamp") is int) or not is_finite(data.stamp):
			return
		if data.stamp <= _said.get(pid, {}).get("stamp", -1):
			return
	super(pid, data)
	# The shared tray control sends 30 degrees as 1. Only skating needs
	# full steering at 18 degrees. Finger drags already span the full range.
	if data.get("touch", 0) != 1:
		_said[pid].x = clampf(_said[pid].x * 30.0 / 18.0, -1, 1)
	var m: Man = men[pid]
	var x: float = _said[pid].x
	if view.skate == "practice":
		if x <= -PRACTICE_SIDE:
			m.bag.left = true
		elif x >= PRACTICE_SIDE:
			m.bag.right = true
	if not tagged:
		return
	_said[pid].stamp = data.stamp
	if clock >= m.bag.get("ack_at", 0.0):
		var r: Ride = m.bag.ride
		Room.fx(pid, "skate", {"v": view.v, "x": x, "cue": r.cue(), "stamp": data.stamp,
			"left": m.bag.get("left", false), "right": m.bag.get("right", false)})
		m.bag.ack_at = clock + 0.09


func step(d: float) -> void:
	hud.board = false
	elapsed += d
	if stage == 1 and elapsed >= Ride.SHAKE:
		stage = 2
		_said.clear()
		snd.play("ring", -6)
		for pid in men:
			show(pid, _balance_view(false))
			Room.fx(pid, "vibrate", {"ms": 80})
	var fastest := 0.0
	var furthest := 0.0
	for pid in men:
		var m: Man = men[pid]
		var ride: Ride = m.bag.ride
		if ride.state == Ride.FALL and ride.t >= Wipeout.END:
			continue  # leave the last pose in place while the others skate
		if ride.state == Ride.WAIT:
			ride.begin()
		var prev := ride.state
		var control := pilot(pid, d) if Bots.is_bot(pid) else Vector2.ZERO
		if _fresh(pid) and not Bots.is_bot(pid):
			control = Vector2(_said[pid].x, _said[pid].e)
		ride.step(d, control.x, control.y)
		if ride.state in [Ride.SPEED, Ride.RIDE]:
			fastest = maxf(fastest, ride.v)
			furthest = maxf(furthest, ride.s)
		m.animate(d)
		_pose(m, ride)
		var metres := clampi(floori(ride.s), 0, int(Ride.GOAL))
		if total[pid] > 0 and metres > total[pid] and gain[pid] == 0:
			m.bag.record_at = clock
			puff(m.position, 12, 0.65, Color("#ffcf62"))
			if clock >= next_chime:
				snd.play("chime2", -9)
				next_chime = clock + 0.45
		gain[pid] = maxi(0, metres - total[pid])
		if ride.hop == 1:
			m.squash(-0.2)
			puff(m.position, 7, 0.45)
		if prev == Ride.RIDE and ride.state in [Ride.FALL, Ride.DONE]:
			Room.fx(pid, "vibrate", {"ms": 230})
			show(pid, {"kind": "wait", "text": "%d m" % metres, "sub": Locale.t("Bestweite: %d m") % (total[pid] + gain[pid]), "emoji": "🏆" if gain[pid] > 0 else emoji})
			if ride.state == Ride.DONE:
				hud.pop(m.position + Vector3.UP * 2, Locale.t("Ziel!"))
				snd.play("cheer", -6)
				lake.firework(m.position + Vector3(0, 6, -9), m.color)
			else:
				puff(m.position, 10, 0.48)
				if clock >= next_slip:
					snd.play("clack2", -6, 1.55)
					next_slip = clock + 0.22
		if ride.state == Ride.FALL:
			_fall_fx(m, ride.t, d)
	if stage == 2 and furthest >= 24:
		stage = 3
		snd.play("ooh", -9)
	snd.bed("glide", -70.0 if fastest == 0 else -24.0 + fastest * 0.4, 0.68 + fastest * 0.036)
	scenery.advance(fastest * Ride.Course.DEPTH * d, elapsed)
	_follow(elapsed)


func _fall_fx(m: Man, t: float, d: float) -> void:
	var fall: Wipeout = m.bag.fall
	if t >= Wipeout.TAKEOFF and t - d < Wipeout.TAKEOFF and clock >= next_slip:
		snd.play("whoosh", -9, 1.42)
		next_slip = clock + 0.2
	if t >= Wipeout.IMPACT and t - d < Wipeout.IMPACT:
		puff(fall.landing + Vector3.UP * 1.15, 28, 0.9)
		m.squash(0.47)
		Room.fx(m.pid, "vibrate", {"ms": 105})
		if clock >= next_thud:
			snd.play("thud", -3, 0.78 + fall.trick * 0.14)
			next_thud = clock + 0.18
	if t >= Wipeout.HAT_LANDS and t - d < Wipeout.HAT_LANDS and clock >= next_plop:
		snd.play("plop", -6, 1.6)
		next_plop = clock + 0.22


func draw(_d: float) -> void:
	hud.board = false
	if not going and elapsed > 0:
		for m in men.values():
			_pose(m, m.bag.ride)


func _pose(m: Man, ride: Ride) -> void:
	m.bag.mat.set_shader_parameter("metres", ride.s)
	# Keep a bump visible until it has passed beneath the skate.
	if m.bag.bump == -1 or (m.bag.bump < ride.events.size() and ride.s > ride.events[m.bag.bump].s + 9.0):
		var index: int = m.bag.bump + 1
		while index < ride.events.size() and not ride.events[index].lump:
			index += 1
		m.bag.bump = index
		m.bag.mat.set_shader_parameter("bump_at", ride.events[index].s if index < ride.events.size() else -100.0)
	var path := ride.course.profile(ride.s)
	var tangent := ride.course.profile(ride.s + 0.5) - ride.course.profile(ride.s - 0.5)
	m.position.x = m.bag.x + path.x
	m.rotation.y = -atan2(tangent.x, Ride.Course.DEPTH)
	var lift := 1.0 - path.w
	var beat := sin(ride.s * 1.22) * (1.0 - lift)
	var left_boot: Node3D = m.bag.boots[0]
	var right_boot: Node3D = m.bag.boots[1]
	left_boot.position = Vector3(-0.18 * (1.0 - lift), maxf(0, beat) * 0.08, beat * 0.1)
	right_boot.position = Vector3(0.18 + 0.32 * lift, 0.37 * lift + maxf(0, -beat) * 0.08, -beat * 0.1)
	right_boot.rotation.z = lift * 0.95
	m.tilt.rotation.z = -ride.a
	m.spray.emitting = ride.state in [Ride.SPEED, Ride.RIDE]
	m.position.y = TOP + path.y + 0.25 * sin(ride.hop * PI)
	if m.bag.bump < ride.events.size():
		var offset: float = ride.s - ride.events[m.bag.bump].s
		m.position.y += 0.16 * (1.0 - smoothstep(0, 1.3, absf(offset)))
	if ride.state == Ride.FALL:
		var fall: Wipeout = m.bag.fall
		if ride.t == 0.0:
			fall.start(m, ride)
		fall.pose(m, ride.t, ride.a)
	elif ride.state == Ride.DONE:
		var land := smoothstep(0.0, 0.55, ride.t)
		m.tilt.rotation = Vector3(0, PI * land, 0)
		m.position.y = TOP + sin(land * PI) * 0.45
		left_boot.position = Vector3(-0.18 * land, 0, 0)
		right_boot.position = Vector3(0.5 - 0.32 * land, 0.37 * (1.0 - land), 0)
		right_boot.rotation.z = (1.0 - land) * 0.95


func over() -> bool:
	for m in men.values():
		var r: Ride = m.bag.ride
		if r.state < Ride.FALL or r.t < (Wipeout.END if r.state == Ride.FALL else 1.3):
			return false
	return true


func settle() -> void:
	snd.bed("glide", -70)
	for pid in men:
		count(pid, "metres", clampi(floori(men[pid].bag.ride.s), 0, int(Ride.GOAL)))


func honours() -> Array:
	return [["metres", "⛸️", "Eisprinz", Locale.t("%s ist insgesamt %d m übers Eis geflitzt."), 1]]


func _result(i: int) -> void:
	# Rank personal bests throughout, just like the final podium.
	var ids := here().filter(func(p): return men.has(p))
	for pid in ids:
		total[pid] += gain[pid]
	ids.sort_custom(func(a, b): return total[a] > total[b] if total[a] != total[b] else Room.p(a).seat < Room.p(b).seat)
	var rows := []
	var place := 0
	var previous := -1
	for pid in ids:
		var metres := clampi(floori(men[pid].bag.ride.s), 0, int(Ride.GOAL))
		if total[pid] != previous:
			place = rows.size() + 1
			previous = total[pid]
		var record: bool = i > 0 and gain[pid] > 0
		var note := Locale.t("Neuer Rekord!") if record else Locale.t("Fahrt %d · %d m") % [i + 1, metres]
		rows.append({"pid": pid, "place": place, "text": note, "value": "%d m" % total[pid]})
		show(pid, {"kind": "result", "text": "%d m" % metres, "sub": Locale.t("Deine Bestweite: %d m") % total[pid], "emoji": "🏆" if record else emoji})
	_scored = true
	hud.table(rows, Locale.t("%s · Bestweiten nach Fahrt %d") % [rounds[i][0], i + 1])
	Room.send_standing(total, players)
	Sfx.stop_music()
	snd.play("win" if i == rounds.size() - 1 else "applause", -5)
	await sleep(5.0)
	hud.table([])


func _text(c: Control, at: Vector2, msg: String, size: int, color: Color, width: float) -> void:
	c.draw_string(UI.font(), at + Vector2(-width * 0.5, size * 0.35), msg, HORIZONTAL_ALIGNMENT_CENTER, width, size, color)


func _meter(c: Control, at: Vector2, w: float, a: float, speed: bool) -> void:
	c.draw_line(at - Vector2(w, 0), at + Vector2(w, 0), Color(UI.SNOW, 0.32), 12)
	if speed:
		c.draw_line(at - Vector2(w, 0), at + Vector2((2 * a - 1) * w, 0), UI.HONEY, 12)
	else:
		c.draw_line(at - Vector2(w * 0.3, 0), at + Vector2(w * 0.3, 0), Color("#5ee0b0"), 12)
		c.draw_circle(at + Vector2(a * w, 0), 14, UI.EMBER if absf(a) > 0.55 else UI.SNOW, true, -1, true)


func _overlay() -> void:
	if not going:
		return
	var c := hud.paint
	if men.values().any(func(m): return m.bag.ride.state < Ride.FALL):
		_cue(c)
	_lanes(c)


func _cue(c: Control) -> void:
	var center := c.size.x / 2
	var cue := Locale.t("Schütteln!") if stage == 1 else (Locale.t("Jetzt flach halten!") if stage == 2 else Locale.t("Balance halten!"))
	c.draw_style_box(card, Rect2(center - 356, 32, 712, 90))
	_text(c, Vector2(center - 263, 77), "%d / %d" % [round_no + 1, rounds.size()], 38, UI.SNOW, 160)
	c.draw_line(Vector2(center - 175, 54), Vector2(center - 175, 100), Color(UI.SNOW, 0.3), 3)
	_text(c, Vector2(center + 90, 77), cue, 50, UI.HONEY, 510)
	if stage == 1:
		var remaining := 1.0 - clampf(elapsed / Ride.SHAKE, 0, 1)
		c.draw_line(Vector2(center - 312, 120), Vector2(center - 312 + remaining * 624, 120), UI.HONEY, 8, true)


func _lanes(c: Control) -> void:
	var w := minf(300.0, c.size.x * 0.90 / maxi(1, lane_count)) - 12
	for m: Man in men.values():
		var r: Ride = m.bag.ride
		var x := hud.spot(Vector3(m.bag.x, TOP + 0.82, 0)).x
		var y := c.size.y - 142
		c.draw_style_box(card, Rect2(x - w / 2, y - 68, w, 168))
		c.draw_style_box(m.bag.style, Rect2(x - w / 2 + 6, y - 62, w - 12, 48))
		var nm := Room.name_of(m.pid)
		var f := UI.font()
		if f.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x <= w - 22:
			_text(c, Vector2(x, y - 39), nm, 32, UI.on(m.color), w - 22)
		else:
			UI.draw_emoji(c, Room.p(m.pid).avatar, Vector2(x, y - 39), 34)
		var label := "%d m" % clampi(floori(r.s), 0, int(Ride.GOAL))
		if stage == 1:
			label = "%d %%" % roundi(100 * r.boost)
		var record: bool = clock - m.bag.record_at < 1.25
		if record:
			c.draw_style_box(record_ring, Rect2(x - w / 2, y - 68, w, 168))
		_text(c, Vector2(x, y + 18), label, 45, UI.HONEY if record else UI.SNOW, w)
		if r.state in [Ride.FALL, Ride.DONE]:
			if r.state == Ride.FALL and r.t > Wipeout.IMPACT and r.t < Wipeout.END:
				_stars(c, m.bag.fall, r.t - Wipeout.IMPACT)
			_text(c, Vector2(x, y + 66), Locale.t("Best: %d") % (total[m.pid] + gain[m.pid]), 32, UI.HONEY, w)
		else:
			if not Bots.is_bot(m.pid) and not _fresh(m.pid) and r.t > 0.5:
				_missing(c, Vector2(x, y + 66), w - 8)
			else:
				_meter(c, Vector2(x, y + 66), w / 2 - 26, r.boost if stage == 1 else r.a / Ride.TIP, stage == 1)
			# Only ask for a correction if the skater still needs it.
			if r.cue() != 0.0:
				var arrow := hud.spot(m.position + Vector3.UP * 2.1)
				var margin := maxf(0, w * 0.5 - 46) if lane_count >= 5 else 320.0
				arrow.x = clampf(arrow.x, x - margin, x + margin)
				arrow.y = maxf(178, arrow.y - 60)
				_arrow(c, arrow, r.cue(), absf(r.a) > 0.55)


# Three stars pop out of the powder, circle the skates and wink out.
func _stars(c: Control, fall: Wipeout, age: float) -> void:
	var centre := hud.spot(fall.landing + Vector3.UP * 2.84)
	var radius := minf(128, c.size.x * 0.32 / lane_count)
	var lift := smoothstep(0, 0.28, age)
	var scale_ := minf(1.0, radius / 84.0)
	centre.y += (1.0 - lift) * radius
	for i in 3:
		var angle := fall.side * (age * 6.5 + TAU * i / 3)
		var at := centre + Vector2(cos(angle), 0.31 * sin(angle)) * radius * (0.5 + 0.5 * lift)
		var size := (14 + 5 * sin(angle)) * scale_ * lift * (1.0 - smoothstep(0.84 + i * 0.08, 1.1 + i * 0.08, age))
		if size < 1:
			continue
		var points := PackedVector2Array()
		for k in 10:
			var spoke := Vector2.UP.rotated(k * PI / 5 + angle * 0.5)
			points.append(at + spoke * size * (1.0 if k % 2 == 0 else 0.5))
		points.append(points[0])
		c.draw_polyline(points, Hud.INK, 5, true)
		c.draw_colored_polygon(points.slice(0, 10), UI.HONEY)


func _arrow(c: Control, p: Vector2, side: float, danger: bool) -> void:
	var ink := UI.SNOW if danger else UI.HONEY
	c.draw_circle(p, 43, UI.EMBER if danger else Hud.INK, true, -1, true)
	c.draw_line(p - Vector2(side * 23, 0), p + Vector2(side * 17, 0), ink, 9, true)
	for q in [-1, 1]:
		c.draw_line(p + Vector2(side * 2, q * 18), p + Vector2(side * 22, 0), ink, 9, true)


func paint_step(h: Hud, c: Control, i: int, t: float) -> void:
	var a := sin(t * 2.8) * 0.11
	if i == 0:
		h.draw_shaken_phone(c, Vector2(420, 305), Vector2(sin(t * 18) * 18, cos(t * 15) * 18))
	else:
		# Hold each pose long enough to copy, with a flat beat between sides.
		var cycle := fmod(t, 2.0)
		var side := -1.0 if fmod(t, 4.0) < 2.0 else 1.0
		var tilt := smoothstep(0.24, 0.76, cycle) - smoothstep(1.18, 1.72, cycle)
		var pitch := 0.49 + (0.52 * (1.0 - smoothstep(0, 0.8, t)) if i == 1 else 0.0)
		demo.draw(c, side * 0.34 * tilt, pitch)
		a = 0.0
		if i == 2:
			a = -side * 0.47 * (smoothstep(0, 0.34, cycle) - smoothstep(0.7, 1.35, cycle))
			if cycle >= 0.24 and cycle < 1.18:
				_arrow(c, Vector2(750, 328), side, false)
		else:
			_text(c, Vector2(420, 546), Locale.t("Links") if side < 0 else Locale.t("Rechts"), 39, UI.HONEY, 340)
			var ids := men.keys().filter(func(pid): return not Bots.is_bot(pid))
			if not ids.is_empty():
				_practice(c, ids)
				return
			a = side * tilt * 0.35
	h.draw_man(c, Vector2(1040, 493), UI.EMBER, 1.52, a)
	_meter(c, Vector2(1040, 536), 204, fmod(t, 3) / 3 if i == 0 else a, i == 0)


func _missing(c: Control, at: Vector2, width: float) -> void:
	var msg := Locale.t("Kein Signal")
	if UI.font().get_string_size(msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x > width:
		msg = "!"
	_text(c, at, msg, 32, UI.HONEY, width)


## Two lights remember which directions actually reached the TV. A missing
## sample hides the moving dot, so a silent phone never looks centred.
func _practice(c: Control, ids: Array) -> void:
	var cols := 2 if ids.size() > 5 else 1
	var rows := ceili(float(ids.size()) / cols)
	var width := 360.0 if cols == 2 else 550.0
	for i in ids.size():
		var pid: String = ids[i]
		var m: Man = men[pid]
		var x := 1060.0 + (i % cols - (cols - 1) * 0.5) * (width + 20)
		var y := 353.0 + (floorf(float(i) / cols) - (rows - 1) * 0.5) * 86
		var w := width * 0.5
		c.draw_style_box(m.bag.style, Rect2(x - w, y - 36, width, 72))
		var ink := UI.on(m.color)
		var nm := Room.name_of(pid)
		var space := width * 0.44
		var at := Vector2(x - w + space * 0.5 + 10, y)
		if UI.font().get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x <= space:
			_text(c, at, nm, 32, ink, space)
		else:
			UI.draw_emoji(c, Room.p(pid).avatar, at, 38)
		var mid := Vector2(x + width * 0.24, y)
		var reach := width * 0.21
		if not _fresh(pid) and hud.step_t > 0.5:
			c.draw_style_box(card, Rect2(mid - Vector2(reach + 14, 27), Vector2(2 * reach + 28, 54)))
			_missing(c, mid, 2 * reach + 18)
			continue
		c.draw_line(mid - Vector2(reach, 0), mid + Vector2(reach, 0), Color(ink, 0.5), 5, true)
		for side in [-1, 1]:
			var p := mid + Vector2(side * reach, 0)
			var done: bool = m.bag.get("left" if side < 0 else "right", false)
			c.draw_circle(p, 16, Hud.INK, true, -1, true)
			if done:
				c.draw_polyline(PackedVector2Array([p + Vector2(-9, 0), p + Vector2(-3, 6), p + Vector2(9, -7)]), MINT, 5, true)
		if _fresh(pid):
			c.draw_circle(mid + Vector2(_said[pid].x * (reach - 26), 0), 11, ink, true, -1, true)
