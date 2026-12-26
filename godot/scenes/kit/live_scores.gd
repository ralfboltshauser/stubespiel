extends Control
## The running score at the top of a party game: avatar and points, best first.
## Follows game.points by itself, so games only have to add points at the right
## moment. Right-aligned: position is the top right corner.

const CHIP := Vector2(124, 60)
const SMALL := Vector2(96, 60)  # nine or ten players

var game: Game
var from_first_point := false  # stay hidden while everybody has 0

var _chips := {}  # pid -> Chip
var _seen := {}


func _process(_dt: float) -> void:
	if from_first_point:
		visible = game.points.values().any(func(n): return n > 0)
	var now := {}
	for pid in game.players:
		now[pid] = int(game.points.get(pid, 0))
	if now == _seen:
		return
	var before := _seen
	_seen = now
	for pid in _chips.keys():
		if not now.has(pid):
			_chips[pid].queue_free()
			_chips.erase(pid)
	var order := ranked(game.players, now)
	var chip := SMALL if order.size() > 8 else CHIP
	for i in order.size():
		var pid: String = order[i]
		var to := Vector2((i - order.size()) * chip.x, 0)
		if not _chips.has(pid):
			_chips[pid] = Chip.new()
			_chips[pid].pid = pid
			_chips[pid].size = chip
			_chips[pid].position = to
			add_child(_chips[pid])
		var c: Chip = _chips[pid]
		c.set_points(before.get(pid, 0), now[pid], now[pid] > 0 and now[pid] == now[order[0]])
		create_tween().tween_property(c, "position", to, 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT).set_delay(0.5)


## Most points first; equal ones keep their seat order.
static func ranked(pids: Array, points: Dictionary) -> Array:
	var out := pids.duplicate()
	out.sort_custom(func(a, b):
		var pa: int = points.get(a, 0)
		var pb: int = points.get(b, 0)
		return pa > pb if pa != pb else pids.find(a) < pids.find(b))
	return out


class Chip extends Control:
	var pid := ""
	var _avatar: Control
	var _label: Label

	func _ready() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE
		pivot_offset = size / 2.0
		var small := size.x < CHIP.x
		_avatar = UI.avatar(pid, 44 if small else 54)
		_avatar.position = Vector2(0, 10 if small else 5)
		add_child(_avatar)
		_label = UI.label("0", 32 if small else 38)
		_label.position = Vector2(49, 10) if small else Vector2(62, 6)
		add_child(_label)

	func set_points(from: int, to: int, leads: bool) -> void:
		_avatar.crown = leads
		if from == to:
			_label.text = str(to)
			return
		UI.count_up(_label, from, to, 0.5)
		UI.bump(self, 1.2)
