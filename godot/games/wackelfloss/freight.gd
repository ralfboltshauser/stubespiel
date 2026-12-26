extends RefCounted
## Build each toy as a single vertex-coloured mesh, shared by all boats.
var _st: SurfaceTool
var _ball := SphereMesh.new()
var _tube := CylinderMesh.new()
var _cone := CylinderMesh.new()
var _box := BoxMesh.new()
var _paint := StandardMaterial3D.new()
var toys: Array[Mesh] = []
var raft: Mesh

func _init() -> void:
	_paint.vertex_color_use_as_albedo = true
	_paint.vertex_color_is_srgb = true
	_paint.roughness = 0.62
	_ball.radial_segments = 16
	_ball.rings = 9
	_tube.radial_segments = 18
	_cone.radial_segments = 20
	_cone.top_radius = 0.14
	for model in [_cow, _sofa, _horn, _cheese, _logs]:
		_st = SurfaceTool.new()
		_st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_st.set_material(_paint)
		model.call()
		toys.append(_st.commit())
	raft = toys.pop_back()

func _part(mesh: PrimitiveMesh, color: String, at: Vector3, size: Vector3, angle := 0.0) -> void:
	var data := mesh.get_mesh_arrays()
	var v: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	var base := Basis(Vector3.BACK, angle) * Basis.from_scale(size)
	var normals := base.inverse().transposed()
	var c := Color(color)
	for i in data[Mesh.ARRAY_INDEX]:
		_st.set_color(c)
		_st.set_normal((normals * n[i]).normalized())
		_st.add_vertex(at + base * v[i])

func _oval(c: String, x: float, y: float, z: float, w: float, h: float, depth: float, a := 0.0) -> void:
	_part(_ball, c, Vector3(x,y,z), Vector3(w,h,depth), a)

# CylinderMesh has unit diameter and a height of two.
func _rod(c: String, x: float, y: float, z: float, w: float, h: float, a := 0.0) -> void:
	_part(_tube, c, Vector3(x,y,z), Vector3(w,h*0.5,w), a)

func _cow() -> void:
	const MILK := "fff8ea"
	const SPOT := "2b202b"
	for q in [-1.0,1.0]:
		for z in [-0.19,0.19]:
			_rod(MILK, q*0.42-0.12,0.28,z,0.18,0.42)
			_rod(SPOT, q*0.42-0.12,0.08,z,0.19,0.16)
	_oval(MILK, -0.1,0.71,0,1.52,0.9,0.9)
	_oval(SPOT, -0.46,0.75,0.32,0.48,0.55,0.21,0.43)
	_oval(SPOT, 0.06,0.91,0.29,0.37,0.52,0.23,-0.28)
	_oval(SPOT, -0.1,1.09,-0.07,0.51,0.16,0.55)
	_oval(SPOT, -0.88,0.55,0,0.1,0.62,0.09,-0.35)
	_oval("dd3e39", 0.49,0.8,0,0.38,0.74,0.8,0.5)
	_rod("ffba22", 0.53,0.52,0.34,0.24,0.21)
	_oval(MILK, 0.6,1.09,0.13,0.78,0.81,0.72)
	for q in [-1.0,1.0]:
		_oval(SPOT, 0.6+q*0.42,1.27,0.12,0.33,0.15,0.16,q*0.32)
		_part(_cone, "ffdb90", Vector3(0.6+q*0.23,1.48,0.13), Vector3(0.15,0.13,0.15), -q*0.32)
		_oval(SPOT, 0.6+q*0.17,1.17,0.45,0.095,0.14,0.08)
		_oval(SPOT, 0.6+q*0.13,0.97,0.705,0.068,0.078,0.04)
	_oval("fa9d91", 0.6,0.94,0.49,0.65,0.42,0.47)

func _sofa() -> void:
	for q in [-1.0,1.0]:
		for z in [-0.3,0.3]:
			_rod("592825", q*0.69,0.15,z,0.13,0.3)
		_oval("d6234b", q*0.39,0.79,-0.24,1.14,0.99,0.45)
		_oval("ff5965", q*0.37,0.57,0.09,1,0.35,0.91)
		_oval("a11844", q*0.83,0.58,0,0.46,0.75,1.12)
		_oval("ff5965", q*0.83,0.85,0,0.41,0.27,1.09)
		_oval("ffa55c", q*0.39,0.96,-0.018,0.085,0.085,0.05)
	_part(_box, "ad1940", Vector3(0,0.33,0), Vector3(1.69,0.33,0.83))
	_part(_box, "ffc045", Vector3(0.39,0.86,0.18), Vector3(0.46,0.46,0.23), 0.23)

func _horn() -> void:
	_rod("874021", -0.65,0.24,0,0.12,0.47)
	_part(_cone, "db7927", Vector3(-0.18,0.64,0), Vector3(0.35,0.99,0.35), 1.14)
	for i in 6:
		_rod("ffcd61", -0.89+i*0.28,0.32+i*0.13,0,0.36-i*0.039,0.06,1.14)
	_oval("ce641f", 0.76,0.37,0,0.74,0.75,0.61)
	_part(_cone, "e38929", Vector3(0.86,0.71,0), Vector3(0.84,0.36,0.84), PI-0.37)
	_rod("ffd361", 0.98,1.03,0,0.9,0.11,-0.37)
	_rod("803823", 1.005,1.085,0,0.76,0.016,-0.37)

func _cheese() -> void:
	_rod("ef7b1d", 0,0.41,0,1.53,0.77)
	_rod("ffca35", 0,0.41,0,1.55,0.61)
	_rod("ffcf45", 0,0.8,0,1.43,0.02)
	for spot in [Vector3(-0.26,0.32,0.25),Vector3(0.25,0.09,0.35),Vector3(-0.36,-0.24,0.2)]:
		_rod("d8801c",spot.x,0.82,spot.y,spot.z,0.02)
	for i in 5:
		_oval("ca6018", sin(i*0.52-1.04)*0.77,0.31+0.18*(i%2),cos(i*0.52-1.04)*0.77,0.17,0.17,0.08)

func _logs() -> void:
	for i in 7:
		_rod("ae5e2d" if i%2 == 0 else "cf8243",0,0,(i-3)*0.36,0.37,4.6-0.1*(i%3),PI*0.5)
	for q in [-1.0,1.0]:
		for j in 2:
			_part(_box, "ffbf71", Vector3(q*(1.8+j*0.09),0,0), Vector3(0.075,0.42,2.57))
		_oval("fff6eb", q*1.93,0.21,-0.83,0.63,0.15,0.67)
