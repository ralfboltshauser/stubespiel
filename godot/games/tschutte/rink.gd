extends RefCounted
## All the small parts of the rink are baked into one MultiMesh per finish.

var lake: Node3D
var batches := {}
var snow: Material
var wood: Material
var paint: Material
var cord: Material
var colours := []
var rod := CylinderMesh.new()
var sphere := SphereMesh.new()


func _init(world: Node3D, size: Vector2, mouth: float, teams: Array) -> void:
	lake = world
	rod.radial_segments = 10
	sphere.radial_segments = 14
	sphere.rings = 7
	snow = lake.snow_mat()
	wood = lake.material("beam")
	paint = glow(Color("#cbe7ff"), 0.42)
	cord = glow(Color("#cfe1e6"), 0.15)
	for tint in teams:
		colours.append(glow(tint, 0.85))
	var w := size.x
	var h := size.y
	var posts: Array[Vector3] = []
	for x in [-9.0, -4.5, 0.0, 4.5, 9.0]:
		var top := Vector3(x, 2.95, -h-1.6)
		posts.append(top)
		line(top, top - Vector3.UP * 3.0, 0.078, wood)
		dot(top, Vector3(.15, .12, .15), snow)
		if absf(x) > 8.0:
			lake.hang_lantern(lake, top + Vector3(0, -0.85, .24))
	lake.string_lights(posts, 0.54, 0.52)
	for side in [-1.0, 1.0]:
		var z: float = side * h
		line(Vector3(-w,.15,z), Vector3(w,.15,z), .16, wood)
		line(Vector3(-w,.29,z), Vector3(w,.29,z), .09, snow)
		for k in 19:
			var at := Vector3(k-w, .22, z + side*.12)
			line(at - Vector3.UP*.22, at + Vector3.UP*.22, .105, wood)
			dot(at + Vector3.UP*.22, Vector3(.13,.08,.13), snow)
		var x: float = side*w
		var m: Material = colours[0 if side < 0 else 1]
		for s in [-1.0, 1.0]:
			var a := Vector3(x, .2, h*s)
			var b := Vector3(x, .2, mouth*s)
			line(a, b, .19, m)
			line(a + Vector3.UP*.16, b + Vector3.UP*.16, .09, snow)
			line(Vector3(x,0,mouth*s), Vector3(x,2.15,mouth*s), .115, m)
			dot(Vector3(x,2.15,mouth*s), Vector3(.17,.16,.17), snow)
			line(Vector3(x,2.15,mouth*s), Vector3(x+side*1.15,0,mouth*s), .055, m)
		line(Vector3(x,2.15,-mouth), Vector3(x,2.15,mouth), .115, m)
		line(Vector3(x,2.24,-mouth), Vector3(x,2.24,mouth), .065, snow)
		for k in 17:
			var p := Vector3(x,2.15,lerpf(-mouth,mouth,k/16.0))
			line(p, p+Vector3(side*1.15,-2.15,0), .013, cord)
		for k in 8:
			var p := Vector3(x+side*1.15*(k/8.0),2.15*(1.0-k/8.0),0)
			line(p-Vector3.BACK*mouth, p+Vector3.BACK*mouth, .013, cord)
		arc(x, 3.4, PI/2 if side > 0 else -PI/2, PI, m)
		for z0 in [-3.6, 3.6]:
			# Team-coloured chevrons point towards the opposing goal.
			for s in [-1, 1]:
				line(Vector3(side*3.7,.016,z0+s*.48), Vector3(side*3.0,.016,z0), .073, m)
	arc(0, 2.0, 0, TAU, paint)
	line(Vector3(0,.014,-h),Vector3(0,.014,h),.037,paint)
	for material in batches:
		for mesh in batches[material]:
			var copy: Mesh = mesh.duplicate()
			copy.material = material
			lake._multi(copy, batches[material][mesh], material == snow or material == wood)


func arc(x: float, radius: float, start: float, sweep: float, m: Material) -> void:
	var last := Vector3.ZERO
	for k in 49:
		var a := start+sweep*k/48.0
		var v := Vector3(x+cos(a)*radius,.017,sin(a)*radius)
		if k:
			line(last,v,.043,m)
		last = v


func add(mesh: Mesh, mat: Material, at: Vector3, b: Basis) -> void:
	if not mat in batches:
		batches[mat] = {}
	if not mesh in batches[mat]:
		batches[mat][mesh] = []
	batches[mat][mesh].append(Transform3D(b, at))


func line(a: Vector3, b: Vector3, r: float, mat: Material) -> void:
	var rot := Basis(Quaternion(Vector3.UP, a.direction_to(b)))
	add(rod, mat, (a+b)*.5, rot * Basis.from_scale(Vector3(r*2,a.distance_to(b)*.5,r*2)))


func dot(p: Vector3, r: Vector3, mat: Material) -> void:
	add(sphere, mat, p, Basis.from_scale(r*2.0))


func glow(c: Color, k: float) -> StandardMaterial3D:
	var m: StandardMaterial3D = lake.plain(c)
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = k
	return m


func ring(parent: Node3D, mat: Material, radius: float) -> MeshInstance3D:
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = radius-.075
	ring_mesh.outer_radius = radius+.075
	ring_mesh.rings = 32
	ring_mesh.ring_segments = 8
	ring_mesh.material = mat
	return lake.place(ring_mesh, Transform3D(Basis.IDENTITY, Vector3.UP*.06), parent)


func snowball(radius: float) -> Node3D:
	var ball := Node3D.new()
	lake.add_child(ball)
	var me := SphereMesh.new()
	me.radius = radius
	me.height = 2.0*radius
	me.material = lake.snow_mat(.72, 1.1, 1.4, true)
	lake.place(me, Transform3D.IDENTITY, ball)
	var patch := CylinderMesh.new()
	patch.radial_segments = 5
	patch.top_radius = radius*.3
	patch.bottom_radius = radius*.34
	patch.height = radius*.085
	patch.material = lake.material("coal")
	# The twelve vertices of an icosahedron give evenly spaced coal patches.
	for k in 3:
		for a in [-1,1]:
			for b in [-1,1]:
				var v := [0.0,float(a),1.618*b]
				var n := Vector3(v[k],v[(k+1)%3],v[(k+2)%3]).normalized()
				lake.place(patch,Transform3D(Basis(Quaternion(Vector3.UP,n)),n*radius*.964),ball)
	return ball
