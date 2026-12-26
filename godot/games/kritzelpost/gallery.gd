extends Control
## The best moments side by side for the vote: a drawing with the sentence it
## was made from, or the sentence somebody read into it.

const Paper := preload("res://games/kritzelpost/paper.gd")
const Strip := preload("res://games/bluff/cards.gd").Strip

var _cards: Array = []


func setup(picks: Array) -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	size = UI.SIZE
	var n := picks.size()
	var cols := n if n <= 3 else ceili(n / 2.0)
	var rows := 1 if n <= 3 else 2
	var gap := Vector2(28, 44)
	var box := Vector2(582, 390)
	for i in n:
		var row := i / cols
		var in_row := mini(cols, n - row * cols)
		var c := Card.new()
		c.setup(picks[i], i + 1, box)
		c.position = Vector2(960.0 + ((i % cols) - in_row / 2.0) * (box.x + gap.x) + gap.x / 2.0, (132.0 if rows == 2 else 330.0) + row * (box.y + gap.y))
		add_child(c)
		_cards.append(c)
		c.modulate.a = 0.0


func _ready() -> void:
	for i in _cards.size():
		UI.pop_in(_cards[i], 0.2 + i * 0.15)


func add_vote(i: int, pid: String) -> void:
	_cards[i].add_vote(pid)


func crown(winners: Array) -> void:
	for i in _cards.size():
		var c: Card = _cards[i]
		if i in winners:
			c.win()
		else:
			c.create_tween().tween_property(c, "modulate", Color(0.5, 0.52, 0.66), 0.4)


class Card extends Control:
	var _style: StyleBoxFlat
	var _votes := 0

	func setup(m: Dictionary, number: int, box: Vector2) -> void:
		mouse_filter = MOUSE_FILTER_IGNORE
		size = box
		var c := UI.board(32)
		_style = c.get_theme_stylebox("panel")
		c.size = box
		add_child(c)
		var drew: bool = m.entry.kind == "draw"
		var p := Paper.new()
		p.setup(m.entry.strokes if drew else m.before.strokes, 280)
		p.position = Vector2(18, 54)
		add_child(p)
		var text := UI.fit_label(Locale.t("«%s»") % (m.before.text if drew else m.entry.text), Vector2(252, 270), 46, UI.INK, 32)
		text.position = Vector2(314, 58)
		add_child(text)
		var no := Number.new()
		no.number = number
		no.position = Vector2(34, 22)
		add_child(no)
		var chip := UI.player_chip(m.entry.by, 32)
		var row := chip.get_child(0)
		var name_: Label = row.get_child(row.get_child_count() - 1)
		name_.text += " " + (Locale.t("zeichnet") if drew else Locale.t("schreibt"))
		add_child(chip)
		chip.position = Vector2(84, -8)

	func add_vote(pid: String) -> void:
		var a := UI.avatar(pid, 66)
		a.position = Vector2(size.x - 84.0 - _votes * 60.0, size.y - 46.0)
		_votes += 1
		add_child(a)
		UI.pop_in(a)

	func win() -> void:
		z_index = 5
		_style.bg_color = UI.HONEY
		_style.shadow_color = Color(1.0, 0.75, 0.4, 0.55)
		_style.shadow_offset = Vector2.ZERO
		_style.shadow_size = 34
		pivot_offset = size / 2.0
		create_tween().tween_property(self, "scale", Vector2.ONE * 1.07, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


class Number extends Control:
	var number := 1

	func _draw() -> void:
		draw_circle(Vector2.ZERO, 36, UI.EMBER.darkened(0.12), true, -1.0, true)
		var f := UI.font()
		var s := str(number)
		var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 46).x
		draw_string(f, Vector2(-w / 2.0, 16), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 46, UI.SNOW)
