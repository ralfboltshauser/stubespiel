extends Node3D
## A last scramble, a look at the audience, then the hat lands a beat late.
## All props belong to this skater and disappear with their seat.
const Ride := preload("res://games/gratwanderung/ride.gd")
const Man := preload("res://scenes/kit/man.gd")
const TAKEOFF := 0.50
const IMPACT := 1.06
const HAT_LANDS := 1.76
const END := 2.34
const BRIM := Vector3(0, 1.45, 0)
const PIVOT := Vector3(0, 0.98, 0)

var arms: Array[Node3D] = []
var eyes := Node3D.new()
var hat := Node3D.new()
var bank := Node3D.new()
var trick: int
var from: Vector3
var landing: Vector3
var hat_start: Vector3
var yaw: float
var side: float


func setup(m: Man, lake: Node3D, parts: Dictionary, ball: Mesh, style: int) -> void:
	m.add_child(self)
	top_level = true
	global_transform = Transform3D.IDENTITY
	trick = style
	var body := m.body.get_node("Body") as MeshInstance3D
	var warm := body.get_surface_override_material(lake.surface_named(body.mesh, "scarf"))
	var white := body.get_surface_override_material(lake.surface_named(body.mesh, "hatband"))
	var snow := body.get_surface_override_material(lake.surface_named(body.mesh, "snow"))
	body.mesh = parts.body
	body.set_surface_override_material(lake.surface_named(body.mesh, "scarf"), warm)
	body.set_surface_override_material(lake.surface_named(body.mesh, "snow"), snow)
	m.body.add_child(hat)
	hat.position = BRIM
	var cap: MeshInstance3D = lake.place(parts.hat, Transform3D(Basis.IDENTITY, -BRIM), hat)
	cap.set_surface_override_material(parts.hat.surface_find_by_name("hat"), warm)
	cap.set_surface_override_material(lake.surface_named(cap.mesh, "hatband"), white)
	m.body.add_child(eyes)
	eyes.hide()
	var ink: Material = lake.plain(Color("#111929"))
	var ivory: Material = lake.plain(Color.WHITE)
	for s in [-1, 1]:
		var arm := Node3D.new()
		m.body.add_child(arm)
		arm.position = Vector3(s * 0.25, 0.98, 0.03)
		lake.place(parts[s], Transform3D(Basis.IDENTITY, -arm.position), arm)
		arms.append(arm)
		var at := Vector3(s * 0.087, 1.382, 0.206)
		_ball(lake, ball, eyes, at, Vector3(0.20, 0.23, 0.16), ivory)
		_ball(lake, ball, eyes, at + Vector3(-s * 0.018, 0.01, 0.073), Vector3.ONE * 0.093, ink)
	add_child(bank)
	bank.hide()
	_ball(lake, ball, bank, Vector3(0, 0.56, 0), Vector3(1.78, 1.82, 1.68), snow)
	for i in 7:
		var angle := TAU * i / 7
		var rim := Vector3(cos(angle) * 0.74, 0.26 + 0.18 * sin(angle * 3), sin(angle) * 0.64)
		_ball(lake, ball, bank, rim, Vector3(0.88, 0.78, 0.86) * (1.0 + 0.23 * sin(4 * angle)), snow)


func _ball(lake: Node3D, mesh: Mesh, parent: Node3D, at: Vector3, size: Vector3, mat: Material) -> void:
	var part: MeshInstance3D = lake.place(mesh, Transform3D(Basis.from_scale(size), at), parent)
	part.material_override = mat


func start(m: Man, ride: Ride) -> void:
	from = m.position
	yaw = m.rotation.y
	side = signf(ride.a)
	# Land beside the rail at the point we reach after flying forwards.
	# In an outside bend the spin throws us back into the open side.
	var ahead := 0.78
	var rail := ride.course.profile(ride.s + ahead / Ride.Course.DEPTH)
	var open := side if absf(rail.x) < 0.12 else -signf(rail.x)
	var offset := clampf(rail.x + open * (rail.z + 0.98), -0.80, 0.80)
	landing = Vector3(m.bag.x + offset, 0, -ahead)
	bank.position = landing


func pose(m: Man, t: float, lean: float) -> void:
	var turn := smoothstep(0, 0.32, t)
	var flight := clampf((t - TAKEOFF) / (IMPACT - TAKEOFF), 0, 1)
	var hit := maxf(0, t - IMPACT)
	var inverted := trick != 1
	var kick := sin(32 * t) * smoothstep(0, 0.1, t) * (1.0 - smoothstep(0.32, 0.54, t))
	var flail := smoothstep(0, 0.12, t) * (1.0 - smoothstep(TAKEOFF, IMPACT, t))
	eyes.visible = t > 0.16 and t < (IMPACT if inverted else HAT_LANDS - 0.04)
	# Turn on the blade and tread air. Hold eye contact before gravity wins.
	m.rotation.y = lerpf(yaw, side * PI, turn)
	m.position = from + Vector3(0, absf(kick) * 0.18, 0)
	var nod := 0.35 * turn + 0.19 * sin(26 * hit) * exp(-6 * hit)
	var roll := -lean * (1.0 - turn) + 0.12 * kick
	if t >= TAKEOFF:
		var spin := smoothstep(0.0, 1.0, flight)
		if trick == 0:
			nod += PI * spin
		else:
			roll += side * (PI if inverted else TAU) * spin
		var bounce := absf(sin(hit * 14)) * 0.44 * exp(-5.0 * hit)
		roll += side * sin(hit * 19) * 0.38 * exp(-3 * hit)
		# Rotate about the belly, keeping its centre on a ballistic arc.
		var centre := (from + Vector3.UP * 0.98).lerp(landing + Vector3.UP * 1.62, flight)
		centre.y += 3.6 * flight * (1.0 - flight) + bounce
		m.position = centre - Vector3.UP * 0.98
	m.tilt.rotation = Vector3(nod, 0, roll)
	m.tilt.position = (PIVOT - m.tilt.basis * PIVOT) * turn
	if hit > 0:
		bank.show()
		bank.scale = Vector3.ONE * (smoothstep(0, 0.095, hit) + 0.12 * sin(hit * 23) * exp(-5 * hit))
	var bicycle := sin(hit * 27) * exp(-2.2 * hit)
	var spread := smoothstep(0, 0.25, t)
	for i in 2:
		var s := float(i * 2 - 1)
		arms[i].rotation.x = s * flail * sin(32 * t) * 1.9
		arms[i].rotation.z = s * (flail * (0.28 + 0.6 * cos(32 * t)) - 0.66 * smoothstep(0, 0.33, hit))
		var boot: Node3D = m.bag.boots[i]
		var x := 0.24 + 0.10 * sin(flight * PI) + 0.15 * bicycle
		var y := 0.105 + s * (0.12 * kick + 0.14 * bicycle)
		var z := s * (0.19 * kick - 0.25 * bicycle)
		if not inverted:
			z -= 0.50 * flight
			y += 0.34 * flight
		boot.position = boot.position.lerp(Vector3(s * x, y, z), spread)
		boot.rotation.z = lerpf(boot.rotation.z, -s * (0.54 + bicycle * 0.75), spread)
	if t >= TAKEOFF:
		_hat(m, t, inverted)


func _hat(m: Man, t: float, inverted: bool) -> void:
	if hat.get_parent() != self:
		hat.reparent(self)
		hat_start = hat.position
	var u := clampf((t - TAKEOFF) / (HAT_LANDS - TAKEOFF), 0, 1)
	var after := maxf(0, t - HAT_LANDS)
	var target := m.body.to_global(BRIM - Vector3.UP * 0.23)
	if inverted:
		# The beanie settles on a skate instead of the buried head.
		target = m.bag.boots[0].to_global(Vector3(0, 0.04, 0))
	# Aim for the resting spot while the skater is still spinning.
	var rest := landing + Vector3.UP * (2.54 if inverted else 2.14)
	target = rest.lerp(target, smoothstep(IMPACT + 0.1, HAT_LANDS, t))
	hat.position = hat_start.lerp(target, u)
	hat.position.y += 3.65 * u * (1 - u) + absf(sin(after * 18)) * 0.21 * exp(-8 * after)
	hat.rotation = Vector3(-0.28, 0, side * (TAU * smoothstep(0, 0.89, u) + u * 0.23))
	hat.scale = Vector3.ONE * (1.0 + 0.46 * smoothstep(0, 0.5, u))
