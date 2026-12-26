extends Node3D
## The moving banks give all lanes one horizon. Only the course under each pair
## of skates uses that player's speed, so the scenery can never change a score.
const Lake := preload("res://assets/winter/lake.gd")
const Course := preload("res://games/gratwanderung/course.gd")
const LENGTH := 10.0
const COUNT := 6
var lake: Lake
var tint: Color
var sections: Array[Node3D] = []
var sheep: Array[MeshInstance3D] = []
var lamps: Array[OmniLight3D] = []
var travel := 0.0
var snowball := SphereMesh.new()
var shard: ArrayMesh
var rng := RandomNumberGenerator.new()


func build(world: Lake, kind: int, edge: float) -> void:
	lake = world
	rng.seed = 178 + kind
	snowball.radial_segments = 14
	snowball.rings = 8
	snowball.material = lake.snow_mat(0.55)
	match kind:
		Course.VILLAGE:
			tint = Color("#c5f6ff")
			_light(Color("#6787c1"), Color("#ffcf97"), Color("#ca9783"), 0.003)
			lake.string_lights([Vector3(-edge, 2.86, -13), Vector3(edge, 2.86, -13)], 0.68, 0.42, self)
			for side in [-1, 1]:
				_post(self, side, edge, -13)
		Course.FOREST:
			tint = Color("#92ffdc")
			_light(Color("#6da8aa"), Color("#dcffd3"), Color("#347d85"), 0.006)
			for i in 21:
				_place(self, "fir_a", Vector3((i - 10) * 2.4, 0, -39 + sin(i) * 3), i, rng.randf_range(0.5, 1.0))
		Course.GORGE:
			tint = Color("#d4bcff")
			_light(Color("#896bd8"), Color("#91d9ff"), Color("#4930a3"), 0.007)
			shard = _crystal()
			for i in 18:
				_spire(self, Vector3((i - 8.5) * 3, -1, -42 + 2 * cos(i)), 3.3, rng.randf_range(7, 19), sin(i) * 0.22)
	for i in COUNT:
		var tile := Node3D.new()
		add_child(tile)
		sections.append(tile)
		for side in [-1, 1]:
			match kind:
				Course.VILLAGE:
					_village(tile, side, edge, i)
				Course.FOREST:
					_forest(tile, side, edge, i)
				Course.GORGE:
					_gorge(tile, side, edge, i)
	advance(0, 0)


func _light(ambient: Color, sun: Color, mist: Color, density: float) -> void:
	lake.key.light_color = sun
	lake.env.ambient_light_color = ambient
	lake.env.fog_light_color = mist
	lake.env.fog_density = density
	lake.env.volumetric_fog_albedo = mist.lightened(0.42)
	lake.ice_mat.set_shader_parameter("ambient", ambient)
	lake.ice_mat.set_shader_parameter("ambient_energy", 0.48)


func advance(distance: float, time: float) -> void:
	travel += distance
	for i in sections.size():
		# Wrap behind the spectator. Tall scenery is always outside the lanes.
		sections[i].position.z = 12 - fposmod(12 + LENGTH * i - travel, COUNT * LENGTH)
	for i in sheep.size():
		var hop := maxf(0, sin(time * 6.3 + i * 2.4))
		sheep[i].position.y = 0.39 + 0.34 * hop
		sheep[i].rotation.z = 0.16 * hop * sin(time * 3 + i)


func _place(parent: Node3D, model: String, at: Vector3, yaw: float, size: float) -> MeshInstance3D:
	var xf := Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * size), at)
	var prop := lake.place(lake.mesh_cached(model), xf, parent)
	prop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return prop


func _drift(tile: Node3D, at: Vector3, size: Vector3) -> void:
	lake.place(snowball, Transform3D(Basis.from_scale(size), at), tile)


func _post(tile: Node3D, side: int, edge: float, z: float) -> void:
	var post := lake.lantern_post(Vector3(side * edge, 0, z), PI if side > 0 else 0.0)
	post.reparent(tile, false)
	post.scale = Vector3.ONE * 1.4
	lamps.append(lake.lanterns.back())


func _exit_tree() -> void:
	# The lake flickers every registered lantern each frame, even between runs.
	if is_instance_valid(lake):
		for lamp in lamps:
			lake.lanterns.erase(lamp)


func _village(tile: Node3D, side: int, edge: float, i: int) -> void:
	var z := 1.7 * side
	_post(tile, side, edge, z)
	var house: String = ["chalet_a", "chalet_b", "chalet_c"][(i + side + 1) % 3]
	_place(tile, house, Vector3(side * (edge + 4.95), 0, z), -side * 1.15, 0.54)
	_place(tile, "fir_c", Vector3(side * (edge + 1.9), 0, z - 4.6), i, 0.43)
	_drift(tile, Vector3(side * (edge + 2), 0, z), Vector3(4.3, 1.1, 11.5))


func _forest(tile: Node3D, side: int, edge: float, i: int) -> void:
	for j in 5:
		var at := Vector3(side * (edge + 1.8 + (j % 2) * 2.2), 0, j * 2.0 - 4 + side * 0.9)
		_place(tile, "fir_a" if j % 2 else "fir_c", at, j * 1.7, rng.randf_range(0.49, 0.92))
		_drift(tile, at, Vector3(4.35, rng.randf_range(1.1, 2.7), 5.6))
	if (i + side + 1) % 3 == 0:
		var fan := _place(tile, "sheep", Vector3(side * (edge + 0.26), 0.39, 0.2), -side * 0.68, 0.9)
		var colors := {"wool": Color("#fff8e7"), "face": Color("#211c32"), "eye": Color.WHITE, "pupil": Color.BLACK,
			"nose": Color("#ed93a6"), "scarf": Color("#f05237")}
		var mesh := fan.mesh as ArrayMesh
		for k in mesh.get_surface_count():
			fan.set_surface_override_material(k, lake.plain(colors[mesh.surface_get_name(k).get_slice(".", 0)]))
		sheep.append(fan)


func _gorge(tile: Node3D, side: int, edge: float, i: int) -> void:
	for j in 5:
		var z := j * 2.0 - 4.0 + side * 0.76
		_spire(tile, Vector3(side * (edge + 3.5), -0.6, z), 2.35, rng.randf_range(6, 13), -side * 0.18)
		_spire(tile, Vector3(side * (edge + 0.92), -0.3, z), 0.74, rng.randf_range(1.1, 4.4), -side * rng.randf_range(0, 0.48))
		_spire(tile, Vector3(side * (edge + 0.25), -0.2, z + 0.7), 0.36, rng.randf_range(0.8, 1.85), side * 0.22)
	var glow := lake.omni(Vector3(side * (edge - 0.1), 1.1, 0), 6.0, 2.0, false, tile)
	glow.light_color = Color("#58eaff") if i % 2 else Color("#b073ff")


func _spire(tile: Node3D, at: Vector3, radius: float, height: float, lean: float) -> void:
	var b := Basis(Vector3.BACK, lean) * Basis(Vector3.UP, rng.randf_range(0, TAU))
	var piece := lake.place(shard, Transform3D(b * Basis.from_scale(Vector3(radius, height, radius)), at), tile)
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Hexagonal columns with individually lit faces and a frosted tip.
func _crystal() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)
	for i in 6:
		var a := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 6)
		var b := Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + 1) / 6)
		var c := a * 0.78 + Vector3.UP * 0.77
		var d := b * 0.78 + Vector3.UP * 0.77
		for p: Vector3 in [a, b, c, b, d, c, c, d, Vector3.UP]:
			surface.set_uv(Vector2(float(i) / 6.0, p.y))
			surface.add_vertex(p)
	surface.generate_normals()
	surface.set_material(_prism())
	return surface.commit()


func _prism() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = preload("res://games/gratwanderung/prism.gdshader")
	return material
