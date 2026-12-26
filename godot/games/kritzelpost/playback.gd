extends Control
## Plays one letter on the TV. A sentence fills the screen, then it moves up to
## the right while the drawing appears on the left stroke by stroke. After a
## pause to laugh comes what the next person saw in it, and that sentence becomes
## the order for the next drawing. At the end: first and last side by side.

const Paper := preload("res://games/kritzelpost/paper.gd")
const SIDE := 780.0
const PAPER_AT := Vector2(110, 170)
const COL_X := 960.0
const COL_W := 850.0
const UPPER_Y := 170.0
const LOWER_Y := 580.0

var _now := {}  # the entry on screen, collects the laughs
var _paper: Control
var _upper: Control
var _lower: Control


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	size = UI.SIZE


func pause(sec: float) -> Signal:
	var t := create_tween()
	t.tween_interval(sec)
	return t.finished


func play(letter: Dictionary) -> void:
	var entries: Array = letter.entries
	await _opening(entries[0])
	for i in range(1, entries.size()):
		if entries[i].kind == "draw":
			await _drawing(entries[i])
		else:
			await _description(entries[i])
	await _finale(entries)


func laugh(pid: String) -> void:
	if not _now.is_empty() and _now.by != pid:
		_now.laughs[pid] = true
	var l := UI.label("😂", randi_range(60, 88))
	l.position = Vector2(randf_range(120, 1720), 1000)
	l.z_index = 40
	add_child(l)
	var t := l.create_tween().set_parallel()
	t.tween_property(l, "position", l.position + Vector2(randf_range(-90, 90), -randf_range(260, 460)), 1.7).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	t.tween_property(l, "modulate:a", 0.0, 0.6).set_delay(1.1)
	t.chain().tween_callback(l.queue_free)
	Sfx.play("pop", -10.0, randf_range(1.1, 1.5))


func _reading_time(text: String) -> float:
	return 1.4 + text.length() * 0.045


func _opening(e: Dictionary) -> void:
	_now = e
	Sfx.play("reveal")
	var s := _slip(e, Locale.t("schreibt:") if e.by != "" else "", Vector2(1500, 520), 118)
	s.position = Vector2(210, 260)
	add_child(s)
	UI.pop_in(s)
	_upper = s
	await pause(_reading_time(e.text) + 0.8)


func _drawing(e: Dictionary) -> void:
	# the sentence moves up and becomes the order
	var order := _lower if _lower else _upper
	if _lower and _upper:
		UI.pop_out(_upper)
	if _paper:
		_paper.pivot_offset = _paper.size / 2.0
		var t := _paper.create_tween().set_parallel()
		t.tween_property(_paper, "position:x", -SIDE - 200.0, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		t.tween_property(_paper, "rotation_degrees", -12.0, 0.5)
		t.chain().tween_callback(_paper.queue_free)
	_lower = null
	order.fold(Vector2(COL_W, 370), Vector2(COL_X, UPPER_Y))
	_upper = order
	Sfx.play("whoosh", -6.0)
	await pause(0.6)
	_now = e
	_paper = Paper.new()
	_paper.setup(e.strokes, SIDE, false)
	UI.framed(_paper, 26)
	_paper.position = PAPER_AT
	add_child(_paper)
	UI.pop_in(_paper)
	var tag := Slip.credit(e.by, Locale.t("zeichnet"))
	tag.position = Vector2(30, SIDE - 34)
	_paper.add_child(tag)
	await pause(0.5)
	_paper.play()
	await _paper.drawn
	await pause(2.0)  # room to laugh


func _description(e: Dictionary) -> void:
	var wait_ := Slip.credit(e.by, Locale.t("sieht darin …"), 46)
	wait_.position = Vector2(COL_X + 20, LOWER_Y + 40)
	add_child(wait_)
	UI.pop_in(wait_)
	Sfx.play("pop", -4.0)
	await pause(1.5)
	wait_.queue_free()
	_now = e
	_lower = _slip(e, Locale.t("sieht:"), Vector2(COL_W, 370), 78)
	_lower.position = Vector2(COL_X, LOWER_Y)
	add_child(_lower)
	UI.pop_in(_lower)
	Sfx.play("reveal")
	await pause(_reading_time(e.text) + 1.6)


func _finale(entries: Array) -> void:
	_paper = null
	for c in get_children():
		if c is Control and not (c is Label):
			UI.pop_out(c)
	await pause(0.35)
	Sfx.play("whoosh")
	var first: Dictionary = entries[0]
	var last: Dictionary = entries[-1]
	_banner(Locale.t("Aus diesem Satz …"), Vector2(110, 92))
	var a := _slip(first, "", Vector2(790, 330), 66)
	a.position = Vector2(110, 224)
	add_child(a)
	UI.pop_in(a)
	var drawings := entries.filter(func(e): return e.kind == "draw")
	var side := 400.0
	for i in drawings.size():
		var p := Paper.new()
		p.setup(drawings[i].strokes, side)
		UI.framed(p, 26, false)
		var step := 0.0 if drawings.size() == 1 else 440.0
		p.position = Vector2(960.0 - side / 2.0 + (i - (drawings.size() - 1) / 2.0) * step, 616)
		if last.kind == "draw" and i == drawings.size() - 1:
			break  # shown big on the right
		add_child(p)
		UI.pop_in(p, 0.5 + i * 0.25)
	await pause(1.5)
	Sfx.play("correct")
	_banner(Locale.t("… wurde das!"), Vector2(1020, 92))
	if last.kind == "text":
		var b := _slip(last, "", Vector2(790, 330), 66, UI.HONEY)
		b.position = Vector2(1020, 224)
		add_child(b)
		UI.pop_in(b)
	else:
		var p := Paper.new()
		p.setup(last.strokes, 720)
		UI.framed(p, 26)
		p.position = Vector2(1055, 210)
		add_child(p)
		UI.pop_in(p)
	await pause(5.0)


func _banner(text: String, at: Vector2) -> void:
	var l := UI.fit_label(text, Vector2(790, 76), 56, UI.HONEY)
	l.position = at
	add_child(l)
	UI.pop_in(l)


func _slip(e: Dictionary, verb: String, box: Vector2, font: int, fill := UI.SNOW) -> Control:
	var s := Slip.new()
	s.setup(e, verb, box, font, fill)
	return s


## A sentence with its author; can fold itself into a smaller box.
class Slip extends Control:
	var _text := ""
	var _card: PanelContainer
	var _label: Label
	var _chip: Control

	func setup(e: Dictionary, verb: String, box: Vector2, font: int, fill: Color) -> void:
		mouse_filter = MOUSE_FILTER_IGNORE
		_text = Locale.t("«%s»") % e.text
		_card = UI.card(fill, 36, 0)
		UI.framed(_card, 36)
		add_child(_card)
		_build(box, font)
		if e.by != "" and not Room.p(e.by).is_empty():
			_chip = credit(e.by, verb, 38)
			_chip.position = Vector2(28, -38)
			add_child(_chip)

	func _build(box: Vector2, font: int) -> void:
		size = box
		_card.size = box
		if _label:
			_label.queue_free()
		_label = UI.fit_label(_text, box - Vector2(80, 84), font, UI.INK, 36)
		_label.position = Vector2(40, 48)
		add_child(_label)

	func fold(box: Vector2, to: Vector2) -> void:
		pivot_offset = Vector2.ZERO
		var from := size
		var t := create_tween().set_parallel()
		t.tween_property(self, "position", to, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		if from != box:
			_build(box, 78)
			scale = from / box
			t.tween_property(self, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)

	## "Grosi zeichnet" as a chip.
	static func credit(pid: String, verb: String, font := 38) -> Control:
		var chip := UI.player_chip(pid, font)
		var row := chip.get_child(0)
		var name_: Label = row.get_child(row.get_child_count() - 1)
		name_.text += " " + verb
		return chip
