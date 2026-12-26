class_name UI
## Shared look for every TV screen. Signatures are a contract: games build on
## them, so change the insides freely but keep names and parameters.
##
## Design space is 1920x1080. Text a viewer must read is 32 px or larger.
## Typical 2D game screen:
##   add_child(UI.backdrop())
##   var stage := UI.stage(self)            # fixed 1920x1080, centred
##   var l := UI.fit_label(text, Vector2(1500, 260), 96)   # shrinks until it fits
##   var bar := UI.countdown(900); bar.start(40); bar.expired.connect(...)
##   var who := UI.roster(players, 1800); who.set_done(pid)

const NIGHT := Color("#14213a")   # background
const PINE := Color("#1f4a4a")
const SNOW := Color("#f7f3ea")    # main text on dark, card fill
const INK := Color("#1d2433")     # text on cards
const EMBER := Color("#f0663f")   # primary accent
const HONEY := Color("#f6bd4b")   # points, highlights
const WOOD := Color("#4b2f27")    # chalet timber
const GLOW := Color("#ffc66b")    # lit window
const MIST := Color("#5c6478")    # secondary text on cards

const SIZE := Vector2(1920, 1080)

static var _fonts := {}
static var _theme: Theme


static func font(display := true, weight := 600) -> Font:
	var key := "%s-%d" % [display, weight]
	if not _fonts.has(key):
		var f := FontVariation.new()
		f.base_font = load("res://assets/fonts/Fredoka.ttf" if display else "res://assets/fonts/Nunito.ttf")
		f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
		_fonts[key] = f
	return _fonts[key]


static func label(text: String, size: int, color := SNOW, display := true) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font(display))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if color.get_luminance() > 0.52:  # light text always lies on a picture
		l.add_theme_color_override("font_shadow_color", Color(0.02, 0.04, 0.12, 0.5))
		l.add_theme_constant_override("shadow_offset_x", 0)
		l.add_theme_constant_override("shadow_offset_y", maxi(2, size / 22))
		l.add_theme_constant_override("shadow_outline_size", maxi(4, size / 6))
	return l


## Centred label of exactly `box`, wrapped, in the largest size from max_size
## down to min_size that fits. Use it for anything a player typed.
static func fit_label(text: String, box: Vector2, max_size: int, color := SNOW, min_size := 32, display := true) -> Label:
	var l := label("", max_size, color, display)
	# Wrap before the text goes in: a node outside the tree keeps its first
	# minimum size, which would be the width of the unwrapped line.
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.custom_minimum_size = box
	l.size = box
	set_fit(l, text, max_size, min_size)
	return l


## Change the text of a fit_label and pick its size again.
static func set_fit(l: Label, text: String, max_size: int, min_size := 32) -> void:
	var box := l.custom_minimum_size
	var f := l.get_theme_font("font")
	var s := max_size
	while s > min_size and not _fits(f, text, s, box):
		s -= 2
	l.text = text
	l.add_theme_font_size_override("font_size", s)
	l.max_lines_visible = maxi(1, int(box.y / f.get_height(s)))
	l.size = box


static func _fits(f: Font, text: String, s: int, box: Vector2) -> bool:
	for w in text.split(" "):
		if f.get_string_size(w, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x > box.x - 2.0:
			return false
	return f.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, box.x, s).y <= box.y


## Text color that stays readable on `c`.
static func on(c: Color) -> Color:
	return INK if c.get_luminance() > 0.52 else SNOW


static func card(fill := SNOW, radius := 28, pad := 28) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(fill, radius, pad))
	return p


## A sheet of paper in a timber frame with snow on top: the big cards of the games.
static func board(radius := 34) -> PanelContainer:
	var p := card(SNOW, radius, 0)
	framed(p, radius)
	return p


## Puts the timber frame around any sheet-like control.
static func framed(sheet: Control, radius := 34, snow := true) -> void:
	var f: Control = load("res://scenes/kit/frame.gd").new()
	f.radius = float(radius)
	f.snow = snow
	sheet.add_child(f)


## The stylebox behind card(), for custom drawing.
static func box(fill := SNOW, radius := 28, pad := 0, shadow := true) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(pad)
	s.anti_aliasing_size = 1.5
	if shadow:
		s.shadow_color = Color(0.02, 0.04, 0.1, 0.32)
		s.shadow_size = 18
		s.shadow_offset = Vector2(0, 8)
	return s


## Full-screen animated backdrop. Add it first, behind everything.
static func backdrop(tint := NIGHT) -> Control:
	var r := ColorRect.new()
	r.color = tint
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = load("res://scenes/kit/winter.gdshader")
	m.set_shader_parameter("tint", tint)
	r.material = m
	r.resized.connect(func(): m.set_shader_parameter("res", r.size))
	return r


## A 1920x1080 area centred in the window, for absolute layouts. The parent may
## be a plain Node; a wider or taller TV just shows more backdrop around it.
static func stage(parent: Node) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.set_anchors_preset(Control.PRESET_CENTER)
	c.offset_left = -SIZE.x / 2.0
	c.offset_top = -SIZE.y / 2.0
	c.offset_right = SIZE.x / 2.0
	c.offset_bottom = SIZE.y / 2.0
	parent.add_child(c)
	return c


## Avatar + name chip in the player's color.
static func player_chip(pid: String, size := 32) -> Control:
	var fill := Room.color_of(pid).darkened(0.12)
	var c := PanelContainer.new()
	var s := box(fill, 999, 0)
	s.shadow_size = 8
	s.shadow_offset = Vector2(0, 4)
	s.content_margin_left = size * 0.2
	s.content_margin_right = size * 0.65
	s.content_margin_top = size * 0.16
	s.content_margin_bottom = size * 0.16
	c.add_theme_stylebox_override("panel", s)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", int(size * 0.35))
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var a := avatar(pid, size * 1.45)
	a.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(a)
	h.add_child(label(Room.name_of(pid), size, on(fill)))
	c.add_child(h)
	return c


## Round avatar in the player's color. Has `crown` (bool) and refresh().
static func avatar(pid: String, diameter: float) -> Control:
	var a: Control = load("res://scenes/kit/avatar.gd").new()
	a.setup(pid, diameter)
	return a


## Tiles that light up as players answer: set_done(pid), refresh(), tiles[pid].
static func roster(pids: Array, width := 1800.0) -> Control:
	var r: Control = load("res://scenes/kit/roster.gd").new()
	r.setup(pids, width)
	return r


## Time bar with seconds: start(sec), stop(), signal expired.
static func countdown(width := 900.0) -> Control:
	var c: Control = load("res://scenes/kit/countdown.gd").new()
	c.custom_minimum_size = Vector2(width, 52)
	c.size = c.custom_minimum_size
	return c


## Cheers travel as emoji and fly as snowmen.
const CHEER_FACES := {"😂": "r_lachen", "👏": "r_klatschen", "😱": "r_schock", "🔥": "r_feuer", "❤️": "r_herz", "🧀": "r_chaes"}
static var _faces := {}


## The picture for an avatar id such as "kuh"; null if there is none.
static func face(id: String) -> Texture2D:
	if not _faces.has(id):
		var path := "res://assets/faces/%s.png" % id
		_faces[id] = load(path) if id.is_valid_identifier() and ResourceLoader.exists(path) else null
	return _faces[id]


## Emoji or face centred on `at` inside a _draw() call.
static func draw_emoji(ci: CanvasItem, emoji: String, at: Vector2, size: float, tint := Color.WHITE) -> void:
	var pic := face(emoji)
	if pic:
		var d := size * 1.6
		ci.draw_texture_rect(pic, Rect2(at - Vector2.ONE * d / 2.0, Vector2.ONE * d), false, tint)
		return
	var f := font()
	var s := int(size)
	var w := f.get_string_size(emoji, HORIZONTAL_ALIGNMENT_LEFT, -1, s)
	ci.draw_string(f, at + Vector2(-w.x / 2.0, size * 0.36), emoji, HORIZONTAL_ALIGNMENT_LEFT, -1, s, tint)


## Entrance: scale and fade in. Call after the node is in the tree.
static func pop_in(node: Control, delay := 0.0) -> Tween:
	node.modulate.a = 0.0
	node.scale = Vector2.ONE * 0.85
	var t := node.create_tween().set_parallel()
	t.tween_callback(func(): node.pivot_offset = node.size / 2.0).set_delay(delay)
	t.tween_property(node, "modulate:a", 1.0, 0.2).set_delay(delay)
	t.tween_property(node, "scale", Vector2.ONE, 0.45).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return t


## Exit: fade and shrink a little, then free.
static func pop_out(node: Control, delay := 0.0) -> Tween:
	node.pivot_offset = node.size / 2.0
	var t := node.create_tween().set_parallel()
	t.tween_property(node, "modulate:a", 0.0, 0.2).set_delay(delay)
	t.tween_property(node, "scale", Vector2.ONE * 0.94, 0.2).set_delay(delay).set_ease(Tween.EASE_IN)
	t.chain().tween_callback(node.queue_free)
	return t


## Quick "got it" bounce.
static func bump(node: Control, amount := 1.1) -> Tween:
	node.pivot_offset = node.size / 2.0
	var t := node.create_tween()
	t.tween_property(node, "scale", Vector2.ONE * amount, 0.1).set_ease(Tween.EASE_OUT)
	t.tween_property(node, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return t


## "+2" floating up from `at` (in parent's coordinates).
static func fly_points(parent: Node, at: Vector2, text: String, size := 64, color := HONEY) -> void:
	var l := label(text, size, color)
	l.add_theme_constant_override("outline_size", int(size * 0.28))
	l.add_theme_color_override("font_outline_color", INK)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.size = Vector2(400, size * 1.3)
	l.position = at - l.size / 2.0
	l.z_index = 20
	parent.add_child(l)
	pop_in(l)
	var t := l.create_tween()
	t.tween_property(l, "position:y", l.position.y - 46, 1.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(l, "self_modulate:a", 0.0, 0.4)
	t.tween_callback(l.queue_free)


## Count a number label up. fmt gets the number, e.g. "+%d".
static func count_up(l: Label, from: int, to: int, sec := 0.8, fmt := "%d", delay := 0.0) -> Tween:
	l.text = fmt % from
	var t := l.create_tween()
	t.tween_method(func(v: float): l.text = fmt % roundi(v), float(from), float(to), sec).set_delay(delay).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	return t


## Paper confetti falling over the whole screen, then gone.
static func confetti(parent: Node, amount := 130) -> void:
	for c in [EMBER, HONEY, SNOW, Color("#46b37a"), Color("#3f8de8")]:
		var p := CPUParticles2D.new()
		p.position = Vector2(SIZE.x / 2.0, -40)
		p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		p.emission_rect_extents = Vector2(SIZE.x / 2.0, 20)
		p.amount = amount / 5
		p.lifetime = 4.5
		p.one_shot = true
		p.explosiveness = 0.55
		p.direction = Vector2.DOWN
		p.spread = 35.0
		p.initial_velocity_min = 120.0
		p.initial_velocity_max = 380.0
		p.gravity = Vector2(0, 130)
		p.angular_velocity_min = -260.0
		p.angular_velocity_max = 260.0
		p.angle_max = 360.0
		p.scale_amount_min = 10.0
		p.scale_amount_max = 20.0
		p.color = c
		p.z_index = 50
		p.finished.connect(p.queue_free)
		parent.add_child(p)
		p.emitting = true


## Default theme so plain Controls match; main.gd sets it on the window.
static func theme() -> Theme:
	if _theme == null:
		_theme = Theme.new()
		_theme.default_font = font(false, 700)
		_theme.default_font_size = 32
		_theme.set_color("font_color", "Label", SNOW)
	return _theme
