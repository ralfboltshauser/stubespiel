extends Node3D
## A glass of hot chocolate, one metre high. level 0..1; tilt is how the
## chocolate leans; spill lets drops fly over the rim.

var level := 1.0
var tilt := Vector2.ZERO
var spill := false
var _choc: Node3D
var _top: Node3D
var _bits: Array[Node3D] = []
var _drops: CPUParticles3D
var _shown := 0.0
var _lean := Vector2.ZERO
var _t := randf() * 9.0


func build(lake: Node3D, c: Color) -> void:
	var glass: StandardMaterial3D = lake.plain(Color(0.92, 0.97, 1.0, 0.16), 0.06)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	glass.rim_enabled = true
	glass.rim = 1.0
	var glaze: StandardMaterial3D = lake.plain(c, 0.2)
	glaze.clearcoat_enabled = true
	glaze.emission_enabled = true
	glaze.emission = c
	glaze.emission_energy_multiplier = 0.12
	var brown: StandardMaterial3D = lake.plain(Color(0.20, 0.085, 0.045), 0.25)
	brown.emission_enabled = true
	brown.emission = Color(0.24, 0.10, 0.05)
	brown.emission_energy_multiplier = 0.3
	var white: StandardMaterial3D = lake.plain(Color(1.0, 0.96, 0.89), 0.8)
	white.emission_enabled = true
	white.emission = Color(0.4, 0.37, 0.33)
	white.emission_energy_multiplier = 0.4

	_part(lake, _tube(0.40, 0.88, false), glass, Vector3(0, 0.54, 0))
	_part(lake, _tube(0.42, 0.11, true), glaze, Vector3(0, 0.055, 0))
	_part(lake, _ring(0.385, 0.425), glaze, Vector3(0, 0.98, 0))
	var grip := _part(lake, _ring(0.17, 0.25), glaze, Vector3(0.44, 0.55, 0))
	grip.rotation.x = PI / 2.0
	grip.scale = Vector3(1.0, 1.0, 1.35)
	_choc = _part(lake, _tube(0.375, 1.0, true), brown, Vector3(0, 0.11, 0))
	_top = Node3D.new()
	add_child(_top)
	_part(lake, _tube(0.372, 0.03, true), white, Vector3.ZERO, _top)
	for k: Vector3 in [Vector3(-0.13, 0.07, 0.10), Vector3(0.12, 0.06, 0.14), Vector3(0.05, 0.08, -0.12)]:
		var m := _part(lake, _tube(0.085, 0.12, true), white, k, _top)
		m.rotation = Vector3(0.3, k.x * 9.0, k.z * 3.0)
		_bits.append(m)
	_drops = CPUParticles3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.05
	ball.height = 0.11
	ball.radial_segments = 10
	ball.rings = 6
	ball.material = brown
	_drops.mesh = ball
	_drops.amount = 26
	_drops.lifetime = 0.8
	_drops.emitting = false
	_drops.position.y = 1.0
	_drops.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_drops.emission_sphere_radius = 0.34
	_drops.direction = Vector3.UP
	_drops.spread = 55.0
	_drops.initial_velocity_min = 1.0
	_drops.initial_velocity_max = 2.3
	_drops.gravity = Vector3(0, -6.5, 0)
	_drops.scale_amount_min = 0.5
	_drops.scale_amount_max = 1.3
	add_child(_drops)


func _tube(r: float, h: float, caps: bool) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = r
	m.bottom_radius = r
	m.height = h
	m.radial_segments = 40
	m.rings = 1
	m.cap_top = caps
	m.cap_bottom = caps
	return m


func _ring(a: float, b: float) -> TorusMesh:
	var m := TorusMesh.new()
	m.inner_radius = a
	m.outer_radius = b
	m.rings = 40
	m.ring_segments = 14
	return m


func _part(lake: Node3D, shape: PrimitiveMesh, m: Material, at: Vector3, parent: Node3D = self) -> Node3D:
	shape.material = m
	return lake.place(shape, Transform3D(Basis.IDENTITY, at), parent)


func _process(d: float) -> void:
	_t += d
	_shown = lerpf(_shown, level, 1.0 - exp(-d * 5.0))
	_lean = _lean.lerp(tilt, 1.0 - exp(-d * 12.0))
	var h := maxf(0.012, 0.84 * _shown)
	_choc.scale.y = h
	_choc.position.y = 0.11 + h / 2.0
	_top.position.y = 0.11 + h
	_top.rotation = Vector3(clampf(_lean.y, -1, 1) * 0.30, 0, -clampf(_lean.x, -1, 1) * 0.30)
	for i in _bits.size():
		_bits[i].position.y = 0.07 + 0.012 * sin(_t * 2.6 + i * 2.0)
	_drops.emitting = spill
