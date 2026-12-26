extends CanvasLayer
## TV overlay for Eisfischen: clock, a name plate per hole, and big shouts over a player.

const Base := preload("res://games/eisstock/hud.gd")
const Howto := preload("res://games/eisfischen/howto.gd")

var root: Control
var plates := {}          # pid -> {node, pts}
var _clock: Label
var _clock_card: Control
var _title: Control
var _shouts := {}
var _tight := false        # 5 to 10 players stand in two rows, their shouts too


var _rush_card: Control
var _news: Control
var _news_rank := 0
var _news_age := 99.0
var _tags := {}            # fish id -> Label card
var _how: Control
var _table: CanvasLayer
var _reels := {}           # pid -> Reel


func _ready() -> void:
	layer = 5
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)


func title(text: String, line: String) -> void:
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var l := UI.label(text, 160)
	l.add_theme_color_override("font_shadow_color", Color(0.02, 0.05, 0.12, 0.6))
	l.add_theme_constant_override("shadow_offset_y", 6)
	l.add_theme_constant_override("shadow_outline_size", 28)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	var g := Base.glass(0.62, 24, 20)
	g.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	g.add_child(UI.label(line, 44))
	v.add_child(g)
	root.add_child(v)
	v.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE)
	v.grow_horizontal = Control.GROW_DIRECTION_BOTH
	v.position.y = 90
	_title = v
	UI.pop_in(v, 0.3)


func clear_title() -> void:
	if _title:
		var t := _title.create_tween()
		t.tween_property(_title, "modulate:a", 0.0, 0.3)
		t.tween_callback(_title.queue_free)
		_title = null


func build(pids: Array[String]) -> void:
	_clock_card = Base.glass(0.66, 26, 16)
	_clock = UI.label("0:00", 64)
	_clock.custom_minimum_size.x = 170
	_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_clock_card.add_child(_clock)
	root.add_child(_clock_card)
	_clock_card.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE)
	_clock_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_clock_card.position.y = 34
	UI.pop_in(_clock_card)
	for pid in pids:
		add_plate(pid, pids.size())


func add_plate(pid: String, n: int) -> void:
	_tight = n > 4
	var c := UI.card(Room.color_of(pid).darkened(0.08), 99, 8)
	(c.get_theme_stylebox("panel") as StyleBoxFlat).shadow_size = 6
	(c.get_theme_stylebox("panel") as StyleBoxFlat).content_margin_left = 20
	(c.get_theme_stylebox("panel") as StyleBoxFlat).content_margin_right = 12
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	c.add_child(h)
	var crown := UI.label("👑", 32)
	crown.hide()
	h.add_child(crown)
	var nm := UI.label(Room.name_of(pid), 32)
	if _tight:
		nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		nm.custom_minimum_size.x = minf(170.0 if n > 6 else 230.0, nm.get_theme_font("font").get_string_size(nm.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x + 4.0)
	h.add_child(nm)
	var pc := UI.card(UI.SNOW, 99, 2)
	(pc.get_theme_stylebox("panel") as StyleBoxFlat).shadow_size = 0
	var pts := UI.label("0", 32, UI.INK)
	pts.custom_minimum_size.x = 46
	pts.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pc.add_child(pts)
	h.add_child(pc)
	root.add_child(c)
	c.modulate.a = 0.0
	c.create_tween().tween_property(c, "modulate:a", 1.0, 0.4)
	plates[pid] = {"node": c, "pts": pts, "crown": crown}


func clock(sec: float) -> void:
	var s := maxi(0, ceili(sec))
	var t := "%d:%02d" % [s / 60, s % 60]
	if _clock.text != t:
		_clock.text = t
		if s <= 10:
			_clock.add_theme_color_override("font_color", UI.HONEY)
			_clock.pivot_offset = _clock.size / 2.0
			var tw := _clock.create_tween()
			tw.tween_property(_clock, "scale", Vector2.ONE * 1.2, 0.08)
			tw.tween_property(_clock, "scale", Vector2.ONE, 0.3)


## The last stretch: a tag under the clock that stays.
func rush() -> void:
	var c := UI.card(UI.HONEY, 24, 14)
	c.add_child(UI.label(Locale.t("🔥 Finale: alles doppelt"), 38, UI.INK))
	root.add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE)
	c.position.y = _clock_card.position.y + _clock_card.size.y + 12.0
	UI.pop_in(c)
	_rush_card = c


func place(pid: String, at: Vector2, above: Vector2, back := false) -> void:
	if not plates.has(pid):
		return
	var c: Control = plates[pid].node
	if _reels.has(pid):
		_reels[pid].position = Vector2(clampf(at.x - 105.0, 12.0, root.size.x - 222.0), at.y - 44.0)
	c.position = Vector2(clampf(at.x - c.size.x * 0.5, 12.0, root.size.x - c.size.x - 12.0), at.y)
	if _shouts.has(pid) and is_instance_valid(_shouts[pid]):
		var s: Control = _shouts[pid]
		var half := s.size.x * 0.5
		s.position = Vector2(clampf(above.x - half, 16.0, root.size.x - s.size.x - 16.0), maxf(20.0, above.y - s.size.y - (128.0 if back else 0.0)))


func points(pid: String, n: int) -> void:
	if not plates.has(pid):
		return
	var l: Label = plates[pid].pts
	l.text = str(n)
	l.pivot_offset = l.size / 2.0
	var t := l.create_tween()
	t.tween_property(l, "scale", Vector2.ONE * 1.6, 0.1)
	t.tween_property(l, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func drop_plate(pid: String) -> void:
	hush(pid)
	reel(pid, -1.0)
	if plates.has(pid):
		plates[pid].node.queue_free()
		plates.erase(pid)


## Who leads wears the crown (and gets the seal).
func lead(pid: String) -> void:
	for q in plates:
		plates[q].crown.visible = q == pid


## One line at the bottom. A less important one never pushes away a more important one.
func news(text: String, rank := 1, sec := 3.2) -> void:
	if is_instance_valid(_news):
		if rank < _news_rank or (rank == _news_rank and rank == 0 and _news_age < 1.7):
			return
		_news.queue_free()
	_news_rank = rank
	_news_age = 0.0
	var c := UI.card(UI.SNOW, 24, 16)
	var sb := c.get_theme_stylebox("panel") as StyleBoxFlat
	sb.border_color = UI.HONEY if rank > 0 else Color("#7fb4d6")
	sb.set_border_width_all(6)
	var font_size := 46 if text.length() < 62 else 38
	if UI.font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > 1780:
		c.add_child(UI.fit_label(text, Vector2(1780, 100), font_size, UI.INK))
	else:
		c.add_child(UI.label(text, font_size, UI.INK))
	_news = c
	root.add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE)
	c.grow_horizontal = Control.GROW_DIRECTION_BOTH
	c.position.y = root.size.y - c.size.y - 22.0
	c.z_index = 4
	UI.pop_in(c)
	var t := c.create_tween()
	t.tween_interval(sec)
	t.tween_property(c, "modulate:a", 0.0, 0.3)
	t.tween_callback(c.queue_free)


func _process(d: float) -> void:
	_news_age += d


## A number swims along with every shadow: what it is worth right now.
func tags(list: Array) -> void:
	var seen := {}
	for f: Dictionary in list:
		seen[f.id] = true
		var c: Control = _tags.get(f.id)
		if c == null:
			c = UI.card(Color("#ffc93d") if f.pts >= 8 else (UI.SNOW if f.pts >= 4 else Color("#b9d3e2")), 99, 2)
			var sb := c.get_theme_stylebox("panel") as StyleBoxFlat
			sb.shadow_size = 0
			sb.content_margin_left = 13
			sb.content_margin_right = 13
			var l := UI.label("", 32 if f.pts < 8 else 42, UI.INK)
			l.name = "N"
			c.add_child(l)
			c.z_index = -1
			root.add_child(c)
			_tags[f.id] = c
		var l2: Label = c.get_node("N")
		if l2.text != str(f.show):
			l2.text = str(f.show)
		c.modulate.a = f.vis
		c.position = f.at - c.size / 2.0
	for id in _tags.keys():
		if not seen.has(id):
			_tags[id].queue_free()
			_tags.erase(id)


func explain(i: int) -> void:
	if i < 0:
		if _how:
			_how.queue_free()
			_how = null
		return
	if _how == null:
		_how = CenterContainer.new()
		_how.set_anchors_preset(Control.PRESET_FULL_RECT)
		root.add_child(_how)
		_how.add_child(Howto.new())
	_how.get_child(0).show_step(i)


## Standings between the rounds.
func table(rows: Array) -> void:
	if _table:
		_table.queue_free()
		_table = null
	if not rows.is_empty():
		_table = Base.new()
		_table.layer = 6
		add_child(_table)
		_table.podium(rows)


## How far the fight has got; won < 0 takes the bar away.
func reel(pid: String, won: float, strain := 0.0) -> void:
	var b: Reel = _reels.get(pid)
	if won < 0.0:
		if b:
			b.queue_free()
			_reels.erase(pid)
		return
	if b == null:
		b = Reel.new()
		b.size = Vector2(210, 34)
		root.add_child(b)
		_reels[pid] = b
	b.won = won
	b.strain = strain
	b.queue_redraw()


class Reel extends Control:
	var won := 0.0
	var strain := 0.0

	func _draw() -> void:
		draw_style_box(UI.box(UI.NIGHT, 17, 0, false), Rect2(Vector2.ZERO, size))
		if won > 0.04:
			draw_style_box(UI.box(Color("#46b37a").lerp(Color("#e8553f"), strain), 12, 0, false), Rect2(5, 5, maxf(24.0, (size.x - 10) * won), size.y - 10))


## A pill over a player's snowman. loud = the bite alarm, pulsing.
func shout(pid: String, text: String, sub := "", loud := false, sec := 1.6, stop := false) -> void:
	hush(pid)
	var col := Room.color_of(pid)
	var c := UI.card(UI.SNOW if not loud else (Color("#d8432e") if stop else UI.HONEY), 24, 14 if not loud or _tight else 20)
	var sb := c.get_theme_stylebox("panel") as StyleBoxFlat
	sb.border_color = col
	sb.set_border_width_all(8 if loud else 5)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -4)
	c.add_child(v)
	var l := UI.label(text, (60 if _tight else 76) if loud else (34 if _tight else 38), UI.SNOW if stop else UI.INK)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	if sub != "":
		var s := UI.label(sub, 32, UI.INK if loud else col.darkened(0.25))
		s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(s)
	root.add_child(c)
	c.z_index = 2 if loud else 1
	_shouts[pid] = c
	c.pivot_offset = c.get_combined_minimum_size() * Vector2(0.5, 1.0)
	c.scale = Vector2.ONE * 0.5
	var t := c.create_tween()
	t.tween_property(c, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if loud:
		t.set_loops()
		t.tween_property(c, "scale", Vector2.ONE * 1.13, 0.14)
		t.tween_property(c, "scale", Vector2.ONE, 0.14)
	else:
		t.tween_interval(sec)
		t.tween_property(c, "modulate:a", 0.0, 0.25)
		t.tween_callback(c.queue_free)


func hush(pid: String) -> void:
	if _shouts.has(pid) and is_instance_valid(_shouts[pid]):
		_shouts[pid].queue_free()
	_shouts.erase(pid)


func clear_play() -> void:
	tags([])
	for pid in plates:
		hush(pid)
		plates[pid].node.hide()
	_clock_card.hide()
	if _rush_card:
		_rush_card.hide()


func podium(rows: Array) -> void:
	var b := Base.new()
	add_child(b)
	b.layer = 6
	b.podium(rows)
