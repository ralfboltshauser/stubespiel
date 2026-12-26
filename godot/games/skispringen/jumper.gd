extends Node3D
## A snowman on skis. pose() follows the numbers of sim.gd; fall_apart() turns him
## into rolling snowballs, whole() puts him back together.

const Sim := preload("res://games/skispringen/sim.gd")
const Hill := preload("res://games/skispringen/hill.gd")

var hill: Hill
var man: Node3D
var skis: Array[Node3D] = []
var broken := false
var fixed := false                    # back in one piece after a crash
var _bits: Array[Dictionary] = []    # node, s, x, up, vs, vx, vup, r, ball
var _spray: CPUParticles3D
var _color := Color.WHITE
var _lean := 0.0
var _squash := 1.0
var _open := 0.0                      # the V of the skis
var _t := 0.0


func setup(h: Hill, c: Color) -> void:
	hill = h
	_color = c
	man = hill.snowman(Vector3(0, 0.12, 0), PI, c, 1.0)
	man.reparent(self, false)
	for q in [-1.0, 1.0]:
		skis.append(_ski(self, q * 0.34))
	_spray = CPUParticles3D.new()
	_spray.mesh = hill.particle_quad(0.42, Color(0.95, 0.97, 1.0, 0.8))
	_spray.amount = 34
	_spray.lifetime = 0.6
	_spray.local_coords = false
	_spray.position = Vector3(0, 0.1, 1.0)
	_spray.direction = Vector3(0, 1, 0.5)
	_spray.spread = 40.0
	_spray.initial_velocity_min = 1.5
	_spray.initial_velocity_max = 4.5
	_spray.gravity = Vector3(0, -7, 0)
	_spray.scale_amount_min = 0.3
	_spray.scale_amount_max = 1.2
	_spray.emitting = false
	add_child(_spray)


func _ski(parent: Node, x: float) -> Node3D:
	var n := Node3D.new()
	parent.add_child(n)
	n.position = Vector3(x, 0.05, 0)
	var m := hill.glow(_color, 0.5)
	hill.box(Vector3(0.24, 0.06, 2.7), m, Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.1)), n)
	hill.box(Vector3(0.24, 0.06, 0.5), m, Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3(0, 0.11, -1.65)), n)
	return n


func pose(m: Sim, d: float) -> void:
	_t += d
	if fixed:
		return
	if broken:
		_roll(d)
		return
	var low := 0.0
	position = Vector3(0, m.y, -m.s)
	match m.state:
		Sim.READY, Sim.RUNNING:
			basis = hill.along(minf(m.s, -0.5), true)
			low = -0.30 if m.state == Sim.RUNNING else 0.0
			_squash = lerpf(_squash, 0.80 if m.state == Sim.RUNNING else 1.0 + 0.02 * sin(_t * 3.0), 1.0 - exp(-d * 6.0))
			_open = 0.0
			if m.state == Sim.READY:
				low = 0.25 + 0.05 * sin(_t * 2.0)    # upright although the track is steep
		Sim.AIR:
			var climb := atan2(m.vy, m.vx)
			basis = Basis(Vector3.RIGHT, clampf(climb * 0.55 + 0.08, -0.6, 0.4) - m.r * 0.95 + 0.03 * sin(_t * 17.0) * absf(m.wind))
			low = -0.72 - 0.25 * m.r
			_squash = lerpf(_squash, 1.06, 1.0 - exp(-d * 14.0))
			_open = lerpf(_open, 0.20, 1.0 - exp(-d * 5.0))
		Sim.DOWN:
			basis = hill.along(m.s)
			low = 0.22 * exp(-m.t * 1.2) * (1.0 if m.clean else 1.8 * cos(m.t * 7.0))
			_squash = lerpf(_squash, 0.86 if m.t < 0.25 else 1.0, 1.0 - exp(-d * 9.0))
			_open = lerpf(_open, 0.0, 1.0 - exp(-d * 8.0))
	_lean = lerpf(_lean, low, 1.0 - exp(-d * 9.0))
	# the model faces +Z and is turned round: lean about the world's X, then turn
	man.basis = Basis(Vector3.RIGHT, _lean) * Basis(Vector3.UP, PI)
	man.basis = man.basis.scaled_local(Vector3(1.0 / sqrt(_squash), _squash, 1.0 / sqrt(_squash)))
	for i in 2:
		var q := -1.0 if i == 0 else 1.0
		skis[i].rotation.y = -q * _open
		skis[i].position.z = -q * 0.45 * exp(-m.t * 0.8) if m.state == Sim.DOWN and m.clean else 0.0
	_spray.emitting = (m.state == Sim.RUNNING or m.state == Sim.DOWN) and m.vx > 5.0


# --- the harmless crash ----------------------------------------------------------------------------

func fall_apart(m: Sim) -> void:
	broken = true
	man.visible = false
	_spray.emitting = false
	basis = Basis.IDENTITY
	position = Vector3.ZERO
	for i in 2:
		skis[i].reparent(hill)
		_bits.append(_bit(skis[i], m, 0.12, false, (i * 2 - 1) * 2.4, 4.0 + i, 0.75))
	for q: Array in [[0.62, 0.86, 1.6], [0.45, 0.97, -2.2]]:
		_bits.append(_bit(_snowball(q[0]), m, q[0], true, q[2], 3.5 + randf() * 2.0, q[1]))
	_bits.append(_bit(_head(), m, 0.30, false, 0.15, 5.5, 1.04))


func _bit(n: Node3D, m: Sim, r: float, ball: bool, vx: float, vup: float, speed: float) -> Dictionary:
	return {"n": n, "s": m.s, "x": vx * 0.08, "up": 0.4, "vs": m.vx * speed, "vx": vx, "vup": vup, "r": r, "ball": ball, "a": 0.0}


func _snowball(r: float) -> Node3D:
	var b := SphereMesh.new()
	b.radius = r
	b.height = r * 2.0
	b.material = hill.snow_mat(0.75, 0.8, 0.7, true)
	return hill.place(b, Transform3D.IDENTITY)


## Head with hat and carrot, taken from the snowman himself.
func _head() -> Node3D:
	var n := Node3D.new()
	hill.add_child(n)
	var turn := Basis(Vector3.UP, PI)
	hill.place((_snowball_mesh(0.31)), Transform3D.IDENTITY, n)
	var body: MeshInstance3D = man.get_node("Body")
	var src := body.mesh as ArrayMesh
	for i in src.get_surface_count():
		if src.surface_get_name(i).get_slice(".", 0) in ["hat", "hatband", "carrot"]:
			var me := ArrayMesh.new()
			me.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, src.surface_get_arrays(i))
			var mat := body.get_surface_override_material(i)
			me.surface_set_material(0, mat if mat else src.surface_get_material(i))
			hill.place(me, Transform3D(turn, Vector3(0, -1.27, 0)), n)
	for q in [-1.0, 1.0]:
		var eye := SphereMesh.new()
		eye.radius = 0.045
		eye.height = 0.09
		eye.material = hill.material("coal")
		hill.place(eye, Transform3D(Basis.IDENTITY, Vector3(q * 0.11, 0.08, -0.28)), n)
	return n


func _snowball_mesh(r: float) -> Mesh:
	var b := SphereMesh.new()
	b.radius = r
	b.height = r * 2.0
	b.material = hill.snow_mat(0.75, 0.8, 0.7, true)
	return b


func _roll(d: float) -> void:
	for b in _bits:
		b.vup -= 13.0 * d
		b.up += b.vup * d
		if b.up < 0.0:
			b.up = 0.0
			b.vup = -b.vup * 0.45 if b.vup < -1.5 else 0.0
			if b.vup > 1.5:
				hill.puff(hill.at(b.s, b.x), 10, 0.5)
		var room: float = Sim.END + 2.0 - b.s
		var brake := 1.6 if b.s < Sim.FLAT else maxf(3.0, b.vs * b.vs / 2.0 / maxf(2.0, room))
		b.vs = maxf(0.0, b.vs - brake * d)
		b.s += b.vs * d
		b.x = clampf(b.x + b.vx * d, -7.5, 7.5)
		b.vx *= exp(-d * 0.7)
		var n: Node3D = b.n
		n.position = hill.at(b.s, b.x, b.up + b.r)
		if b.ball:
			b.a -= b.vs / b.r * d
			n.rotation = Vector3(wrapf(b.a, -PI, PI), 0, 0)
		elif b.r > 0.2:    # the head looks around, amazed, while it slides
			b.a += d
			n.rotation = Vector3(0, 0.7 * sin(b.a * 2.3), 0.14 * sin(b.a * 9.0))
		else:
			b.a += d * (9.0 if b.up > 0.0 else 0.0)
			n.basis = hill.along(b.s) * Basis(Vector3.UP, b.a * 0.7) * Basis(Vector3.RIGHT, b.a if b.up > 0.0 else 0.0)


## The head, or the whole snowman: what the camera follows.
func focus() -> Vector3:
	return (_bits[-1].n as Node3D).position if broken and not fixed else position


func whole() -> void:
	if not broken or fixed:
		return
	fixed = true
	var b: Dictionary = _bits[-1]
	for q in _bits:
		if q.n not in skis:
			q.n.queue_free()
	_bits.clear()
	position = hill.at(b.s, b.x)
	basis = Basis.IDENTITY
	for i in 2:
		skis[i].reparent(self, false)
		skis[i].transform = Transform3D(Basis.IDENTITY, Vector3(-0.34 if i == 0 else 0.34, 0.05, 0))
	man.visible = true
	man.transform = Transform3D(Basis.IDENTITY, Vector3(0, 0.12, 0))
	hill.puff(position + Vector3(0, 0.6, 0), 40, 1.0)
	hill.hop(man, 0.5, 2)


func _exit_tree() -> void:
	for b in _bits:
		if is_instance_valid(b.n) and not (b.n as Node).is_queued_for_deletion():
			b.n.queue_free()
