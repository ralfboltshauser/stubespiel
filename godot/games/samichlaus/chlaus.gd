extends Node3D
## Wooden toy Chlaus. The head, bell arm and pompom each follow the turn a beat apart.

const Lake := preload("res://assets/winter/lake.gd")
var lake: Lake
var round_mesh := SphereMesh.new()
var bell_arm := Node3D.new()
var head := Node3D.new()
var pom: Node3D
var eyes: Array[Node3D] = []
var lights: Array[OmniLight3D] = []
var bulb: StandardMaterial3D
var white: Material
var red: Material
var gold: Material
var leather: Material
var pine: Material
var lamp_color := Color.WHITE


func _piece(parent: Node3D, at: Vector3, dimensions: Vector3, mat: Material, mesh: Mesh = round_mesh) -> MeshInstance3D:
	var obj := lake.place(mesh, Transform3D(Basis.from_scale(dimensions), at), parent)
	obj.material_override = mat
	return obj


func _cone(base: float, tip: float) -> CylinderMesh:
	var shape := CylinderMesh.new()
	shape.radial_segments = 24
	shape.top_radius = tip
	shape.bottom_radius = base
	shape.height = 1.0
	return shape


func setup(world: Lake) -> void:
	lake = world
	lake.add_child(self)
	position = Vector3(0, 0, -7.7)
	round_mesh.rings = 12
	round_mesh.radial_segments = 24
	white = lake.shader_mat("knit", {"color": Color("#fff2dc")})
	red = lake.shader_mat("knit", {"color": Color("#c82123")})
	gold = lake.plain(Color("#ffc15b"), 0.26, 0.46)
	leather = lake.plain(Color("#341d23"), 0.4)
	pine = lake.plain(Color("#0e5951"))
	var peach := lake.plain(Color("#f9a76c"))
	var blush := lake.plain(Color("#f26645"))
	var coal := lake.material("coal")
	var ring := TorusMesh.new()
	ring.inner_radius = 0.195
	ring.outer_radius = 0.228
	ring.rings = 28
	ring.ring_segments = 8
	add_child(head)
	head.position.y = 2.67
	for side: float in [-1.0, 1.0]:
		_piece(self, Vector3(side * 0.46, 0.24, 0.14), Vector3(0.78, 0.5, 1.1), leather)
		_piece(self, Vector3(side * 0.98, 1.72, 0), Vector3(0.66, 1.12, 0.72), red).rotation.z = side * 0.44
		_piece(head, Vector3(side * 0.85, 0.12, 0), Vector3(0.42, 0.47, 0.47), peach)
		_piece(head, Vector3(side * 0.47, 0.05, 0.65), Vector3(0.46, 0.31, 0.22), blush)
		var eye := _piece(head, Vector3(side * 0.32, 0.31, 0.77), Vector3(0.167, 0.25, 0.12), coal)
		eyes.append(eye)
		_piece(head, Vector3(side * 0.32, 0.24, 0.83), Vector3.ONE, gold, ring).rotation.x = PI / 2
		_piece(head, Vector3(side * 0.32, 0.56, 0.67), Vector3(0.45, 0.13, 0.18), white).rotation.z = side * 0.17
		_piece(head, Vector3(side * 0.29, -0.05, 0.92), Vector3(0.76, 0.26, 0.29), white).rotation.z = -side * 0.32
	_piece(self, Vector3(0, 1.32, 0), Vector3(2.32, 2.38, 2.0), red)
	_piece(self, Vector3(0, 0.58, 0), Vector3(1.97, 0.38, 1.76), white)
	_piece(self, Vector3(0, 1.24, 0), Vector3(2.37, 0.29, 2.03), leather, _cone(0.5, 0.5))
	_piece(self, Vector3(0, 1.24, 1.01), Vector3(0.49, 0.39, 0.09), gold, BoxMesh.new())
	_piece(self, Vector3(0, 1.24, 1.06), Vector3(0.29, 0.19, 0.06), leather, BoxMesh.new())
	_piece(self, Vector3(-1.24, 1.33, 0.12), Vector3(0.62, 0.31, 0.68), white)
	_piece(self, Vector3(-1.25, 1.13, 0.22), Vector3(0.54, 0.56, 0.6), pine)
	add_child(bell_arm)
	bell_arm.position = Vector3(1.11, 1.58, 0)
	_piece(bell_arm, Vector3(0.21, 0, 0), Vector3(0.65, 0.58, 0.6), red)
	_piece(bell_arm, Vector3(0.48, 0, 0), Vector3(0.26, 0.6, 0.62), white)
	_piece(bell_arm, Vector3(0.78, 0, 0), Vector3(0.62, 0.54, 0.58), pine)
	_piece(bell_arm, Vector3(0.97, -0.22, 0), Vector3(0.13, 0.8, 0.13), leather, _cone(0.5, 0.5))
	_piece(bell_arm, Vector3(0.97, -0.47, 0), Vector3(0.74, 0.5, 0.74), gold, _cone(0.55, 0.24))
	_piece(bell_arm, Vector3(0.97, -0.72, 0), Vector3(0.22, 0.24, 0.22), gold)
	_piece(head, Vector3(0, 0.15, 0), Vector3(1.9, 1.77, 1.68), peach)
	_piece(head, Vector3(0, 0, -0.25), Vector3(2.03, 1.65, 1.45), white)
	_piece(head, Vector3(0, -0.22, 0.46), Vector3(1.8, 1.17, 1.14), white)
	for i in range(-3, 4):
		_piece(head, Vector3(i * 0.22, -0.66 + i*i*0.043, 0.69), Vector3(0.49, 0.58, 0.51), white)
	_piece(head, Vector3(0, -0.27, 1.02), Vector3(0.23, 0.22, 0.09), leather)
	_piece(head, Vector3(0, 0.11, 0.99), Vector3(0.44, 0.35, 0.38), blush)
	_piece(head, Vector3(0, 1.05, 0), Vector3(1.95, 0.9, 1.87), red, _cone(0.52, 0.24))
	_piece(head, Vector3(0, 0.71, 0), Vector3(2.14, 0.44, 2.07), white)
	_piece(head, Vector3(-0.27, 1.39, 0), Vector3(1.39, 0.61, 0.96), red).rotation.z = 0.14
	pom = _piece(head, Vector3(-0.96, 1.22, 0), Vector3.ONE * 0.51, white)
	lake.omni(Vector3(0, 3.5, -4.9), 5, 2.6)
	_lanterns()


func _lanterns() -> void:
	bulb = lake.plain(Color.WHITE)
	bulb.emission_enabled = true
	bulb.emission_energy_multiplier = 3.5
	var pole := _cone(0.5, 0.5)
	var timber := lake.material("beam")
	for q: float in [-1.0, 1.0]:
		var x := 7.5 * q
		lake.lantern_post(Vector3(x, 0, 3.4), PI if q > 0 else 0.0)
		lake.lantern_post(Vector3(x, 0, -1.2), PI if q > 0 else 0.0)
		for side: float in [3.4, 7.5]:
			_piece(lake, Vector3(q * side, 1.55, -6.3), Vector3(0.2, 3.1, 0.2), timber, pole)
			_piece(lake, Vector3(q * side, 3.2, -6.3), Vector3.ONE * 0.53, bulb)
			_piece(lake, Vector3(q * side, 3.43, -6.3), Vector3(0.55, 0.19, 0.55), white)
			lights.append(lake.omni(Vector3(q * side, 2.92, -6), 5, 1.7))
		lake.string_lights([Vector3(3.4 * q, 2.9, -6.3), Vector3(x, 2.9, -6.3)], 0.48, 0.32)
		lake.string_lights([Vector3(x, 2.9, -6.3), Vector3(x, 1.65, -1.2), Vector3(x, 1.65, 3.4)])


func sack(at: Vector3) -> Node3D:
	var bag := Node3D.new()
	lake.add_child(bag)
	bag.position = at
	_piece(bag, Vector3(0, 0.38, 0), Vector3(0.88, 0.93, 0.8), red)
	_piece(bag, Vector3(0, 0.89, 0), Vector3(0.54, 0.32, 0.54), red, _cone(0.23, 0.61))
	_piece(bag, Vector3(0, 0.77, 0), Vector3(0.55, 0.18, 0.55), gold)
	for side: float in [-1.0, 1.0]:
		_piece(bag, Vector3(side * 0.12, 0.74, 0.24), Vector3(0.33, 0.15, 0.17), gold).rotation.z = side * 0.4
	_piece(bag, Vector3(0, 0.46, 0.39), Vector3(0.26, 0.26, 0.05), white, BoxMesh.new()).rotation.z = PI / 4
	return bag


func pose(turn: float, time: float, surprise: float, color: Color) -> void:
	rotation.y = PI * (1.0 - turn)
	position.y = 0.45 * sin(turn * PI) + 0.23 * absf(sin(surprise * TAU)) * surprise
	head.rotation.y = 0.36 * sin(time * 3.1)
	head.rotation.z = 0.16 * sin(time * 2.3) + surprise * 0.24
	head.rotation.x = -0.18 * turn
	head.position.y = 2.67 + sin(time * 4.8) * 0.05
	pom.position.y = 1.22 + sin(time * 5.0) * 0.09 + surprise * 0.22
	bell_arm.rotation.z = -0.6 + turn * 1.18 + (0.14 + 0.4 * surprise) * sin(time * 8.6)
	for eye in eyes:
		eye.scale.y = 0.25 * (1.0 + surprise) * (0.1 if fmod(time, 3.2) < 0.12 else 1.0)
	if lamp_color != color:
		lamp_color = color
		bulb.emission = color
		bulb.albedo_color = color
		for light in lights:
			light.light_color = color
