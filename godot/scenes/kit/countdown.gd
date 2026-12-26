extends Control
## Calm time bar. start(sec), then await `expired` or call stop().
## Ticks softly and turns warm in the last five seconds.

signal expired

var total := 1.0
var left := 0.0
var running := false
var _label: Label
var _last := 0


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


func _ready() -> void:
	_label = UI.label("", 38)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_label)
	modulate.a = 0.0


func start(sec: float) -> void:
	total = sec
	left = sec
	_last = ceili(sec)
	running = true
	create_tween().tween_property(self, "modulate:a", 1.0, 0.3)


func stop() -> void:
	running = false
	create_tween().tween_property(self, "modulate:a", 0.0, 0.25)


func _process(dt: float) -> void:
	if not running:
		return
	left = maxf(0.0, left - dt)
	var s := ceili(left)
	_label.text = str(s)
	if s != _last:
		_last = s
		if s <= 5 and s > 0:
			Sfx.play("count", -6.0)
	queue_redraw()
	if left <= 0.0:
		stop()
		expired.emit()


func _draw() -> void:
	var h := 16.0
	var r := Rect2(0, (size.y - h) / 2.0, size.x - 84.0, h)
	_pill(r, Color(UI.SNOW, 0.18))
	var k := left / total
	if k > 0.0:
		r.size.x = maxf(h, r.size.x * k)
		_pill(r, UI.HONEY.lerp(UI.EMBER, clampf((6.0 - left) / 3.0, 0.0, 1.0)))


func _pill(r: Rect2, c: Color) -> void:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(int(r.size.y / 2.0))
	draw_style_box(s, r)
