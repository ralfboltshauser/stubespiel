extends Control
## The sound as a row of bars with a light that runs through it.

var env: Array = []
var sec := 1.0
var tint := UI.HONEY
var _t := -1.0


func setup(p_env: Array, p_sec: float, box: Vector2) -> void:
	env = p_env
	sec = maxf(0.1, p_sec)
	size = box
	mouse_filter = MOUSE_FILTER_IGNORE


func run() -> void:
	_t = 0.0


func _process(d: float) -> void:
	if _t >= 0.0:
		_t += d
		queue_redraw()


func _draw() -> void:
	if env.is_empty():
		return
	var step := size.x / env.size()
	var at := _t / sec * env.size()
	for i in env.size():
		var near := clampf(1.0 - absf(i - at) / 3.0, 0.0, 1.0) if _t >= 0.0 and at < env.size() + 3 else 0.0
		var h: float = maxf(0.05, env[i]) * size.y * (0.82 + 0.18 * near)
		var c := Color(UI.SNOW, 0.55).lerp(tint, 1.0 if i < at else 0.0).lerp(Color.WHITE, near * 0.7)
		draw_style_box(UI.box(c, int(step * 0.32), 0, false), Rect2(i * step + step * 0.18, (size.y - h) / 2.0, step * 0.64, h))


## 80 bars from the recording itself.
static func bars(pcm: PackedByteArray) -> Array:
	var out := []
	var n := pcm.size() / 2
	var top := 1.0
	for i in 80:
		var a := n * i / 80
		var b := n * (i + 1) / 80
		var sum := 0.0
		var k := 0
		for j in range(a, b, 23):
			sum += absf(pcm.decode_s16(j * 2))
			k += 1
		out.append(sum / maxf(1.0, k))
		top = maxf(top, out[-1])
	return out.map(func(v): return v / top)
