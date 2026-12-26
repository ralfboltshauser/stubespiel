extends Node3D
## The frozen lake at dusk, shared by Eisstock and Eisfischen.
## North (-Z) is the village shore; the rink's centre circle sits at the origin.
## Call setup() once in the tree, then drive `cam` and call focus() every frame.

const DIR := "res://assets/winter/"
const Layout := preload("res://assets/winter/layout.gd")
const L_ICE := 2          # visual layer the reflection pass skips
const WARM := Color(1.0, 0.62, 0.28)

var cam: Camera3D
var env: Environment
var ice_mat: ShaderMaterial
var ice: MeshInstance3D
var key: DirectionalLight3D
var attrs: CameraAttributesPractical
var lanterns: Array[OmniLight3D] = []

var _refl_vp: SubViewport
var _refl_cam: Camera3D
var _mats := {}
var _noise: Texture2D
var _saved := {}
var _t := 0.0


func setup(rink := true, clearing := Vector4.ZERO) -> void:
	_noise = tex("noise.png")
	_quality(true)
	_sky_and_light()
	_terrain()
	_forest()
	_village()
	_ice(rink, clearing)
	_snowfall()
	cam = Camera3D.new()
	cam.fov = 38.0
	cam.near = 0.06
	cam.far = 4000.0
	attrs = CameraAttributesPractical.new()
	attrs.dof_blur_far_enabled = true
	attrs.dof_blur_near_enabled = true
	attrs.dof_blur_amount = 0.05
	cam.attributes = attrs
	add_child(cam)
	cam.make_current()
	_reflection()


func _exit_tree() -> void:
	_quality(false)


## The TV may be 4K; render the 3D picture at no more than about 1080p there.
func _quality(on: bool) -> void:
	var vp := get_viewport()
	if vp == null:
		return
	if on:
		_saved = {"s": vp.scaling_3d_scale, "m": vp.scaling_3d_mode, "a": vp.positional_shadow_atlas_size, "aa": vp.msaa_3d}
		vp.msaa_3d = Viewport.MSAA_2X
		var h := float(vp.get_window().size.y) if vp.get_window() else 1080.0
		if h > 1200.0:
			vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
			vp.scaling_3d_scale = clampf(1080.0 / h, 0.5, 1.0)
		vp.positional_shadow_atlas_size = 2048
	elif not _saved.is_empty():
		vp.scaling_3d_scale = _saved.s
		vp.scaling_3d_mode = _saved.m
		vp.positional_shadow_atlas_size = _saved.a
		vp.msaa_3d = _saved.aa


## Where the picture is sharp, in metres from the camera.
func focus(d: float, width := 1.0) -> void:
	attrs.dof_blur_far_distance = d + maxf(5.0, d * 0.9) * width
	attrs.dof_blur_far_transition = maxf(10.0, d * 2.5)
	attrs.dof_blur_near_distance = d * 0.45
	attrs.dof_blur_near_transition = d * 0.35


# --- materials ----------------------------------------------------------------------------

func tex(file: String) -> Texture2D:
	return load(DIR + "tex/" + file)


func shader_mat(shader: String, params := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(DIR + "shaders/%s.gdshader" % shader)
	for k in params:
		m.set_shader_parameter(k, params[k])
	return m


func snow_mat(scale := 0.28, bump := 1.0, sparkle := 1.0, local := false) -> ShaderMaterial:
	return shader_mat("snow", {"tex_a": tex("snow_a.jpg"), "tex_n": tex("snow_n.jpg"), "noise": _noise,
		"scale": scale, "bump": bump, "sparkle": sparkle, "local_space": local})


func pbr(file: String, tint := Color.WHITE, uv := 1.0, normal := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex(file + "_a.jpg")
	m.albedo_color = tint
	m.normal_enabled = true
	m.normal_texture = tex(file + "_n.jpg")
	m.normal_scale = normal
	var r := tex(file + "_r.jpg")
	m.roughness_texture = r
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	m.ao_enabled = true
	m.ao_texture = r
	m.uv1_scale = Vector3.ONE * uv
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m


func plain(c: Color, rough := 0.7, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m


## Materials by the names used in _src/models.py.
func material(n: String) -> Material:
	n = n.get_slice(".", 0)
	if _mats.has(n):
		return _mats[n]
	var m: Material
	match n:
		"snow": m = snow_mat()
		"planks": m = pbr("planks", Color(0.50, 0.40, 0.33))
		"beam": m = pbr("beam", Color(0.62, 0.52, 0.45), 1.5)
		"plaster": m = pbr("plaster", Color(0.88, 0.84, 0.78))
		"rock": m = pbr("rock", Color(0.55, 0.58, 0.62), 1.2)
		"slate": m = pbr("beam", Color(0.42, 0.46, 0.56), 2.0)
		"bark": m = pbr("bark", Color(0.62, 0.58, 0.56), 1.0)
		"trim": m = pbr("planks", Color(0.95, 0.86, 0.74), 2.0, 0.4)
		"trim2": m = pbr("planks", Color(0.55, 0.42, 0.33), 1.0)
		"shutter": m = pbr("planks", Color(0.75, 0.20, 0.15), 2.0, 0.5)
		"door": m = pbr("planks", Color(0.42, 0.55, 0.42), 1.5)
		"metal": m = plain(Color(0.10, 0.10, 0.11), 0.42, 0.9)
		"coal": m = plain(Color(0.02, 0.02, 0.024), 0.55)
		"carrot": m = plain(Color(0.92, 0.34, 0.06), 0.55)
		"clock":
			var c := plain(Color(0.95, 0.90, 0.75), 0.5)
			c.emission_enabled = true
			c.emission = Color(1.0, 0.80, 0.5)
			c.emission_energy_multiplier = 0.7
			m = c
		"icicle":
			var i := plain(Color(0.62, 0.78, 0.90, 0.72), 0.05)
			i.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			i.rim_enabled = true
			i.rim = 0.8
			m = i
		"window":
			var w := plain(Color(0.02, 0.02, 0.02), 0.12)
			w.emission_enabled = true
			w.emission_texture = tex("window.png")
			w.emission_energy_multiplier = 3.4
			m = w
		"Lantern_01_0": m = shader_mat("lantern", {"tex": load(DIR + "ph/Lantern_01/textures/Lantern_01_brass_diff_1k.jpg"), "tex_n": load(DIR + "ph/Lantern_01/textures/Lantern_01_brass_nor_gl_1k.jpg"), "arm": load(DIR + "ph/Lantern_01/textures/Lantern_01_brass_arm_1k.jpg"), "opacity": load(DIR + "ph/Lantern_01/textures/opacity.jpg")})
		"Lantern_01_1":
			var gl := plain(Color(1.0, 0.62, 0.30, 0.16), 0.05)
			gl.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			gl.emission_enabled = true
			gl.emission = Color(1.0, 0.50, 0.18)
			gl.emission_energy_multiplier = 0.8
			m = gl
		"wooden_broom_1": m = plain(Color(0.28, 0.24, 0.20), 0.5, 0.3)
		"wooden_broom_0": m = ph_mat("wooden_broom/textures/wooden_broom", 0.0)
		"rubber_boots_0": m = ph_mat("rubber_boots/textures/rubber_boots", 0.0, 0.5)
		"rubber_duck_toy_0": m = ph_mat("rubber_duck_toy/textures/rubber_duck_toy", 0.0, 0.45)
		"can_rusted_0": m = ph_mat("can_rusted/textures/can_rusted", 0.4, 0.4)
		"alarm_clock_01_0": m = ph_mat("alarm_clock_01/textures/alarm_clock_01", 0.4, 0.4)
		"alarm_clock_01_1":
			var ag := plain(Color(0.85, 0.92, 1.0, 0.10), 0.05)
			ag.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m = ag
		"wooden_bucket_01_0": m = ph_mat("wooden_bucket_01/textures/wooden_bucket_01", 0.0)
		"icewall":
			var iw := plain(Color(0.30, 0.62, 0.74), 0.12)
			iw.emission_enabled = true
			iw.emission = Color(0.05, 0.22, 0.30)
			m = iw
		"fish_eye": m = plain(Color(0.92, 0.72, 0.28), 0.12, 0.3)
		"fir": m = shader_mat("fir", {"tex": tex("fir_branch.png"), "tex_n": tex("fir_branch_n.png")})
		_: m = plain(Color.MAGENTA)
	_mats[n] = m
	return m


## glow: a little of its own colour as light, so small things read against the dark ice.
func ph_mat(path: String, metal: float, glow := 0.0) -> StandardMaterial3D:
	var m := plain(Color.WHITE, 1.0, metal)
	m.albedo_texture = load(DIR + "ph/%s_diff_1k.jpg" % path)
	m.normal_enabled = true
	m.normal_texture = load(DIR + "ph/%s_nor_gl_1k.jpg" % path)
	m.roughness_texture = load(DIR + "ph/%s_arm_1k.jpg" % path)
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = Color.BLACK
		m.emission_texture = m.albedo_texture
		m.emission_energy_multiplier = glow
	return m


## Mesh of a model from models/, with materials assigned by surface name.
func mesh(model: String) -> Mesh:
	var s := (load(DIR + "models/%s.glb" % model) as PackedScene).instantiate()
	var mi: MeshInstance3D = s.find_children("*", "MeshInstance3D", true, false)[0]
	var me := mi.mesh.duplicate() as Mesh
	for i in me.get_surface_count():
		var sm := mi.mesh.surface_get_material(i)
		me.surface_set_material(i, material(sm.resource_name if sm else "snow"))
	s.free()
	return me


func place(me: Mesh, xf: Transform3D, parent: Node = self) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = me
	mi.transform = xf
	parent.add_child(mi)
	return mi


static func surface_named(me: Mesh, n: String) -> int:
	for i in me.get_surface_count():
		if me is ArrayMesh and (me as ArrayMesh).surface_get_name(i).begins_with(n):
			return i
	return -1


# --- world --------------------------------------------------------------------------------

func _sky_and_light() -> void:
	var sm := shader_mat("sky", {"pano": load(DIR + "sky/dusk.hdr"), "turn": 0.06, "energy": 1.0})
	var sky := Sky.new()
	sky.sky_material = sm
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.29, 0.51, 0.80)
	env.ambient_light_energy = 0.55
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.0
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.04
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.glow_hdr_threshold = 1.1
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = Color(0.32, 0.46, 0.66)
	env.fog_light_energy = 0.55
	env.fog_density = 0.00075
	env.fog_sky_affect = 0.0
	env.fog_height = 6.0
	env.fog_height_density = 0.012
	env.fog_aerial_perspective = 0.35
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.007
	env.volumetric_fog_albedo = Color(0.80, 0.87, 1.0)
	env.volumetric_fog_emission = Color(0.20, 0.27, 0.42)
	env.volumetric_fog_emission_energy = 0.05
	env.volumetric_fog_length = 90.0
	env.volumetric_fog_ambient_inject = 0.3
	env.volumetric_fog_sky_affect = 0.0
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.04
	env.adjustment_saturation = 1.04
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	key = DirectionalLight3D.new()     # last light over the right-hand ridge
	key.light_color = Color(1.0, 0.88, 0.78)
	key.light_energy = 0.65
	key.light_angular_distance = 1.6
	key.rotation_degrees = Vector3(-17, 128, 0)
	key.shadow_enabled = true
	key.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	key.directional_shadow_max_distance = 95.0
	key.directional_shadow_split_1 = 0.14
	key.directional_shadow_blend_splits = true
	key.shadow_blur = 1.4
	key.light_volumetric_fog_energy = 0.35
	add_child(key)
	var fill := DirectionalLight3D.new()   # the blue half of the sky, from behind the camera
	fill.light_color = Color(0.45, 0.60, 1.0)
	fill.light_energy = 0.28
	fill.rotation_degrees = Vector3(-52, -24, 0)
	fill.light_specular = 0.2
	fill.light_volumetric_fog_energy = 0.0
	add_child(fill)


func _terrain() -> void:
	var v := mesh("valley")
	v.surface_set_material(0, snow_mat(0.16, 1.1, 0.6))
	place(v, Transform3D.IDENTITY).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := mesh("mountains")
	m.surface_set_material(0, shader_mat("mountain", {"nmap": tex("mountain_normal.png"), "cavity": tex("mountain_cavity.png"),
		"rock": tex("rock_a.jpg"), "noise": _noise}))
	var mi := place(m, Transform3D.IDENTITY)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _forest() -> void:
	var kinds: Array[Mesh] = [mesh("fir_a"), mesh("fir_b"), mesh("fir_c")]
	var buckets := [[], [], []]
	var t := Layout.TREES_NEAR
	for i in range(0, t.size(), 5):
		buckets[(i / 5) % 3].append(_tree_xf(t, i))
	for k in 3:
		_multi(kinds[k], buckets[k], true)
	# distant forest in tiles, so off-screen parts are culled
	var tiles := {}
	t = Layout.TREES_FAR
	for i in range(0, t.size(), 5):
		if t[i + 2] > 60.0:
			continue
		var c := Vector2i(floori(t[i] / 90.0), floori(t[i + 2] / 90.0))
		if not tiles.has(c):
			tiles[c] = []
		tiles[c].append(_tree_xf(t, i))
	var far := mesh("fir_far")
	far.surface_set_material(surface_named(far, "fir"), shader_mat("fir_far", {"tex": tex("fir_branch.png")}))
	for c in tiles:
		_multi(far, tiles[c], false)


func _tree_xf(t: Array[float], i: int) -> Transform3D:
	var s := t[i + 3]
	return Transform3D(Basis(Vector3.UP, t[i + 4]).scaled(Vector3(s, s * 1.05, s)), Vector3(t[i], t[i + 1], t[i + 2]))


func _multi(me: Mesh, xfs: Array, shadows: bool, parent: Node = self) -> void:
	if xfs.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = me
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	if shadows:                 # full trees stay out of the reflection pass
		mi.layers = L_ICE
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


func _village() -> void:
	var kinds: Array[Mesh] = [mesh("chalet_a"), mesh("chalet_b"), mesh("chalet_c"), mesh("church")]
	var h := Layout.HOUSES
	for i in range(0, h.size(), 5):
		var pos := Vector3(h[i], h[i + 1], h[i + 2])
		var b := Basis(Vector3.UP, h[i + 3])
		place(kinds[int(h[i + 4])], Transform3D(b, pos))
		if pos.z > -56.0:
			var l := omni(pos + b * Vector3(0, 3.4, 7.2), 15.0, 3.2)
			l.light_volumetric_fog_energy = 1.2
		if int(h[i + 4]) != 3:
			_smoke(pos + b * Vector3(1.7, 9.4, -1.3), i)


func omni(pos: Vector3, reach: float, energy: float, shadow := false, parent: Node = self) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = WARM
	l.omni_range = reach
	l.light_energy = energy
	l.omni_attenuation = 1.3
	l.light_specular = 0.12
	l.shadow_enabled = shadow
	parent.add_child(l)
	return l


func puff_texture() -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.45, Color(1, 1, 1, 0.42))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(0.5, 0.0)
	t.width = 64
	t.height = 64
	return t


func particle_quad(size: float, c: Color, additive := false) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2.ONE * size
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.vertex_color_use_as_albedo = true
	m.albedo_color = c
	m.albedo_texture = puff_texture()
	if additive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	q.material = m
	return q


func _smoke(pos: Vector3, seed_: int) -> void:
	var p := GPUParticles3D.new()
	p.amount = 18
	p.lifetime = 9.0
	p.preprocess = 9.0
	p.layers = 1 | L_ICE
	var m := ParticleProcessMaterial.new()
	m.direction = Vector3(0.25, 1, 0)
	m.spread = 6.0
	m.initial_velocity_min = 0.7
	m.initial_velocity_max = 1.0
	m.gravity = Vector3(0.05, 0.02, 0)
	m.scale_min = 0.6
	m.scale_max = 1.0
	var c := Curve.new()
	c.max_value = 4.0
	c.add_point(Vector2(0, 0.5))
	c.add_point(Vector2(1, 3.6))
	var ct := CurveTexture.new()
	ct.curve = c
	m.scale_curve = ct
	m.color_ramp = fade_ramp(0.15, 0.4)
	p.process_material = m
	p.draw_pass_1 = particle_quad(1.1, Color(0.62, 0.66, 0.80, 0.20))
	p.position = pos
	p.visibility_aabb = AABB(Vector3(-6, -1, -6), Vector3(14, 16, 12))
	p.seed = seed_ + 1
	add_child(p)


func fade_ramp(a: float, b: float) -> GradientTexture1D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(a, Color.WHITE)
	g.add_point(b, Color(1, 1, 1, 0.8))
	var t := GradientTexture1D.new()
	t.gradient = g
	return t


func _snowfall() -> void:
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(16, 5, 20)
	m.direction = Vector3(0.4, -1, 0.1)
	m.spread = 12.0
	m.initial_velocity_min = 0.35
	m.initial_velocity_max = 0.7
	m.gravity = Vector3.ZERO
	m.turbulence_enabled = true
	m.turbulence_noise_strength = 0.35
	m.turbulence_noise_scale = 4.0
	m.turbulence_influence_min = 0.03
	m.turbulence_influence_max = 0.09
	m.scale_min = 0.45
	m.scale_max = 1.0
	m.color_ramp = fade_ramp(0.1, 0.85)
	var p := GPUParticles3D.new()
	p.amount = 2600
	p.lifetime = 11.0
	p.preprocess = 11.0
	p.process_material = m
	var flake := particle_quad(0.030, Color(0.92, 0.95, 1.0, 0.85))
	var fm := flake.material as StandardMaterial3D
	fm.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	fm.distance_fade_min_distance = 1.2
	fm.distance_fade_max_distance = 4.0
	p.draw_pass_1 = flake
	p.position = Vector3(0, 5.5, 10)
	p.layers = L_ICE
	p.visibility_aabb = AABB(Vector3(-22, -9, -26), Vector3(44, 18, 52))
	add_child(p)


func _ice(rink: bool, clearing: Vector4) -> void:
	var pm := PlaneMesh.new()
	pm.size = Vector2(190, 170)
	ice_mat = shader_mat("ice", {"layers": tex("ice_layers.jpg"), "surf": tex("ice_surface.png"), "noise": _noise,
		"snow_n": tex("snow_n.jpg"), "shore": tex("shore.png"), "rink_on": 1.0 if rink else 0.0, "clearing": clearing})
	ice = place(pm, Transform3D(Basis.IDENTITY, Vector3(0, 0, 10)))
	ice.material_override = ice_mat
	ice.layers = L_ICE
	ice.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Mirror camera under the ice. Its picture is upside down on purpose: that keeps the
## camera basis right-handed, and the ice shader flips the lookup instead.
func _reflection() -> void:
	_refl_vp = SubViewport.new()
	_refl_vp.use_hdr_2d = true
	_refl_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_refl_vp.msaa_3d = Viewport.MSAA_DISABLED
	_refl_vp.positional_shadow_atlas_size = 0
	_refl_vp.size = Vector2i(960, 540)
	add_child(_refl_vp)
	_refl_cam = Camera3D.new()
	_refl_cam.cull_mask = 1
	var e := env.duplicate() as Environment
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	e.tonemap_exposure = 1.0
	e.glow_enabled = false
	e.volumetric_fog_enabled = false
	e.adjustment_enabled = false
	_refl_cam.environment = e
	_refl_vp.add_child(_refl_cam)
	ice_mat.set_shader_parameter("refl", _refl_vp.get_texture())


func _process(delta: float) -> void:
	_t += delta
	for i in lanterns.size():      # flames breathe, never blink
		var l := lanterns[i]
		l.light_energy = l.get_meta("e") * (0.94 + 0.05 * sin(_t * 5.1 + i * 2.1) + 0.04 * sin(_t * 11.7 + i * 5.3))
	if _refl_cam and cam:
		sync_reflection()


func sync_reflection() -> void:
	var s := Vector2i(get_viewport().get_visible_rect().size * 0.42)
	if s != _refl_vp.size and s.x > 0:
		_refl_vp.size = s
	var x := cam.global_transform
	var r := func(v: Vector3) -> Vector3: return Vector3(v.x, -v.y, v.z)
	_refl_cam.global_transform = Transform3D(Basis(r.call(x.basis.x), -r.call(x.basis.y), r.call(x.basis.z)), r.call(x.origin))
	_refl_cam.fov = cam.fov
	_refl_cam.near = cam.near
	_refl_cam.far = cam.far
	_refl_cam.h_offset = cam.h_offset


# --- props --------------------------------------------------------------------------------

## A lantern on a post; `yaw` turns the arm. Returns the post node.
func lantern_post(pos: Vector3, yaw: float, shadow := false) -> Node3D:
	var n := Node3D.new()
	n.transform = Transform3D(Basis(Vector3.UP, yaw), pos)
	add_child(n)
	place(mesh_cached("post"), Transform3D.IDENTITY, n)
	hang_lantern(n, Vector3(0.42, 1.30, 0), shadow)
	return n


var _cache := {}
func mesh_cached(model: String) -> Mesh:
	if not _cache.has(model):
		_cache[model] = mesh(model)
	return _cache[model]


func hang_lantern(parent: Node3D, at: Vector3, shadow := false, energy := 2.6, reach := 7.5) -> OmniLight3D:
	var lan := place(mesh_cached("lantern"), Transform3D(Basis.from_scale(Vector3.ONE * 1.25), at), parent)
	lan.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var flame := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.022
	s.height = 0.10
	s.radial_segments = 20
	s.rings = 12
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.albedo_color = Color(1.0, 0.72, 0.36) * 7.0
	s.material = fm
	flame.mesh = s
	flame.position = at + Vector3(0, 0.20, 0)
	parent.add_child(flame)
	var halo := MeshInstance3D.new()
	var q := particle_quad(0.95, Color(1.0, 0.58, 0.24, 0.30), true)
	(q.material as StandardMaterial3D).billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	halo.mesh = q
	halo.position = flame.position
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(halo)
	var l := omni(at + Vector3(0, 0.22, 0), reach, energy, shadow, parent)
	l.light_volumetric_fog_energy = 1.5
	l.set_meta("e", energy)
	lanterns.append(l)
	return l


## Warm bulbs on a sagging cable through the given points.
func string_lights(points: Array[Vector3], sag := 0.35, spacing := 0.42, parent: Node = self) -> void:
	var bulbs: Array[Vector3] = []
	var im := ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_LINES)
	for i in points.size() - 1:
		var a := points[i]
		var b := points[i + 1]
		var n := maxi(2, int(a.distance_to(b) / spacing))
		var prev := a
		for k in range(1, n + 1):
			var t := float(k) / n
			var p := a.lerp(b, t) - Vector3.UP * sag * 4.0 * t * (1.0 - t)
			im.surface_add_vertex(prev)
			im.surface_add_vertex(p)
			prev = p
			if k < n:
				bulbs.append(p)
	im.surface_end()
	place(im, Transform3D.IDENTITY, parent).material_override = plain(Color(0.03, 0.03, 0.04))
	var glass := SphereMesh.new()
	glass.radius = 0.028
	glass.height = 0.07
	glass.radial_segments = 14
	glass.rings = 8
	var gm := StandardMaterial3D.new()
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.albedo_color = Color(1.0, 0.54, 0.19) * 4.6
	glass.material = gm
	var glow := particle_quad(0.34, Color(1.0, 0.56, 0.22, 0.32), true)
	(glow.material as StandardMaterial3D).billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	for me: Mesh in [glass, glow]:
		var xfs := []
		for p in bulbs:
			xfs.append(Transform3D(Basis.IDENTITY, p - Vector3(0, 0.045, 0)))
		_multi(me, xfs, false, parent)


## The dummy renderer inspects overrides after their materials are released.
## Detach these meshes before the scene frees them in headless simulations.
func detach_on_exit(body: MeshInstance3D) -> void:
	if DisplayServer.get_name() == "headless":
		body.tree_exiting.connect(func():
			# Reparenting a skater also exits the tree. Keep its mesh intact.
			var node: Node = body
			while node:
				if node.is_queued_for_deletion():
					body.mesh = null
					return
				node = node.get_parent())


## A snowman in a player's colour. Returns the node; hop() makes it cheer.
func snowman(pos: Vector3, yaw: float, color: Color, scale_ := 1.0, striped := false) -> Node3D:
	var n := Node3D.new()
	n.transform = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * scale_), pos)
	add_child(n)
	var body := place(mesh_cached("snowman"), Transform3D.IDENTITY, n)
	body.name = "Body"
	detach_on_exit(body)
	var me := body.mesh
	var warm := shader_mat("knit", {"color": color.darkened(0.12), "stripes": 1.0 if striped else 0.0})
	var pale := shader_mat("knit", {"color": Color(0.93, 0.91, 0.86)})
	for i in me.get_surface_count():
		match (me as ArrayMesh).surface_get_name(i).get_slice(".", 0):
			"scarf", "hat": body.set_surface_override_material(i, warm)
			"hatband": body.set_surface_override_material(i, pale)
			"snow": body.set_surface_override_material(i, snow_mat(0.75, 0.8, 0.7, true))
	return n


func hop(n: Node3D, height := 0.22, times := 3) -> void:
	var body: Node3D = n.get_node("Body")
	var t := body.create_tween()
	t.tween_interval(randf() * 0.25)
	for i in times:
		var h := height * (1.0 - 0.22 * i)
		t.tween_property(body, "scale", Vector3(1.06, 0.92, 1.06), 0.07)
		t.tween_property(body, "scale", Vector3(0.96, 1.06, 0.96), 0.08)
		t.parallel().tween_property(body, "position:y", h, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		t.parallel().tween_property(body, "rotation:y", randf_range(-0.2, 0.2), 0.16)
		t.tween_property(body, "position:y", 0.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_property(body, "scale", Vector3(1.05, 0.94, 1.05), 0.06)
	t.tween_property(body, "scale", Vector3.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# --- celebration ----------------------------------------------------------------------------

## One firework: a rising spark, then a burst that lights the snow.
func firework(at: Vector3, color: Color, flash := 14.0) -> void:
	var from := Vector3(at.x, minf(6.0, at.y), at.z)
	var spark := MeshInstance3D.new()
	var q := particle_quad(0.9, Color(1.0, 0.72, 0.4), true)
	(q.material as StandardMaterial3D).billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	spark.mesh = q
	spark.position = from
	add_child(spark)
	var t := create_tween()
	t.tween_property(spark, "position", at, 0.95).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_callback(func() -> void:
		spark.queue_free()
		for k in 2:
			var p := GPUParticles3D.new()
			p.amount = 260 if k == 0 else 90
			p.lifetime = 2.3 if k == 0 else 1.5
			p.one_shot = true
			p.explosiveness = 1.0
			p.trail_enabled = k == 0
			p.trail_lifetime = 0.28
			var m := ParticleProcessMaterial.new()
			m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
			m.emission_sphere_radius = 0.2
			m.spread = 180.0
			m.initial_velocity_min = 13.0 if k == 0 else 5.0
			m.initial_velocity_max = 15.5 if k == 0 else 7.0
			m.gravity = Vector3(0, -3.0, 0)
			m.damping_min = 5.0
			m.damping_max = 6.5
			m.scale_min = 0.6
			m.color_ramp = fade_ramp(0.02, 0.5)
			p.process_material = m
			var c := (color if k == 0 else Color(1.0, 0.86, 0.6))
			if k == 0:
				var r := RibbonTrailMesh.new()
				r.size = 0.16
				r.sections = 4
				r.section_length = 0.12
				var rm := StandardMaterial3D.new()
				rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				rm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
				rm.use_particle_trails = true
				rm.vertex_color_use_as_albedo = true
				rm.cull_mode = BaseMaterial3D.CULL_DISABLED
				rm.albedo_color = Color(c.r, c.g, c.b) * 1.7
				r.material = rm
				p.draw_pass_1 = r
			else:
				p.draw_pass_1 = particle_quad(0.7, Color(c.r, c.g, c.b) * 1.2, true)
			p.position = at
			p.visibility_aabb = AABB(Vector3.ONE * -20, Vector3.ONE * 40)
			p.emitting = true
			add_child(p)
			p.finished.connect(p.queue_free)
		var l := omni(at, 75.0, flash)
		l.light_color = color
		l.omni_attenuation = 0.8
		var f := l.create_tween()
		f.tween_property(l, "light_energy", 0.0, 1.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		f.tween_callback(l.queue_free))
