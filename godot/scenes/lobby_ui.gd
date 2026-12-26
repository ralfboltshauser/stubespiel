extends Control
## The menu on the TV: a live lake at dusk with one snowman per player, the join
## card on the left and the games as a shelf of covers below.
## Kept free of game logic: main.gd drives it.

signal pick(id: String)
signal sound_pressed
signal language_requested(code: String)

const Updates := preload("res://core/updates.gd")
var _available := ""
var _update: Button

const World := preload("res://scenes/lobby_world.gd")
const JOIN := Rect2(64, 192, 420, 520)
const CARD := Vector2(262, 90)
const GAP := 9.0
const PER_ROW := 7
## Title strip of each cover, a shade darker than its picture.
const TINT := {
	"gratwanderung": Color("#343d87"), "samichlaus": Color("#22503b"), "murmeli": Color("#396528"),
	"schneeballschlacht": Color("#354f85"), "schollenkampf": Color("#24537a"), "spaltpilz": Color("#79265b"),
	"tschutte": Color("#284899"), "wackelfloss": Color("#13635d"),
	"wer_isch_s": Color("#7c1f35"), "herdentrieb": Color("#1c4f8f"), "kritzelpost": Color("#b04d10"), "eisstock": Color("#1d6fb0"),
	"eisfischen": Color("#0c6163"), "hoeher_tiefer": Color("#1a6a45"), "bluff": Color("#4b2590"),
	"schwindler": Color("#232d6b"), "schlitteln": Color("#1f6d8c"), "skispringen": Color("#2b3f86"), "chilbi": Color("#9c3029"), "schoggi": Color("#8a5a0c"), "rueckwaerts": Color("#8c2650"),
}

var world: World = null
var _top: Control  # 1920x1080 at the upper edge
var _low: Control  # 1920x1080 at the lower edge
var _qr: QRCodeRect
var _code: Label
var _url: Label
var _status: PanelContainer
var _status_label: Label
var _lead: Label
var _language: OptionButton
var _sound: Button
var _games: Control
var _toast: PanelContainer
var _toast_label: Label
var _plates := {}  # pid -> Plate
var _shown_games := ""
var _played := {}
var _peek := ""
var _staged := {}  # child -> was visible, while the scoreboard borrows the lake


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if DisplayServer.get_name() != "headless" or "--world" in OS.get_cmdline_user_args():
		world = World.new()
		add_child(world)
	add_child(_shade(Vector2(0, 0), Vector2(0, 1), [0.0, 0.52, 1.0], [Color(0.03, 0.06, 0.16, 0.42), Color(0.03, 0.06, 0.16, 0.0), Color(0.03, 0.05, 0.13, 0.92)]))
	add_child(_shade(Vector2(0, 0), Vector2(1, 0), [0.0, 0.42], [Color(0.03, 0.06, 0.16, 0.5), Color(0.03, 0.06, 0.16, 0.0)]))
	_top = _edge_stage(0.0)
	_low = _edge_stage(1.0)
	_build_join()
	_build_corner()
	_build_shelf()
	_build_toast()
	_check_release()
	Net.status_changed.connect(func(_t): _refresh_join())
	Room.player_changed.connect(func(_p): _refresh_players())
	Room.player_joined.connect(func(_p): _refresh_players())
	Room.player_left.connect(func(_p): _refresh_players())
	Room.reaction.connect(func(pid, _e): if world and visible: world.hop(pid))
	_refresh_join()
	_refresh_players()


## Update the menu in place so the lake and everyone's seats stay put.
func refresh_language() -> void:
	_language.get_popup().hide()
	_language.select(Locale.LANGUAGES.keys().find(Locale.code))
	_sound.queue_redraw()
	_toast.visible = false
	_lead.visible = true
	_refresh_join()
	_refresh_lead()
	_refresh_games()


## Leaves only the lake, as the stage for the scoreboard.
func stage(on: bool) -> void:
	if on:
		for c in get_children():
			if c is CanvasItem and c != world and not _staged.has(c):
				_staged[c] = c.visible
				c.visible = false
		return
	if world:
		world.end_podium()
	for c in _staged:
		if is_instance_valid(c):
			c.visible = _staged[c]
	_staged = {}


## Which games have been played and who won them.
func set_played(p: Dictionary) -> void:
	_played = p.duplicate()
	peek("")
	_refresh_players()


## The chef's finger is on this game: lift its cover and say what it is.
func peek(id: String) -> void:
	if id == _peek:
		return
	_peek = id
	for c in _cards():
		c.lit = c.info.id == id
	if id != "":
		Sfx.play("tick", -4.0)
	_refresh_lead()


## Runs a light over the covers, slower and slower, and stops on `id`.
func spin(id: String) -> void:
	peek("")
	var on := _cards().filter(func(c): return c.ready_to_play)
	var end := on.find_custom(func(c): return c.info.id == id)
	if end < 0:
		return
	_language.get_popup().hide()
	_language.disabled = true
	_lead.text = Locale.t("Das Los entscheidet …")
	var steps := end + on.size() * ceili(14.0 / on.size())
	for i in steps + 1:
		for c in on:
			if is_instance_valid(c):
				c.lit = c == on[i % on.size()]
		Sfx.play("tick", 0.0, 0.9 + 0.5 * i / steps)
		await get_tree().create_timer(0.055 + 0.32 * pow(float(i) / steps, 4.0)).timeout
	UI.set_fit(_lead, "%s · %s" % [Games.info(id).title, Games.info(id).desc], 46)
	Sfx.play("correct")
	await get_tree().create_timer(1.6).timeout
	for c in on:
		if is_instance_valid(c):
			c.lit = false
	_language.disabled = false
	_refresh_lead()


func toast(text: String) -> void:
	_toast_label.text = text
	_toast.visible = true
	_lead.visible = false  # same place
	_toast.reset_size()
	_toast.position = Vector2(960 - _toast.size.x / 2, 140)
	UI.pop_in(_toast)
	Sfx.play("wrong", -6.0)
	await get_tree().create_timer(3.5).timeout
	if _toast_label.text == text:
		_toast.visible = false
		_lead.visible = true


func _process(_d: float) -> void:
	if world == null or not visible:
		return
	for pid in _plates:
		var plate: Plate = _plates[pid]
		var at := world.place_of(pid)
		plate.position = Vector2(clampf(at.x - plate.size.x / 2.0, 500.0, size.x - plate.size.x - 16.0), at.y + (8.0 if not plate.tight else (10.0 if world.in_front(pid) else -16.0)))
	if _plates.size() > 8:
		for front in [true, false]:
			_untangle(_plates.keys().filter(func(p): return world.in_front(p) == front))


## With nine or ten people, long names push their neighbours aside.
func _untangle(pids: Array) -> void:
	pids.sort_custom(func(a, b): return _plates[a].position.x < _plates[b].position.x)
	var x := 500.0
	for p in pids:
		_plates[p].position.x = maxf(x, _plates[p].position.x)
		x = _plates[p].position.x + _plates[p].size.x + 10.0
	x = size.x - 16.0
	pids.reverse()
	for p in pids:
		_plates[p].position.x = minf(x - _plates[p].size.x, _plates[p].position.x)
		x = _plates[p].position.x - 10.0


func _edge_stage(edge: float) -> Control:
	var c := Control.new()
	c.mouse_filter = MOUSE_FILTER_IGNORE
	c.anchor_left = 0.5
	c.anchor_right = 0.5
	c.anchor_top = edge
	c.anchor_bottom = edge
	c.offset_left = -UI.SIZE.x / 2.0
	c.offset_right = UI.SIZE.x / 2.0
	c.offset_top = -UI.SIZE.y * edge
	c.offset_bottom = UI.SIZE.y * (1.0 - edge)
	add_child(c)
	return c


func _shade(from: Vector2, to: Vector2, at: Array, colors: Array) -> TextureRect:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(at)
	g.colors = PackedColorArray(colors)
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill_from = from
	t.fill_to = to
	t.width = 256
	t.height = 256
	var r := TextureRect.new()
	r.texture = t
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = MOUSE_FILTER_IGNORE
	return r


## Text straight on the picture needs a soft shadow around it.
static func _lift(l: Label, amount := 8) -> Label:
	l.add_theme_color_override("font_shadow_color", Color(0.02, 0.05, 0.14, 0.3))
	l.add_theme_constant_override("shadow_outline_size", amount)
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 4)
	return l


func _put(parent: Control, c: Control, at: Vector2) -> Control:
	c.position = at
	parent.add_child(c)
	return c


func _build_join() -> void:
	var name_ := _lift(UI.label("Stubespiel", 116), 10)
	name_.add_theme_font_override("font", UI.font(true, 700))
	_put(_top, name_, Vector2(58, 28))
	var card := UI.card(UI.SNOW, 40, 0)
	card.size = JOIN.size
	_put(_top, card, JOIN.position)
	_qr = QRCodeRect.new()
	_qr.mode = QRCodeRect.QRCode.Mode.BYTE  # the default mode only holds digits: a link comes out empty
	_qr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_qr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_qr.quiet_zone_size = 1  # the card around it is the rest of the quiet zone
	_qr.light_module_color = UI.SNOW
	_qr.dark_module_color = UI.INK
	_qr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_qr.size = Vector2(384, 384)
	_put(_top, _qr, JOIN.position + Vector2(18, 16))
	_code = UI.fit_label("", Vector2(400, 76), 74, Color("#c8431f"))
	_put(_top, _code, JOIN.position + Vector2(10, 394))
	_url = UI.fit_label("", Vector2(400, 42), 32, UI.MIST, 26, false)
	_put(_top, _url, JOIN.position + Vector2(10, 464))


func _build_corner() -> void:
	_sound = Button.new()
	_sound.focus_mode = Control.FOCUS_NONE
	_sound.size = Vector2(190, 60)
	_language = OptionButton.new()
	_language.size = Vector2(240, 60)
	_language.add_theme_font_override("font", UI.font())
	_language.add_theme_font_size_override("font_size", 32)
	_language.add_theme_constant_override("arrow_margin", 18)
	var popup := _language.get_popup()
	popup.add_theme_font_override("font", UI.font())
	popup.add_theme_font_size_override("font_size", 32)
	popup.add_theme_constant_override("v_separation", 16)
	popup.add_theme_stylebox_override("panel", UI.box(UI.NIGHT, 24, 16))
	popup.add_theme_stylebox_override("hover", UI.box(UI.PINE, 12, 0, false))
	for native_name in Locale.LANGUAGES.values():
		_language.add_item(native_name)
	_language.select(Locale.LANGUAGES.keys().find(Locale.code))
	_language.item_selected.connect(func(i): language_requested.emit(Locale.LANGUAGES.keys()[i]))
	_language.visibility_changed.connect(func(): if not _language.is_visible_in_tree(): popup.hide())
	_language.draw.connect(func(): UI.draw_emoji(_language, "🌐", Vector2(36, 30), 32))
	for s in ["normal", "hover", "pressed"]:
		var fill := Color(0.05, 0.09, 0.2, 0.5 if s == "normal" else 0.75)
		_sound.add_theme_stylebox_override(s, UI.box(fill, 30, 0, false))
		var pill := UI.box(fill, 30, 0, false)
		pill.content_margin_left = 62
		_language.add_theme_stylebox_override(s, pill)
	_put(_top, _language, Vector2(1406, 44))
	_sound.pressed.connect(sound_pressed.emit)
	_sound.draw.connect(func():
		UI.draw_emoji(_sound, "🔊" if Sfx.levels.music + Sfx.levels.fx > 0 else "🔇", Vector2(38, 30), 32)
		_sound.draw_string(UI.font(), Vector2(66, 41), Locale.t("Ton"), HORIZONTAL_ALIGNMENT_LEFT, -1, 32, UI.SNOW))
	Sfx.levels_changed.connect(_sound.queue_redraw)
	_put(_top, _sound, Vector2(1666, 44))
	# only says something while phones cannot join
	_status = UI.card(Color(0.05, 0.09, 0.2, 0.72), 30, 0)
	_status_label = UI.label("", 32, UI.HONEY, false)
	_status.add_child(_status_label)
	var sb := _status.get_theme_stylebox("panel") as StyleBoxFlat
	sb.content_margin_left = 26
	sb.content_margin_right = 26
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	_top.add_child(_status)


func _build_shelf() -> void:
	_lead = _lift(UI.fit_label("", Vector2(1100, 114), 46))
	_put(_top, _lead, Vector2(588, 135))
	_games = Control.new()
	_games.mouse_filter = MOUSE_FILTER_IGNORE
	_put(_low, _games, Vector2(0, 778))


func _build_toast() -> void:
	_toast = UI.card(UI.HONEY, 40, 0)
	var sb := _toast.get_theme_stylebox("panel") as StyleBoxFlat
	sb.content_margin_left = 32
	sb.content_margin_right = 32
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	_toast_label = UI.label("", 38, UI.INK)
	_toast.add_child(_toast_label)
	_toast.visible = false
	_toast.z_index = 60
	_top.add_child(_toast)


func _refresh_join() -> void:
	var offline := Net.code == ""
	_code.text = "– – – –" if offline else " ".join(Net.code.split(""))
	UI.set_fit(_url, "" if offline else Net.join_url().get_slice("://", 1).get_slice("/", 0), 32, 26)
	if not offline:
		_qr.data = Net.join_url().to_utf8_buffer()
		_qr.update()  # the widget skips its redraw for bytes
	_qr.modulate.a = 1.0 if Net.online else 0.18
	if offline:
		_status_label.text = Locale.t("Ohne Internet")
	elif "nicht erreichbar" in Net.status:
		_status_label.text = Locale.t("Verbindung klappt noch nicht, neuer Versuch …")
	else:
		_status_label.text = Locale.t("Verbindung wird aufgebaut …")
	_refresh_update()
	_status.visible = not Net.online
	_status.reset_size()
	_status.position = Vector2(_language.position.x - 20 - _status.size.x, 44)


func _refresh_players() -> void:
	var top := 0
	for pid in Room.order:
		top = maxi(top, Room.p(pid).score)
	if world:
		world.seat(Room.order, visible)
	for pid in _plates.keys():
		if not Room.players.has(pid):
			UI.pop_out(_plates[pid])
			_plates.erase(pid)
	for i in Room.order.size():
		var pid: String = Room.order[i]
		if not _plates.has(pid):
			var plate := Plate.new()
			plate.pid = pid
			add_child(plate)
			if not _staged.is_empty():
				_staged[plate] = true
				plate.visible = false
			move_child(plate, _top.get_index())
			_plates[pid] = plate
			if visible:
				Sfx.play("join", -4.0, 1.0 + randf_range(-0.03, 0.06))
				UI.pop_in(plate, 0.55)
			if world == null:
				plate.position = Vector2(560 + (i % 4) * 330, 420 + (i / 4) * 160)
		_plates[pid].refresh(top, Room.order.size() > 4)
	_refresh_lead()
	_refresh_games()


func _refresh_lead() -> void:
	var on := Room.online()
	if _peek != "":
		var g := Games.info(_peek)
		UI.set_fit(_lead, "%s · %s" % [g.title, g.desc], 46)
	elif on.is_empty():
		UI.set_fit(_lead, Locale.t("Scanne den Code mit der Handy-Kamera"), 46)
	else:
		UI.set_fit(_lead, Locale.t("%s wählt am Handy das Spiel") % Room.name_of(on[0]), 46)


func _cards() -> Array:
	return _games.get_children().filter(func(c): return not c.is_queued_for_deletion())


func _refresh_games() -> void:
	var n := Room.count_online()
	var now := "%s %d %s" % [Locale.code, n, _played]
	if now == _shown_games:
		return
	var first := _shown_games == ""
	_shown_games = now
	for c in _games.get_children():
		c.queue_free()
	var list := Games.available()
	for i in list.size():
		var card := GameCard.new()
		card.info = list[i]
		card.tint = TINT.get(list[i].id, UI.NIGHT)
		card.ready_to_play = n == 0 or n >= int(list[i].min)
		card.won = _played.get(list[i].id, [])
		card.size = CARD
		var row := i / PER_ROW
		var n_row := mini(PER_ROW, list.size() - row * PER_ROW)
		card.position = Vector2((UI.SIZE.x - n_row * CARD.x - (n_row - 1) * GAP) / 2.0 + (i % PER_ROW) * (CARD.x + GAP), row * (CARD.y + GAP))
		card.pressed.connect(func(): pick.emit(list[i].id))
		_games.add_child(card)
		if list[i].id == _peek:
			card.lit = true
		if first:
			UI.pop_in(card, 0.25 + i * 0.035)


## Cover, title and, while too few people are here, how many it takes.
class GameCard extends Button:
	const GERMAN_BREAKS := {
		"schneeballschlacht": "Schneeball-\nschlacht", "schollenkampf": "Schollen-\nkampf",
		"gratwanderung": "Grat-\nwanderung", "tschutte": "Schnee-\ntschutte",
		"rueckwaerts": "Rückwärts-\nJodler", "murmeli": "Murmeli-\nAlarm",
	}
	const PIC := 62.0  # width of the picture on the left
	var info := {}
	var tint := Color.BLACK
	var ready_to_play := true
	var won := []  # winners of the last time
	var lit := false:
		set(v):
			if lit == v:
				return
			lit = v
			z_index = 2 if v else 0
			pivot_offset = Vector2(size.x / 2.0, size.y * 0.6)
			queue_redraw()
			if _move:
				_move.kill()
			_move = create_tween()
			_move.tween_property(self, "scale", Vector2.ONE * (1.08 if v else 1.0), 0.16 if v else 0.22).set_trans(Tween.TRANS_BACK if v else Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var _move: Tween
	var _front: Control

	func _ready() -> void:
		focus_mode = Control.FOCUS_NONE
		for s in ["normal", "hover", "pressed"]:
			add_theme_stylebox_override(s, StyleBoxEmpty.new())
		var pic := TextureRect.new()
		pic.texture = load("res://assets/covers/%s.jpg" % info.id)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.size = size
		pic.mouse_filter = MOUSE_FILTER_IGNORE
		pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		var m := ShaderMaterial.new()
		m.shader = load("res://scenes/kit/cover.gdshader")
		m.set_shader_parameter("res", size)
		m.set_shader_parameter("tint", tint)
		m.set_shader_parameter("off", 0.0 if ready_to_play else 1.0)
		pic.material = m
		add_child(pic)
		var caption: String = GERMAN_BREAKS.get(info.id, info.title) if Locale.code == "de" else info.title
		var title := UI.fit_label(caption, Vector2(size.x - PIC - 7, size.y), 38, UI.SNOW if ready_to_play else Color("#c4cee2"), 32)
		title.add_theme_constant_override("line_spacing", -6)
		title.position = Vector2(PIC, 0)
		add_child(title)
		_front = Control.new()
		_front.size = size
		_front.mouse_filter = MOUSE_FILTER_IGNORE
		_front.draw.connect(_draw_front)
		add_child(_front)

	func _draw() -> void:
		var s := UI.box(Color(0, 0, 0, 0.5), 28)
		s.shadow_color = Color(UI.HONEY, 0.55) if lit else Color(0.01, 0.03, 0.09, 0.5)
		s.shadow_size = 34 if lit else 20
		s.shadow_offset = Vector2(0, 0 if lit else 8)
		draw_style_box(s, Rect2(Vector2.ZERO, size).grow(-1))

	func _draw_front() -> void:
		if lit:
			var ring := UI.box(Color(0, 0, 0, 0), 31, 0, false)
			ring.border_color = UI.HONEY
			ring.set_border_width_all(6)
			_front.draw_style_box(ring, Rect2(Vector2.ZERO, size).grow(3))
		# Keep the title readable even when two or more people share the win.
		if not ready_to_play:
			_front.draw_style_box(UI.box(Color(0.04, 0.08, 0.18, 0.94), 18, 0, false), Rect2(5, 40, 57, 44))
			_front.draw_string(UI.font(), Vector2(5, 73), "%d+" % info.min, HORIZONTAL_ALIGNMENT_CENTER, 57, 32, UI.SNOW)
		elif not won.is_empty():
			var at := Vector2(34, 58)
			if won.size() == 1 and not Room.p(won[0]).is_empty():
				_front.draw_circle(at, 25, UI.SNOW, true, -1.0, true)
				_front.draw_circle(at, 21, Room.color_of(won[0]), true, -1.0, true)
				UI.draw_emoji(_front, Room.p(won[0]).avatar, at, 30)
				at += Vector2(9, -28)
			UI.draw_emoji(_front, "👑", at, 32)


## Avatar, name and points at the feet of a snowman, titles of the evening below.
class Plate extends Control:
	var pid := ""
	var _avatar: Control
	var _name: Label
	var _score := 0
	var _online := true
	var tight := false  # two rows of names: no room for the titles

	func _ready() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE
		_avatar = UI.avatar(pid, 68)
		_avatar.position = Vector2(-4, -4)
		add_child(_avatar)
		_name = UI.label("", 34)
		_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_name.position = Vector2(74, 0)
		add_child(_name)

	func refresh(top: int, p_tight: bool) -> void:
		tight = p_tight
		var pl := Room.p(pid)
		_online = pl.online
		_score = pl.score
		_avatar.refresh()
		_avatar.crown = _score > 0 and _score == top
		_name.text = pl.name if _online else "%s …" % pl.name
		_name.add_theme_color_override("font_color", UI.on(_fill()))
		var crowd := Room.order.size() > 8
		var font_size := 32 if crowd else 34
		_name.add_theme_font_size_override("font_size", font_size)
		_name.size = Vector2(minf(UI.font().get_string_size(_name.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + 4.0, 166.0 if crowd else (200.0 if tight else 250.0)), 60)
		size = Vector2(74 + _name.size.x + (22.0 if _score == 0 else _chip() + 18.0), 60)
		self_modulate.a = 1.0 if _online else 0.6
		_avatar.modulate.a = 1.0 if _online else 0.5
		queue_redraw()

	func _fill() -> Color:
		return Room.color_of(pid).darkened(0.1)

	func _chip() -> float:
		return maxf(46.0, UI.font().get_string_size(str(_score), HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x + 24.0)

	func _draw() -> void:
		draw_style_box(UI.box(_fill(), 30), Rect2(Vector2.ZERO, size))
		if _score > 0:
			var w := _chip()
			draw_style_box(UI.box(UI.SNOW, 23, 0, false), Rect2(size.x - w - 7, 7, w, 46))
			draw_string(UI.font(), Vector2(size.x - w - 7, 41), str(_score), HORIZONTAL_ALIGNMENT_CENTER, w, 32, UI.INK)
		var b: Array = Room.p(pid).get("badges", [])
		var n := 0 if tight else mini(b.size(), 5)
		for i in n:
			UI.draw_emoji(self, b[-1 - i].emoji, Vector2(size.x / 2.0 + (i - (n - 1) / 2.0) * 40.0, 82), 32)


## Check once per launch, without delaying QR joins or taking over the screen.
func _check_release() -> void:
	if "--no-net" in OS.get_cmdline_user_args() or OS.has_feature("editor"):
		return
	var request := HTTPRequest.new()
	request.timeout = 6
	request.body_size_limit = 262144
	add_child(request)
	request.request_completed.connect(func(result, status, _headers, body):
		request.queue_free()
		if result != HTTPRequest.RESULT_SUCCESS or status != 200:
			return
		var response := JSON.new()
		if response.parse(body.get_string_from_utf8()) != OK:
			return
		_available = Updates.available(ProjectSettings.get_setting("application/config/version"), response.data)
		_refresh_update())
	if request.request(Updates.API, ["Accept: application/vnd.github+json", "User-Agent: Stubespiel"]) != OK:
		request.queue_free()


func _refresh_update() -> void:
	if _available.is_empty():
		return
	if not _update:
		_update = Button.new()
		_update.add_theme_font_override("font", UI.font())
		_update.add_theme_font_size_override("font_size", 32)
		_update.add_theme_color_override("font_color", UI.HONEY)
		_update.flat = true
		_update.pressed.connect(func(): OS.shell_open(Updates.RELEASE + _available))
		_top.add_child(_update)
	_update.text = Locale.t("Update %s ansehen ↗") % _available
	_update.reset_size()
	_update.position = Vector2(_language.position.x - 24 - _update.size.x, 46)
	_update.visible = Net.online
