extends Node3D
## A snowman that slides over the ground, hops, tumbles and freezes. It only holds
## the state and shows it; the game decides what happens and calls move() every frame.
## Looks towards +Z (the camera) at rest and along `vel` when moving.

const R := 0.5                 # how thick it is when bumping into others (times size)

var pid := ""
var color := Color.WHITE
var size := 1.0
var vel := Vector3.ZERO        # on the ground, m/s
var vy := 0.0                  # up and down
var face := 0.0                # radians around Y
var turn_to_go := true         # looks where it goes
var dizzy := 0.0               # seconds left out of control
var frozen := 0.0              # seconds left inside a block of ice
var safe := 0.0                # seconds left that nobody can harm it (blinks)
var floor_y := 0.0             # height of the ground here
var bag := {}                  # anything a game wants to remember per player

var tilt: Node3D               # everything that leans; hang props here
var body: Node3D               # the snowman (node "Body" inside)
var head: Marker3D             # above the hat, for things carried on the head
var spray: CPUParticles3D
var _cube: MeshInstance3D
var _t := randf() * 10.0
var _squash := 0.0
var _squash_v := 0.0
var _lean := Vector2.ZERO


func setup(lake: Node3D, p_pid: String, c: Color, p_size := 1.0) -> void:
	pid = p_pid
	color = c
	size = p_size
	tilt = Node3D.new()
	add_child(tilt)
	body = lake.snowman(Vector3.ZERO, 0.0, c, size)
	body.reparent(tilt, false)
	head = Marker3D.new()
	head.position = Vector3(0, 1.62 * size, 0)
	tilt.add_child(head)
	spray = CPUParticles3D.new()
	spray.mesh = lake.particle_quad(0.26, Color(0.95, 0.97, 1.0, 0.75))
	spray.amount = 12
	spray.lifetime = 0.5
	spray.local_coords = false
	spray.position.y = 0.08
	spray.direction = Vector3(0, 1, 0)
	spray.spread = 60.0
	spray.initial_velocity_min = 0.8
	spray.initial_velocity_max = 2.2
	spray.gravity = Vector3(0, -7, 0)
	spray.scale_amount_min = 0.3
	spray.emitting = false
	add_child(spray)
	var bm := BoxMesh.new()
	bm.size = Vector3(1.15, 1.7, 1.15) * size
	_cube = MeshInstance3D.new()
	_cube.mesh = bm
	_cube.position.y = 0.85 * size
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.62, 0.86, 1.0, 0.42)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.08
	m.rim_enabled = true
	m.rim = 0.8
	m.emission_enabled = true
	m.emission = Color(0.25, 0.5, 0.75)
	m.emission_energy_multiplier = 0.35
	_cube.material_override = m
	_cube.visible = false
	tilt.add_child(_cube)


## Push the snowman towards `want` (length 0..1). grip: how fast it follows, about
## 2 = slippery ice, 8 = firm snow. Then moves it and shows it.
func move(want: Vector2, speed: float, grip: float, d: float) -> void:
	dizzy = maxf(0.0, dizzy - d)
	frozen = maxf(0.0, frozen - d)
	safe = maxf(0.0, safe - d)
	if dizzy > 0.0 or frozen > 0.0:
		want = Vector2.ZERO
		grip = minf(grip, 1.6)
	if position.y <= floor_y + 0.02:
		vel = vel.lerp(Vector3(want.x, 0, want.y) * speed, 1.0 - exp(-grip * d))
	vel.y = 0.0
	position += vel * d
	vy -= 16.0 * d
	position.y += vy * d
	if position.y < floor_y:
		if vy < -2.5:
			squash(minf(0.5, -vy * 0.06))
		position.y = floor_y
		vy = 0.0
	animate(d)


func jump(speed := 5.0) -> bool:
	if position.y > floor_y + 0.05 or frozen > 0.0:
		return false
	vy = speed
	squash(-0.25)
	return true


## Wobble: positive flattens, negative stretches.
func squash(k: float) -> void:
	_squash_v += k * 9.0


func animate(d: float) -> void:
	_t += d
	var v := Vector2(vel.x, vel.z)
	var fast := v.length()
	if turn_to_go and fast > 0.4 and dizzy <= 0.0:
		face = lerp_angle(face, atan2(v.x, v.y), 1.0 - exp(-9.0 * d))
	tilt.rotation = Vector3.ZERO
	var fwd := v.rotated(face)       # x: sideways, y: forward, seen by the snowman
	_lean = _lean.lerp(Vector2(clampf(fwd.y * 0.05, -0.3, 0.3), clampf(-fwd.x * 0.05, -0.3, 0.3)), 1.0 - exp(-7.0 * d))
	var waddle := sin(_t * 11.0) * 0.09 * clampf(fast / 3.0, 0.0, 1.0) if frozen <= 0.0 else 0.0
	tilt.basis = Basis(Vector3.UP, face) * Basis.from_euler(Vector3(_lean.x, 0, _lean.y + waddle))
	if dizzy > 0.0:
		tilt.basis = tilt.basis * Basis(Vector3.UP, dizzy * 9.0) * Basis(Vector3.FORWARD, sin(_t * 13.0) * 0.28)
	if frozen > 0.0 and frozen < 0.6:
		tilt.position.x = sin(_t * 60.0) * 0.03
	else:
		tilt.position.x = 0.0
	_squash_v += (-_squash * 190.0 - _squash_v * 13.0) * d
	_squash = clampf(_squash + _squash_v * d, -0.35, 0.45)
	tilt.scale = Vector3(1.0 + _squash * 0.5, 1.0 - _squash, 1.0 + _squash * 0.5)
	_cube.visible = frozen > 0.0
	spray.emitting = fast > 2.2 and position.y < floor_y + 0.1 and visible
	body.visible = safe <= 0.0 or frozen > 0.0 or fmod(safe, 0.24) > 0.08


## Pushes overlapping snowmen apart. Returns [a, b, how hard they met (m/s)] for new,
## noticeable bumps. bounce: 1 = like curling stones, 0.3 = gentle.
static func bump_all(men: Array, bounce := 0.8) -> Array:
	var out := []
	for i in men.size():
		for k in range(i + 1, men.size()):
			var a = men[i]
			var b = men[k]
			var gap: Vector3 = b.position - a.position
			if absf(gap.y) > 1.0:
				continue
			gap.y = 0.0
			var near: float = R * (a.size + b.size)
			var far := gap.length()
			if far >= near:
				continue
			var n := gap / far if far > 0.001 else Vector3.RIGHT
			a.position -= n * (near - far) * 0.5
			b.position += n * (near - far) * 0.5
			var hit: float = (a.vel - b.vel).dot(n)
			if hit > 0.0:
				a.vel -= n * hit * (0.5 + 0.5 * bounce)
				b.vel += n * hit * (0.5 + 0.5 * bounce)
				if hit > 1.2:
					a.squash(0.12)
					b.squash(0.12)
					out.append([a, b, hit])
	return out
