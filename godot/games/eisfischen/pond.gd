extends Node3D
## The fishing spot: one hole, snowman, rod and float per player. Visuals only.

const Lake := preload("res://assets/winter/lake.gd")
const HOLE_R := 0.42
const ROD := 1.75

const Props := preload("res://games/eisfischen/props.gd")
const Ice := preload("res://games/eisfischen/ice.gdshader")
const SHADOWS := 20
const PILE := 9                # catches lying beside a hole at most

## What can hang on the hook. Fish: v = speed (m/s), len = length of the shadow (m), big = it fights.
const CATCH := {
	"egli": {"name": "Egli", "pts": 2, "kg": [0.2, 0.6], "mesh": "fish_perch", "size": 0.66, "len": 0.95, "v": 0.85, "form": 0},
	"forelle": {"name": "Forelle", "pts": 4, "kg": [0.6, 1.8], "mesh": "fish_trout", "size": 0.88, "len": 1.35, "v": 1.10, "form": 0},
	"hecht": {"name": "Hecht", "pts": 8, "kg": [3.0, 9.0], "mesh": "fish_pike", "size": 1.30, "len": 2.05, "v": 1.35, "form": 0, "big": 1.0},
	"schaf": {"name": "Tauchschaf", "pts": 6, "kg": [38.0, 52.0], "mesh": "sheep", "size": 0.95, "len": 1.75, "v": 0.70, "form": 2, "big": 0.8, "solid": true, "joke": "Mäh-blubb! Es sucht den Wolfsbarsch."},
	"gold": {"name": "Goldforelle", "pts": 12, "kg": [1.0, 2.5], "mesh": "fish_trout", "size": 0.95, "len": 1.45, "v": 1.60, "form": 1, "big": 1.1},
	"stiefel": {"name": "Gummistiefel", "pts": 0, "mesh": "boot", "size": 0.55, "junk": true, "emoji": "🥾", "joke": "Grösse 47. Der andere läuft noch."},
	"zwerg": {"name": "Gartenzwerg", "pts": 0, "size": 0.62, "junk": true, "emoji": "🧙", "joke": "Er hat auch noch nichts gefangen."},
	"gebiss": {"name": "Grosis Gebiss", "pts": 0, "size": 0.42, "junk": true, "emoji": "🦷", "joke": "Grosi fagt: Merfi vielmal!"},
	"caquelon": {"name": "Caquelon", "pts": 0, "size": 0.55, "junk": true, "emoji": "🫕", "joke": "Wer sein Brot verliert, taucht hinterher."},
	"ente": {"name": "Badeente", "pts": 0, "mesh": "duck", "size": 0.40, "junk": true, "emoji": "🦆", "joke": "Sie wollte nur kurz planschen."},
	"alphorn": {"name": "Alphorn", "pts": 0, "size": 1.05, "junk": true, "emoji": "📯", "joke": "Spielt nur noch Blubb-blubb."},
	"wecker": {"name": "Wecker", "pts": 0, "mesh": "clock", "size": 0.40, "junk": true, "emoji": "⏰", "joke": "Der Fisch hat verschlafen."},
	"kaese": {"name": "Käse", "pts": 0, "size": 0.50, "junk": true, "emoji": "🧀", "joke": "Die Löcher hat der Hecht gemacht."},
	"dose": {"name": "Alte Dose", "pts": 0, "mesh": "can", "size": 0.36, "junk": true, "emoji": "🥫", "joke": "Ravioli, haltbar bis 1987."},
}


class Spot:
	var pos := Vector3.ZERO           # hole centre
	var man: Node3D
	var water: ShaderMaterial
	var float_: Node3D
	var line := ImmediateMesh.new()
	var hook := Vector3.ZERO          # where the line ends
	var dunk := 0.0                   # float pulled under, 0..1
	var bend := 0.05                  # rod bend, metres at the tip
	var lift := 0.0                   # rod raised on a strike, 0..1
	var ring := 9.0
	var stir := 0.0
	var prize: Node3D = null
	var color := Color.WHITE
	var phase := 0.0
	var parts: Array[Node3D] = []     # everything that moves along when the row makes room
	var loot := []                    # {item, kind, gain}, the last one on top


var lake: Lake
var spots: Array[Spot] = []
var shadows := []              # {x, z, turn, vis, kind, phase}, set by the game every frame
var seal: Node3D
var _t := 0.0
var _rod_mat: StandardMaterial3D
var _line_mat: StandardMaterial3D
const SEGMENTS := 16
const SIDES := 7
var _circle := PackedVector2Array()
var _vertices := PackedVector3Array()
var _normals := PackedVector3Array()
var _strip := PackedInt32Array()


func setup(colors: Array) -> void:
	_build_strip()
	lake = Lake.new()
	add_child(lake)
	var n := colors.size()
	var step := 1.42 if n > 4 else 2.0
	lake.setup(false, Vector4(0, -0.2, maxf(5.0, n * step * 0.5 + 3.2), 0))
	lake.ice_mat.shader = Ice              # keeps its parameters
	lake.ice_mat.set_shader_parameter("under_glow", 1.35)
	_rod_mat = lake.plain(Color(0.86, 0.60, 0.30), 0.35)
	_rod_mat.clearcoat_enabled = true
	_line_mat = StandardMaterial3D.new()
	_line_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_line_mat.albedo_color = Color(0.80, 0.88, 1.0)
	for i in n:
		_add(i, n, colors[i])
	_holes()
	var w := n * step * 0.5 + 1.7
	for q: Array in [[-w, 0.4, false], [w, 0.0, false], [-w * 0.55, -3.7, true], [w * 0.55, -3.9, true]]:
		lake.lantern_post(Vector3(q[0], 0, q[1]), PI if q[0] > 0 else 0.0, q[2])
	lake.string_lights([Vector3(-w, 2.24, 0.4), Vector3(-w * 0.55, 2.24, -3.7), Vector3(w * 0.55, 2.24, -3.9), Vector3(w, 2.24, 0.0)] as Array[Vector3], 0.4)
	seal = Props.seal(lake)
	add_child(seal)
	seal.hide()
	_draw_fish()


static func place_of(i: int, n: int) -> Vector3:
	var x := (i - (n - 1) * 0.5) * (1.42 if n > 4 else 2.0)
	return Vector3(x, 0, (1.25 if i % 2 == 0 else -0.95) if n > 4 else 0.6 - 0.10 * x * x)


func _add(i: int, n: int, color: Color) -> void:
	var s := Spot.new()
	s.pos = place_of(i, n)
	s.color = color
	s.phase = randf() * 6.0
	spots.append(s)
	s.parts.append(lake.place(lake.mesh_cached("hole"), Transform3D(Basis.IDENTITY, s.pos)))
	var disc := CylinderMesh.new()
	disc.top_radius = HOLE_R * 1.05
	disc.bottom_radius = HOLE_R * 1.05
	disc.height = 0.002
	disc.radial_segments = 48
	s.water = lake.shader_mat("water", {"noise": lake.tex("noise.png")})
	disc.material = s.water
	var w := lake.place(disc, Transform3D(Basis.IDENTITY, s.pos + Vector3(0, -0.07, 0)))
	w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.parts.append(w)
	s.man = lake.snowman(s.pos + Vector3(-0.66, 0.0, -0.86), 0.24, color, 0.94 + 0.05 * sin(i * 2.3))
	s.parts.append(s.man)
	s.parts.append(_bucket(s))
	s.float_ = _float(color)
	var mi := lake.place(s.line, Transform3D.IDENTITY)
	mi.custom_aabb = AABB(Vector3(-14, -1, -5), Vector3(28, 6, 10))
	s.hook = s.pos + Vector3(0, -0.02, 0)


## Somebody joined: the others move over.
func grow(color: Color) -> void:
	var n := spots.size() + 1
	for i in n - 1:
		var s := spots[i]
		var by := place_of(i, n) - s.pos
		s.pos += by
		for q in s.parts:
			q.position += by
		for l: Dictionary in s.loot:
			if is_instance_valid(l.item):
				l.item.position += by
	_add(n - 1, n, color)
	_holes()


func _holes() -> void:
	var holes: Array[Vector4] = []
	for s in spots:
		holes.append(Vector4(s.pos.x, s.pos.z, HOLE_R, 1.0))
	while holes.size() < 10:
		holes.append(Vector4.ZERO)
	lake.ice_mat.set_shader_parameter("holes", holes)


func _bucket(s: Spot) -> Node3D:
	var me := lake.mesh_cached("bucket")
	var bb := me.get_aabb()
	var k := 0.36 / maxf(bb.size.x, bb.size.z)
	return lake.place(me, Transform3D(Basis(Vector3.UP, s.phase).scaled(Vector3.ONE * k), s.pos + Vector3(-1.02, -bb.position.y * k, -0.16)))


## Fishing float: glossy, in the player's colour, white below, red-tipped antenna.
func _float(c: Color) -> Node3D:
	var n := Node3D.new()
	add_child(n)
	for q: Array in [[c, 0.105, 0.0, false], [Color(0.95, 0.95, 0.92), 0.100, -0.030, false], [Color(0.95, 0.95, 0.92), 0.014, 0.17, true], [Color(1.0, 0.25, 0.12), 0.020, 0.27, false]]:
		var mi := MeshInstance3D.new()
		var m := lake.plain(q[0], 0.2)
		m.clearcoat_enabled = true
		if q[3]:
			var cy := CylinderMesh.new()
			cy.top_radius = q[1]
			cy.bottom_radius = q[1]
			cy.height = 0.20
			cy.material = m
			mi.mesh = cy
		else:
			var sp := SphereMesh.new()
			sp.radius = q[1]
			sp.height = q[1] * 2.0
			sp.radial_segments = 40
			sp.rings = 20
			sp.material = m
			mi.mesh = sp
		mi.position.y = q[2]
		n.add_child(mi)
	return n


## A catch as a node, nose up, hanging from its own origin.
func make(kind: String) -> Node3D:
	var info: Dictionary = CATCH[kind]
	var n := Node3D.new()
	if not info.has("mesh"):
		Props.build(lake, kind, n, info.size)
		add_child(n)
		return n
	var me := lake.mesh_cached(info.mesh)
	var bb := me.get_aabb()
	var k: float = info.size / maxf(bb.size.x, maxf(bb.size.y, bb.size.z))
	var b := Basis.IDENTITY
	var mi := MeshInstance3D.new()
	mi.mesh = me
	if info.has("junk") or info.has("solid"):
		mi.transform = Transform3D(Basis.from_scale(Vector3.ONE * k), Vector3(-bb.get_center().x * k, -bb.end.y * k, -bb.get_center().z * k))
	else:
		b = Basis(Vector3(0, 0, 1), PI / 2)          # +x (nose) to +y
		mi.transform = Transform3D(b.scaled(Vector3.ONE * k), Vector3(0, -0.47 * k, 0))
		for i in me.get_surface_count():
			var sn := (me as ArrayMesh).surface_get_name(i).get_slice(".", 0)
			if sn == "fish_body" or sn == "fish_fin":
				var p := _skin(kind)
				p["fin"] = sn == "fish_fin"
				p["wriggle"] = 1.0
				mi.set_surface_override_material(i, lake.shader_mat("fish", p))
	n.add_child(mi)
	mi.name = "Mesh"
	lake.detach_on_exit(mi)
	if kind == "schaf":
		Props.mask(lake, mi)
	add_child(n)
	return n


static func _skin(kind: String) -> Dictionary:
	match kind:
		"egli": return {"back": Color(0.20, 0.27, 0.12), "flank": Color(0.72, 0.68, 0.32), "belly": Color(0.95, 0.92, 0.80), "accent": Color(0.92, 0.28, 0.10), "bars": 0.9, "spots": 0.0, "half_h": 0.16}
		"hecht": return {"back": Color(0.12, 0.20, 0.08), "flank": Color(0.42, 0.50, 0.24), "belly": Color(0.92, 0.90, 0.74), "accent": Color(0.85, 0.80, 0.50), "bars": 0.25, "spots": 1.0, "half_h": 0.075}
		"gold": return {"back": Color(0.95, 0.52, 0.06), "flank": Color(1.0, 0.76, 0.20), "belly": Color(1.0, 0.92, 0.62), "accent": Color(1.0, 0.45, 0.08), "bars": 0.0, "spots": 0.35, "half_h": 0.11, "metal": 0.65}
	return {"back": Color(0.24, 0.28, 0.24), "flank": Color(0.74, 0.66, 0.60), "belly": Color(0.95, 0.92, 0.88), "accent": Color(0.75, 0.16, 0.12), "bars": 0.0, "spots": 1.0, "half_h": 0.11}


func hand(s: Spot) -> Vector3:
	return s.man.position + Vector3(0.60, 0.98, 0.10)


func rod_point(s: Spot, t: float) -> Vector3:
	var a := hand(s)
	var tip := s.pos + Vector3(0.10 + s.lift * 0.10, 1.78 + s.lift * 0.62, 0.04 - s.lift * 0.35)
	var p := a.lerp(tip, t)
	return p + Vector3(0, 0.36 * sin(t * PI) - s.bend * t * t, 0)


func splash(s: Spot, big: float) -> void:
	s.ring = 0.0
	var p := GPUParticles3D.new()
	p.amount = int(30 + 90 * big)
	p.lifetime = 0.9
	p.one_shot = true
	p.explosiveness = 0.95
	p.layers = Lake.L_ICE
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	m.emission_ring_axis = Vector3.UP
	m.emission_ring_radius = 0.16
	m.emission_ring_inner_radius = 0.02
	m.emission_ring_height = 0.02
	m.direction = Vector3.UP
	m.spread = 28.0
	m.initial_velocity_min = 0.8 + big
	m.initial_velocity_max = 1.6 + 2.4 * big
	m.gravity = Vector3(0, -8.0, 0)
	m.scale_min = 0.25
	m.scale_max = 1.0
	m.color_ramp = lake.fade_ramp(0.02, 0.5)
	p.process_material = m
	p.draw_pass_1 = lake.particle_quad(0.07, Color(0.80, 0.93, 1.0, 0.85))
	p.position = s.pos + Vector3(0, -0.03, 0)
	p.emitting = true
	add_child(p)
	p.finished.connect(p.queue_free)


## Lay a catch down beside the hole; the pile is the scoreboard you can see.
func lay_down(s: Spot, item: Node3D, kind: String, gain: int) -> void:
	if s.loot.size() >= PILE:              # the oldest goes into the bucket
		var old: Dictionary = s.loot.pop_front()
		if is_instance_valid(old.item):
			old.item.queue_free()
	var used := s.loot.map(func(q): return q.at)
	var k := 0
	while k in used:
		k += 1
	s.loot.append({"item": item, "kind": kind, "gain": gain, "at": k})
	var to := s.pos + Vector3(0.74 + 0.08 * (k % 3), 0.07 + 0.07 * (k / 3), 0.36 - 0.16 * (k % 3) - 0.05 * (k / 3))
	var mesh_ := item.get_node_or_null("Mesh") as MeshInstance3D
	if mesh_:
		for i in mesh_.mesh.get_surface_count():
			var m := mesh_.get_surface_override_material(i)
			if m is ShaderMaterial and (m as ShaderMaterial).get_shader_parameter("wriggle") != null:
				(m as ShaderMaterial).set_shader_parameter("wriggle", 0.0)
	var flat: bool = not CATCH[kind].has("junk") and not CATCH[kind].has("solid")
	var rot := Vector3(PI / 2, 0, 0.7 + randf_range(-0.2, 0.2)) if flat else Vector3(PI / 2 * 0.95, randf_range(-0.5, 0.5), 0.0)
	var from := item.position
	var high := 0.35 + from.distance_to(to) * 0.25
	var t := item.create_tween().set_parallel()
	t.tween_method(func(u: float) -> void: item.position = from.lerp(to, u) + Vector3(0, sin(u * PI) * high, 0), 0.0, 1.0, 0.5 + from.distance_to(to) * 0.06).set_trans(Tween.TRANS_SINE)
	t.tween_property(item, "rotation", rot, 0.5)
	t.tween_property(item, "scale", Vector3.ONE * (0.80 if flat else 0.62), 0.5)


func animate(d: float) -> void:
	_t += d
	for s in spots:
		s.ring += d
		s.water.set_shader_parameter("ring_t", s.ring)
		s.water.set_shader_parameter("stir", s.stir)
		var bob := sin(_t * 1.7 + s.phase) * 0.012
		if s.prize:
			s.float_.position = s.hook + Vector3(0.0, 0.17, 0)
		else:
			s.hook = s.pos + Vector3(0.03 * sin(_t * 0.7 + s.phase), 0, 0.03 * cos(_t * 0.6 + s.phase))
			s.float_.position = s.hook + Vector3(0, -0.035 + bob - s.dunk * (0.30 + 0.05 * sin(_t * 23.0)), 0)
			s.float_.rotation = Vector3(0.10 * sin(_t * 1.1 + s.phase) + s.dunk * 0.5, 0, 0.10 * cos(_t * 0.9))
		_draw_rod(s)
	_draw_fish()


## All rods share the same topology. An initial duplicate fixes winding,
## then two degenerate vertices connect consecutive strips without a seam.
func _build_strip() -> void:
	_vertices.resize((SEGMENTS + 1) * SIDES)
	_normals.resize(_vertices.size())
	for k in SIDES:
		_circle.append(Vector2.from_angle(TAU * k / SIDES))
	_strip.append(SIDES)
	for i in SEGMENTS:
		if i > 0:
			_strip.append(_strip[-1])
			_strip.append((i + 1) * SIDES)
		for k in SIDES + 1:
			_strip.append((i + 1) * SIDES + k % SIDES)
			_strip.append(i * SIDES + k % SIDES)


func _draw_rod(s: Spot) -> void:
	var im := s.line
	im.clear_surfaces()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _rod_mat)
	for i in SEGMENTS + 1:
		var t := float(i) / SEGMENTS
		var centre := rod_point(s, t)
		var dir := (rod_point(s, minf(1.0, t + 0.02)) - rod_point(s, maxf(0.0, t - 0.02))).normalized()
		var a := dir.cross(Vector3(0, 0, 1)).normalized()
		var b := dir.cross(a)
		var r := lerpf(0.026, 0.010, t) if t > 0.16 else 0.040
		for k in SIDES:
			var index := i * SIDES + k
			var normal := a * _circle[k].x + b * _circle[k].y
			_normals[index] = normal
			_vertices[index] = centre + normal * r
	for index in _strip:
		im.surface_set_normal(_normals[index])
		im.surface_add_vertex(_vertices[index])
	im.surface_end()
	var tip := rod_point(s, 1.0)
	var end := s.float_.position + Vector3(0, 0.26, 0)
	var side := (end - tip).cross(lake.cam.global_position - tip).normalized() * 0.0065
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _line_mat)
	for i in 9:
		var t := i / 8.0
		var p := tip.lerp(end, t)
		im.surface_add_vertex(p - side)
		im.surface_add_vertex(p + side)
	im.surface_end()


func _draw_fish() -> void:
	var a: Array[Vector4] = []
	var b: Array[Vector4] = []
	for f: Dictionary in shadows:
		if a.size() == SHADOWS:
			break
		var sl: bool = f.kind == "robbe"
		var info: Dictionary = {} if sl else CATCH[f.kind]
		a.append(Vector4(f.x, f.z, f.turn, f.vis))
		b.append(Vector4(2.1 if sl else info.len, _t * -7.0 + f.phase, 0.12, 3.0 if sl else float(info.form)))
	while a.size() < SHADOWS:
		a.append(Vector4.ZERO)
		b.append(Vector4(1, 0, 0, 0))
	lake.ice_mat.set_shader_parameter("fish", a)
	lake.ice_mat.set_shader_parameter("fish_form", b)
