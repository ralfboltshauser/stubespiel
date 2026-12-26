extends Control
## The answer cards on the TV: two columns up to six cards, three from seven on,
## four from ten on.
## Voters land on a card, then it shows who invented it (or that it is true).

const TOP := 266.0
const BOTTOM := 954.0
const GREEN := Color("#46b37a")

var cards: Array = []
var _strip: Strip


func setup(options: Array, seated: Array) -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	size = UI.SIZE
	var n := options.size()
	var cols := 2 if n <= 6 else (3 if n <= 9 else 4)
	var rows := ceili(n / float(cols))
	var gap := 26.0
	var w := (1760.0 - (cols - 1) * gap) / cols
	var h := minf(230.0, (BOTTOM - TOP - (rows - 1) * gap) / rows)
	for i in n:
		var row := i / cols
		var in_row := mini(cols, n - row * cols)
		var c := Card.new()
		c.option = options[i]
		c.size = Vector2(w, h)
		c.position = Vector2(960.0 + ((i % cols) - in_row / 2.0) * (w + gap) + gap / 2.0, TOP + row * (h + gap))
		add_child(c)
		cards.append(c)
		c.modulate.a = 0.0
	_strip = Strip.new()
	_strip.pids = seated
	_strip.position = Vector2(960, 1012)
	add_child(_strip)


func _ready() -> void:
	for i in cards.size():
		UI.pop_in(cards[i], 0.25 + i * 0.12)


func set_done(pid: String) -> void:
	_strip.set_done(pid)


func refresh() -> void:
	_strip.refresh()


func start_reveal() -> void:
	create_tween().tween_property(_strip, "modulate:a", 0.0, 0.3)
	focus(-1)


## Light up one card; -1 puts all of them back.
func focus(i: int) -> void:
	for k in cards.size():
		var c: Card = cards[k]
		c.z_index = 5 if k == i else 0
		var t := c.create_tween().set_parallel()
		t.tween_property(c, "modulate", Color.WHITE if i < 0 or k == i or c.open else Color(0.42, 0.44, 0.60), 0.3)
		c.pivot_offset = c.size / 2.0
		t.tween_property(c, "scale", Vector2.ONE * (1.07 if k == i else 1.0), 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func add_vote(i: int, pid: String) -> void:
	var c: Card = cards[i]
	var a := UI.avatar(pid, 68)
	c.compact()
	c.voters.append(a)
	c.add_child(a)
	var n := c.voters.size()
	var step := minf(76.0, (c.size.x - 88.0) / maxf(1.0, n - 1.0))
	for k in n:
		var to := Vector2(c.size.x / 2.0 + (k - (n - 1) / 2.0) * step - 34.0, c.size.y - 78.0)
		if k == n - 1:
			c.voters[k].position = to
			UI.pop_in(a)
		else:
			c.voters[k].create_tween().tween_property(c.voters[k], "position", to, 0.2)


func unmask(i: int) -> void:
	cards[i].unmask()


func points(i: int, n: int) -> void:
	var c: Card = cards[i]
	UI.fly_points(self, c.position + Vector2(c.size.x - 64, c.size.y - 40), "+%d" % n, 72)


class Card extends Control:
	var option := {}
	var open := false
	var voters: Array = []
	var _style: StyleBoxFlat
	var _label: Label

	func _ready() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE
		var c := UI.board(34)
		_style = c.get_theme_stylebox("panel")
		c.size = size
		add_child(c)
		_label = UI.fit_label(option.text, Vector2(size.x - 60, size.y - 28), 60, UI.INK, 32)
		_label.position = Vector2(30, 14)
		add_child(_label)

	## Make room for the tag above and the voters below the text.
	func compact() -> void:
		if _label.custom_minimum_size.y > size.y - 90:
			_label.custom_minimum_size.y = size.y - 104
			UI.set_fit(_label, option.text, 60, 32)
			_label.create_tween().tween_property(_label, "position:y", 24.0, 0.2).from(30.0)

	func unmask() -> void:
		open = true
		compact()
		var text := Locale.t("Vom Haus erfunden")
		if option.real:
			text = Locale.t("Die Wahrheit!")
			_style.bg_color = GREEN.lightened(0.25)
		else:
			_style.bg_color = Color("#f4c9bd")
			if not option.pids.is_empty():
				var names := ", ".join(option.pids.map(func(p): return Room.name_of(p)))
				text = Locale.t("Bluff von %s") % names
				if UI.font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x > size.x - 60.0:
					text = names
		var fill := GREEN.darkened(0.42) if option.real else (Room.color_of(option.pids[0]).darkened(0.12) if not option.pids.is_empty() else UI.MIST)
		var tag := UI.card(fill, 999, 0)
		var w := minf(size.x - 20.0, UI.font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 38).x + 60.0)
		var l := UI.fit_label(text, Vector2(w - 24.0, 58), 38, UI.on(fill), 32)
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
		tag.add_child(l)
		tag.size = Vector2(w, 58)
		tag.position = Vector2((size.x - w) / 2.0, -36)
		tag.z_index = 3  # over the card above, also while that one is lifted
		add_child(tag)
		UI.pop_in(tag)


## Small avatars that light up once their player has chosen.
class Strip extends Control:
	var pids: Array = []
	var done := {}

	func set_done(pid: String) -> void:
		done[pid] = true
		queue_redraw()

	func refresh() -> void:
		queue_redraw()

	func _draw() -> void:
		for i in pids.size():
			var pid: String = pids[i]
			var at := Vector2((i - (pids.size() - 1) / 2.0) * 104.0, 0)
			var lit := done.has(pid)
			var dim := 1.0 if lit else (0.55 if Room.p(pid).get("online", false) else 0.2)
			draw_circle(at, 42, Color(UI.SNOW, dim if lit else 0.25), true, -1.0, true)
			draw_circle(at, 37, Color(Room.color_of(pid), 1.0) if lit else UI.NIGHT.lightened(0.12), true, -1.0, true)
			UI.draw_emoji(self, str(Room.p(pid).get("avatar", "🙂")), at, 44, Color(1, 1, 1, dim))
			if lit:
				draw_circle(at + Vector2(30, 26), 17, UI.SNOW, true, -1.0, true)
				draw_polyline([at + Vector2(22, 26), at + Vector2(28, 32), at + Vector2(38, 19)], Color("#2c7a52"), 5.0, true)
