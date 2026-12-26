extends Control
## The text to sing, one paper chip per syllable; the one that sounds is lit.

var words: Array = []
var lens: Array = []
var _t := -1.0
var _size := 96
var _spots: Array[Rect2] = []


func setup(p_words: Array, p_lens: Array, box: Vector2) -> void:
	words = p_words
	lens = p_lens
	size = box
	mouse_filter = MOUSE_FILTER_IGNORE
	var f := UI.font()
	_size = 100
	while _size > 44:
		var w := -_size * 0.24
		for s in words:
			w += f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, _size).x + _size * 0.84
		if w <= box.x:
			break
		_size -= 2
	var x := 0.0
	for s in words:
		var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, _size).x + _size * 0.6
		_spots.append(Rect2(x, (box.y - _size * 1.5) / 2.0, w, _size * 1.5))
		x += w + _size * 0.24
	var off := (box.x - x + _size * 0.24) / 2.0
	for i in _spots.size():
		_spots[i].position.x += off


func run() -> void:
	_t = 0.0


func _process(d: float) -> void:
	if _t >= 0.0:
		_t += d
		queue_redraw()


func _draw() -> void:
	var from := 0.0
	# the clip starts with a breath of echo, as it is backwards
	var t := _t - 0.25
	for i in words.size():
		var on: bool = _t >= 0.0 and t >= from and t < from + lens[i]
		from += lens[i]
		var r := _spots[i]
		if on:
			r = r.grow(_size * 0.08)
			r.position.y -= _size * 0.12
		draw_style_box(UI.box(UI.HONEY if on else UI.SNOW, int(_size * 0.36)), r)
		draw_string(UI.font(), r.position + Vector2(0, r.size.y / 2.0 + _size * 0.33), words[i], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, _size, UI.INK)
