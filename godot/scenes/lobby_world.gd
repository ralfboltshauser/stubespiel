extends Control
## The picture behind the menu: the frozen lake of the ice games, live, with one
## snowman per player. It has its own viewport, because a game brings its own lake.
## Snowmen stand in seat order; place_of(pid) tells the menu where to put the name.

const Lake := preload("res://assets/winter/lake.gd")
const SCALE := 0.94
const POD := Vector3(1.2, 0, 2.6)  # middle of the scoreboard, in front of the lanterns
const PILLAR := 3.2

var lake: Lake
var _vp: SubViewport
var _men := {}  # pid -> {node, at: Vector3}
var _t := 0.0
var _eye := Vector3(7.0, 3.4, 10.5)  # flies in from here once
var _look := Vector3(-5.0, 4.2, -30.0)
var _pod := {}  # pid -> {man, col, at}: ice pillars of the scoreboard
var _zoom := 0.0  # 0 close .. 1 for a full table
var _set := ""     # name of the set while a game plays here
var _props: Node3D # what that set brought along
var _deco: Array = []  # lanterns and lights of the menu
var _cast := {}    # pid -> {node, seen, pos, size}: snowmen a game has on the ice
var _spot_light: SpotLight3D
var _was := {}     # light of the menu


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vp)
	var pic := TextureRect.new()
	pic.texture = _vp.get_texture()
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pic.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(pic)
	resized.connect(_fit)
	get_window().size_changed.connect(_fit)
	_fit()
	lake = Lake.new()
	_vp.add_child(lake)
	lake.setup(false, Vector4(1.2, -0.4, 6.4, 0))
	var had := lake.get_child_count()
	for q: Array in [[-3.6, 0.6, false], [6.0, 0.4, false], [-2.6, -4.6, true], [5.4, -4.8, true]]:
		lake.lantern_post(Vector3(q[0], 0, q[1]), PI if q[0] > 0 else 0.0, q[2])
	lake.string_lights([Vector3(-3.6, 2.24, 0.6), Vector3(-2.6, 2.24, -4.6), Vector3(1.4, 2.5, -5.2), Vector3(5.4, 2.24, -4.8), Vector3(6.0, 2.24, 0.4)] as Array[Vector3], 0.32)
	_deco = lake.get_children().slice(had)
	visibility_changed.connect(_sleep)
	_camera(0.0)


## The lake costs nothing while a game is on.
func _sleep() -> void:
	var on := is_visible_in_tree() or _set != ""
	process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	lake._refl_vp.render_target_update_mode = _vp.render_target_update_mode


## As sharp as the window, but no more than about 1440 lines.
func _fit() -> void:
	var s := Vector2(get_window().size)
	if s.x > 0 and s.y > 0:
		_vp.size = Vector2i(s * minf(1.0, 1440.0 / s.y))


func _process(d: float) -> void:
	_t += d
	_camera(d)
	_move_cast(d)


func _camera(d: float) -> void:
	if _set != "":
		var view: Array = SETS[_set]
		var g := 1.0 - exp(-d * 2.6)
		_eye = _eye.lerp(view[0], g)
		_look = _look.lerp(view[1], g)
		lake.cam.position = _eye
		lake.cam.look_at(_look)
		lake.cam.fov = 44.0
		lake.focus(8.5, 1.8 if _set != "herdentrieb" else 6.0)
		return
	if not _pod.is_empty():
		var s := sin(_t * 0.16)
		_eye = _eye.lerp(Vector3(POD.x + s * 0.5, 2.3, POD.z + 9.5), 1.0 - exp(-d * 0.9))
		_look = Vector3(POD.x + s * 0.1, 1.3, POD.z - 1.0)
		lake.cam.position = _eye
		lake.cam.look_at(_look)
		lake.cam.fov = 44.0
		lake.focus(_eye.z - POD.z + 0.2, 1.5)
		return
	var many := clampf((_men.size() - 3) / 5.0, 0.0, 1.0)
	_zoom = lerpf(_zoom, many, 1.0 - exp(-d * 1.6))
	var sway := sin(_t * 0.13)
	var eye := Vector3(sway * 0.45, lerpf(1.55, 1.95, _zoom), lerpf(7.0, 9.0, _zoom))
	var look := Vector3(sway * 0.12, lerpf(0.36, 0.28, _zoom), -1.0)
	var k := 1.0 - exp(-d * 1.1)
	_eye = _eye.lerp(eye, k)
	_look = _look.lerp(look, k)
	lake.cam.position = _eye
	lake.cam.look_at(_look)
	lake.cam.fov = 44.0
	lake.focus(_eye.z + 0.2, 1.5)


## Who sits at the table now; newcomers drop in from above.
func seat(pids: Array, lively := true) -> void:
	for pid in _men.keys():
		if pid not in pids:
			_leave(pid)
	for i in pids.size():
		var at := _spot(i, pids.size(), _half_width())
		if _men.has(pids[i]):
			var m: Dictionary = _men[pids[i]]
			if m.at != at:
				m.at = at
				m.node.create_tween().tween_property(m.node, "position", at, 0.8).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
				if lively:
					lake.hop(m.node, 0.14, 2)
		else:
			_men[pids[i]] = {"node": _enter(pids[i], at, i, lively), "at": at}
			_men[pids[i]].node.visible = _pod.is_empty() and _set == ""


## How much ice the picture shows left and right of its middle, for a full table.
func _half_width() -> float:
	return tan(deg_to_rad(22.0)) * 9.1 * _vp.size.x / maxf(1.0, _vp.size.y)


## A shallow arc right of the join card; two staggered rows from five people on.
static func _spot(i: int, n: int, half: float) -> Vector3:
	var step := 1.02 if n > 4 else 1.35
	if n > 8:  # exactly the width that is free beside the card
		step = minf(step, 1.31 * half / (n - 1))
	var x := (i - (n - 1) * 0.5) * step
	var z := (0.5 if i % 2 == 0 else -1.0) if n > 4 else 0.3 - 0.07 * x * x
	x += (0.255 * half if n > 8 else 1.5) if n > 4 else 1.3
	return Vector3(x * ((9.0 - z) / 9.0 if n > 4 else 1.0), 0, z)  # evenly spaced as seen, not on the ice


func _enter(pid: String, at: Vector3, i: int, lively: bool) -> Node3D:
	var man := lake.snowman(at, 0.16 - 0.10 * at.x, Room.color_of(pid), SCALE * (1.0 + 0.045 * sin(i * 2.3)))
	if lively:
		man.position.y = 5.5
		var t := man.create_tween()
		t.tween_property(man, "position:y", 0.0, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		t.tween_callback(func(): _puff(at); lake.hop(man, 0.2, 2))
	return man


func _leave(pid: String) -> void:
	var man: Node3D = _men[pid].node
	_men.erase(pid)
	var t := man.create_tween()
	t.tween_property(man, "scale", Vector3.ONE * 0.01, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	t.tween_callback(man.queue_free)


## Snow thrown up by a landing.
func _puff(at: Vector3) -> void:
	var p := GPUParticles3D.new()
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	m.emission_ring_axis = Vector3.UP
	m.emission_ring_radius = 0.45
	m.emission_ring_inner_radius = 0.3
	m.emission_ring_height = 0.05
	m.direction = Vector3.UP
	m.spread = 65.0
	m.initial_velocity_min = 0.8
	m.initial_velocity_max = 2.6
	m.gravity = Vector3(0, -4.5, 0)
	m.scale_min = 0.4
	m.scale_max = 1.3
	m.color_ramp = lake.fade_ramp(0.05, 0.4)
	p.amount = 90
	p.lifetime = 1.0
	p.one_shot = true
	p.explosiveness = 0.95
	p.process_material = m
	p.draw_pass_1 = lake.particle_quad(0.09, Color(0.95, 0.97, 1.0, 0.85))
	p.position = at + Vector3(0, 0.05, 0)
	lake.add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)


func hop(pid: String) -> void:
	if _pod.has(pid):
		lake.hop(_pod[pid].man, 0.22, 2)
		return
	if _men.has(pid):
		lake.hop(_men[pid].node, 0.22, 2)


## Feet of the snowman in this control's coordinates.
func place_of(pid: String) -> Vector2:
	if not _men.has(pid):
		return Vector2(-999, -999)
	var at: Vector3 = _men[pid].node.position
	return lake.cam.unproject_position(Vector3(at.x, 0.0, at.z + 0.38)) / Vector2(_vp.size) * size


func in_front(pid: String) -> bool:
	return _men.has(pid) and _men[pid].at.z > 0.0


# --- scoreboard: everybody on an ice pillar ---------------------------------------------------

## Puts these players side by side on the ice, each on a pillar that is still under
## water. `aside` moves them into the left half.
func podium(pids: Array, aside := false) -> void:
	end_podium()
	for pid in _men:
		_men[pid].node.visible = false
	var half := tan(deg_to_rad(22.0)) * 9.6 * _vp.size.x / maxf(1.0, _vp.size.y)
	var n := pids.size()
	var step := minf(1.75, half * 1.84 / n)
	for i in n:
		var pid: String = pids[i]
		var c := Room.color_of(pid)
		var at := POD + Vector3((i - (n - 1) * 0.5) * step - (half * 0.48 if aside else 0.0), 0.0, 0.0)
		var col := Node3D.new()
		col.position = at + Vector3(0, -0.1, 0)
		lake.add_child(col)
		var radius := minf(0.62, step * 0.45)
		var shape := CylinderMesh.new()
		shape.top_radius = radius
		shape.bottom_radius = radius * 1.12
		shape.height = PILLAR
		shape.radial_segments = 56
		var ice_ := lake.plain(Color(0.62, 0.84, 0.95).lerp(c, 0.55), 0.10)
		ice_.clearcoat_enabled = true
		ice_.rim_enabled = true
		ice_.rim = 0.7
		ice_.emission_enabled = true
		ice_.emission = c
		ice_.emission_energy_multiplier = 0.22
		shape.material = ice_
		lake.place(shape, Transform3D(Basis.IDENTITY, Vector3(0, -PILLAR / 2.0, 0)), col)
		var cap := SphereMesh.new()  # a cushion of snow on top
		cap.radius = 1.0
		cap.height = 2.0
		cap.radial_segments = 48
		cap.rings = 24
		cap.material = lake.snow_mat(0.75, 0.8, 0.7, true)
		lake.place(cap, Transform3D(Basis.from_scale(Vector3(radius * 1.10, 0.13, radius * 1.10)), Vector3(0, 0.0, 0)), col)
		var man := lake.snowman(Vector3.ZERO, -0.07 * (at.x - POD.x), c, minf(0.86, step * 0.72))
		man.reparent(col, false)
		man.position = Vector3(0, 0.06, 0)
		_pod[pid] = {"man": man, "col": col, "at": at, "tall": 1.72 * minf(0.86, step * 0.72)}
	_eye = Vector3(POD.x - 1.6, 1.2, POD.z + 7.6)
	_camera(0.0)


func end_podium() -> void:
	if _pod.is_empty():
		return
	for pid in _pod:
		_pod[pid].col.queue_free()
	_pod = {}
	_eye = Vector3(2.0, 2.4, 9.5)
	_look = Vector3(0.0, 1.0, -4.0)
	for pid in _men:
		_men[pid].node.visible = true


## Pushes a pillar out of the ice until its top is `h` metres high.
func raise(pid: String, h: float, sec: float) -> void:
	if not _pod.has(pid):
		return
	var p: Dictionary = _pod[pid]
	if p.col.position.y < 0.0:
		_puff(p.at)
	p.col.create_tween().tween_property(p.col, "position:y", h, sec).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func cheer_for(pids: Array) -> void:
	for pid in _pod:
		lake.hop(_pod[pid].man, 0.34 if pid in pids else 0.10, 4 if pid in pids else 1)
	for i in 4:
		var c := Room.color_of(pids[i % pids.size()]) if not pids.is_empty() else Lake.WARM
		get_tree().create_timer(0.15 + i * 0.7).timeout.connect(func(): if not _pod.is_empty(): lake.firework(Vector3([-14, 20, 2, 30][i], [34, 38, 42, 33][i], -90), c))


func _on_screen(at: Vector3) -> Vector2:
	return lake.cam.unproject_position(at) / Vector2(_vp.size) * size


## Where the pillar leaves the ice, and just above the hat.
func pod_foot(pid: String) -> Vector2:
	return _on_screen(_pod[pid].at + Vector3(0, 0, 0.62)) if _pod.has(pid) else Vector2(-999, -999)


func pod_head(pid: String) -> Vector2:
	return _on_screen(_pod[pid].col.position + Vector3(0, 0.1 + _pod[pid].tall, 0)) if _pod.has(pid) else Vector2(-999, -999)


# --- lent to a game ---------------------------------------------------------------------------
# A game thinks in points of the picture: claim(), stand() and spot() take a place
# on the canvas and find the spot on the ice that is seen there.

## eye, look, ambient colour, ambient energy, last daylight, exposure
const SETS := {
	"spaltpilz": [Vector3(0, 2.5, 9.0), Vector3(0, 1.75, -1.6), Color(0.65, 0.39, 0.68), 0.53, 0.48, 0.95],
	"wer_isch_s": [Vector3(1.2, 2.4, 9.0), Vector3(1.2, 1.75, -1.6), Color(0.36, 0.40, 0.74), 0.42, 0.30, 0.86],
	"bluff": [Vector3(0.6, 2.4, 9.0), Vector3(0.9, 1.75, -1.6), Color(0.50, 0.34, 0.82), 0.52, 0.34, 0.92],
	"kritzelpost": [Vector3(1.6, 2.4, 9.0), Vector3(1.3, 1.75, -1.6), Color(0.42, 0.50, 0.72), 0.60, 0.95, 1.04],
	"hoeher_tiefer": [Vector3(1.2, 2.5, 9.0), Vector3(1.2, 1.8, -1.6), Color(0.24, 0.56, 0.72), 0.56, 0.55, 0.96],
	"schwindler": [Vector3(0.4, 2.4, 9.0), Vector3(0.7, 1.75, -1.6), Color(0.26, 0.34, 0.86), 0.46, 0.26, 0.88],
	"schoggi": [Vector3(1.4, 2.7, 9.0), Vector3(1.2, 1.7, -1.6), Color(0.72, 0.50, 0.42), 0.62, 0.70, 1.0],
	"rueckwaerts": [Vector3(0.9, 2.4, 9.0), Vector3(1.0, 1.75, -1.6), Color(0.70, 0.36, 0.62), 0.54, 0.40, 0.92],
	"herdentrieb": [Vector3(1.2, 6.0, 12.0), Vector3(1.2, 2.55, 0.0), Color(0.34, 0.52, 0.86), 0.66, 0.85, 1.0],
}


func borrow(id: String) -> void:
	end_podium()
	_set = id
	var view: Array = SETS[id]
	_was = {"c": lake.env.ambient_light_color, "e": lake.env.ambient_light_energy, "k": lake.key.light_energy, "x": lake.env.tonemap_exposure, "l": lake.lanterns.size()}
	lake.env.ambient_light_color = view[2]
	lake.env.ambient_light_energy = view[3]
	lake.key.light_energy = view[4]
	lake.env.tonemap_exposure = view[5]
	for pid in _men:
		_men[pid].node.visible = false
	_props = Node3D.new()
	lake.add_child(_props)
	match id:
		"herdentrieb": _build_pasture()
		"schwindler":
			_beam(Vector3(-3.6, 6.5, 3.4), Vector3(-0.6, 0, -1.6), Color(0.40, 0.56, 1.0))
			_beam(Vector3(5.8, 6.5, 3.4), Vector3(2.6, 0, -1.6), Color(1.0, 0.30, 0.34))
		"bluff":
			_beam(Vector3(-3.4, 6.5, 3.4), Vector3(-1.4, 0, -1.6), Color(0.78, 0.36, 1.0))
			_beam(Vector3(5.6, 6.5, 3.4), Vector3(3.6, 0, -1.6), Color(1.0, 0.66, 0.24))
	_sleep()


func give_back() -> void:
	if _set == "":
		return
	_set = ""
	for pid in _cast:
		_cast[pid].node.queue_free()
	_cast = {}
	spot(null)
	_spot_light = null
	_props.queue_free()
	_props = null
	for n in _deco:
		n.visible = true
	lake.env.ambient_light_color = _was.c
	lake.env.ambient_light_energy = _was.e
	lake.key.light_energy = _was.k
	lake.env.tonemap_exposure = _was.x
	lake.lanterns.resize(_was.l)  # those of the set are gone
	for pid in _men:
		_men[pid].node.visible = _pod.is_empty()  # the scoreboard may be up already
	_sleep()


## Texture of the live picture, for a second view of it.
func picture() -> Texture2D:
	return _vp.get_texture()


## What is seen at this point of the canvas: {at: on the ice, m: metres per point}.
func ground(p: Vector2) -> Dictionary:
	var full := get_viewport_rect().size
	var px := Vector2(_vp.size) * p / full
	var from := lake.cam.project_ray_origin(px)
	var dir := lake.cam.project_ray_normal(px)
	if dir.y > -0.035:
		dir.y = -0.035
	var at := from + dir * (-from.y / dir.y)
	var deep := (at - from).dot(-lake.cam.global_basis.z)
	return {"at": at, "m": 2.0 * deep * tan(deg_to_rad(lake.cam.fov / 2.0)) / full.y}


## Puts a model of `metres` height on the ice at `p`, `tall` points high.
func stand(n: Node3D, p: Vector2, tall: float, metres: float, lift := 0.0) -> void:
	var g := ground(p)
	n.position = g.at + Vector3(0, lift * g.m, 0)
	n.scale = Vector3.ONE * maxf(0.001, tall * g.m / metres)


## A player's snowman belongs here; call it every frame while it should stay.
func claim(pid: String, p: Vector2, tall: float) -> void:
	if _set == "":
		return
	var g := ground(p)
	var c: Dictionary = _cast.get(pid, {})
	if c.is_empty():
		c = {"node": lake.snowman(g.at, 0.0, Room.color_of(pid), 1.0), "pos": g.at, "size": 0.0, "seen": _t}
		_cast[pid] = c
	elif c.size < 0.02:
		c.pos = g.at
	c.seen = _t
	c["to"] = g.at
	c["want"] = tall * g.m / 1.79


## For things a game builds itself; they leave with the game.
func add(n: Node3D) -> void:
	_props.add_child(n)


func cheer(pid: String) -> void:
	if _cast.has(pid):
		lake.hop(_cast[pid].node, 0.3, 2)


func _move_cast(d: float) -> void:
	for pid in _cast:
		var c: Dictionary = _cast[pid]
		var here: bool = _t - c.seen < 0.12
		c.pos = c.pos.lerp(c.to, 1.0 - exp(-d * 7.0))
		c.size = lerpf(c.size, c.want if here else 0.0, 1.0 - exp(-d * (6.0 if here else 14.0)))
		var n: Node3D = c.node
		n.visible = c.size > 0.02
		var going: float = clampf(c.pos.distance_to(c.to) * 1.6, 0.0, 1.0)
		n.position = c.pos + Vector3(0, absf(sin(_t * 11.0 + c.to.x)) * 0.16 * going, 0)
		var sway := sin(_t * 1.3 + c.to.x * 1.7)
		n.basis = Basis.from_euler(Vector3(0, -0.075 * (c.pos.x - lake.cam.position.x) + 0.05 * sway, 0.012 * sway)).scaled(Vector3(1, 1 + 0.008 * sin(_t * 2.1 + c.to.x), 1) * maxf(0.001, c.size))


## A follow spot from above on this point of the canvas; null puts it out.
func spot(p: Variant, energy := 26.0) -> void:
	if p == null:
		if _spot_light:
			var old := _spot_light
			var t := old.create_tween()
			t.tween_property(old, "light_energy", 0.0, 0.3)
			t.tween_callback(old.queue_free)
			_spot_light = null
		return
	var at: Vector3 = ground(p).at + Vector3(0, 0.6, 0)
	if _spot_light == null:
		_spot_light = _beam(at + Vector3(0.4, 6.0, 1.6), at, Color(1.0, 0.86, 0.62), 9.0)
	_spot_light.light_energy = energy
	_spot_light.look_at_from_position(at + Vector3(0.4, 6.0, 1.6), at, Vector3.FORWARD)


func _beam(from: Vector3, to: Vector3, c: Color, angle := 17.0) -> SpotLight3D:
	var l := SpotLight3D.new()
	l.light_color = c
	l.light_energy = 20.0
	l.spot_range = 16.0
	l.spot_angle = angle
	l.spot_attenuation = 0.6
	l.spot_angle_attenuation = 0.7
	l.light_volumetric_fog_energy = 5.0
	l.shadow_enabled = angle < 12.0
	_props.add_child(l)
	l.look_at_from_position(from, to, Vector3.FORWARD)
	return l


## One of the two ice pillars of Höher oder tiefer.
func pillar(c: Color) -> Node3D:
	var n := Node3D.new()
	_props.add_child(n)
	var shape := CylinderMesh.new()
	shape.top_radius = 1.0
	shape.bottom_radius = 1.08
	shape.height = 1.0
	shape.radial_segments = 64
	var m := lake.plain(Color(0.62, 0.84, 0.95).lerp(c, 0.4), 0.08)
	m.clearcoat_enabled = true
	m.rim_enabled = true
	m.rim = 0.7
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = 0.2
	shape.material = m
	lake.place(shape, Transform3D(Basis.IDENTITY, Vector3(0, 0.5, 0)), n)
	var foot := SphereMesh.new()  # snow drifted against it
	foot.radius = 1.0
	foot.height = 2.0
	foot.material = lake.snow_mat(0.75, 0.8, 0.7, true)
	lake.place(foot, Transform3D(Basis.IDENTITY, Vector3.ZERO), n).name = "Foot"
	return n


## From `foot` up to the canvas height `top`, `wide` points across.
func set_pillar(n: Node3D, foot: Vector2, top: float, wide: float) -> void:
	var g := ground(foot)
	var r: float = wide / 2.0 * g.m
	var h: float = maxf(0.02, (foot.y - top) * g.m)
	n.position = g.at + Vector3(0, 0, -r * 0.7)
	n.scale = Vector3(r, h, r * 0.7)
	n.get_node("Foot").scale = Vector3(1.22, 0.13 / h, 1.3)


func sheep(c: Color) -> Node3D:
	var n := Node3D.new()
	_props.add_child(n)
	var body := lake.place(lake.mesh_cached("sheep"), Transform3D.IDENTITY, n)
	body.name = "Body"
	lake.detach_on_exit(body)
	var me := body.mesh as ArrayMesh
	for i in me.get_surface_count():
		var m: Material
		match me.surface_get_name(i).get_slice(".", 0):
			"wool":
				var w := lake.plain(Color(0.98, 0.95, 0.89), 0.95)
				w.normal_enabled = true
				w.normal_texture = lake.tex("snow_n.jpg")
				w.uv1_scale = Vector3(3, 2, 1)
				w.rim_enabled = true
				w.rim = 0.35
				w.emission_enabled = true
				w.emission = Color(0.30, 0.32, 0.40)
				w.emission_energy_multiplier = 0.35
				m = w
			"face": m = lake.plain(Color(0.075, 0.065, 0.10), 0.5)
			"eye":
				m = lake.plain(Color.WHITE, 0.2)
				m.emission_enabled = true
				m.emission = Color(0.45, 0.45, 0.45)
			"pupil": m = lake.plain(Color(0.01, 0.01, 0.015), 0.1)
			"nose": m = lake.plain(Color(0.86, 0.42, 0.48), 0.5)
			_: m = lake.shader_mat("knit", {"color": c.darkened(0.05), "stripes": 0.0})
		body.set_surface_override_material(i, m)
	return n


## Deep snow with a fence at the back and lanterns along it.
func _build_pasture() -> void:
	for n in _deco:
		n.visible = false
	var field := PlaneMesh.new()
	field.size = Vector2(90, 46)
	field.material = lake.snow_mat(0.22, 1.1, 1.0)
	lake.place(field, Transform3D(Basis.IDENTITY, Vector3(1, 0.015, -1)), _props).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var wood := lake.material("beam")
	var cap := lake.snow_mat(0.75, 0.8, 0.7)
	var line := func(x: float) -> Vector3: return Vector3(x, 0, -10.6 + 0.5 * sin(x * 0.35))
	for i in 25:
		var at: Vector3 = line.call(-23.0 + i * 2.0)
		var post := BoxMesh.new()
		post.size = Vector3(0.20, 1.5, 0.20)
		post.material = wood
		lake.place(post, Transform3D(Basis.IDENTITY, at + Vector3(0, 0.7, 0)), _props)
		var hat := SphereMesh.new()
		hat.radius = 0.19
		hat.height = 0.22
		hat.material = cap
		lake.place(hat, Transform3D(Basis.IDENTITY, at + Vector3(0, 1.47, 0)), _props)
		if i == 24:
			break
		var to: Vector3 = line.call(-21.0 + i * 2.0)
		for y in [0.5, 1.05]:
			for part in 2:
				var rail := BoxMesh.new()
				rail.size = Vector3(at.distance_to(to), 0.16 if part == 0 else 0.07, 0.07 if part == 0 else 0.12)
				rail.material = wood if part == 0 else cap
				var x := (to - at).normalized()
				lake.place(rail, Transform3D(Basis(x, Vector3.UP, x.cross(Vector3.UP)), (at + to) / 2.0 + Vector3(0, y + (0.0 if part == 0 else 0.10), 0.12)), _props)
		if i % 4 == 2:
			lake.hang_lantern(_props, at + Vector3(0, 1.0, 0.45), false, 5.0, 9.0)
