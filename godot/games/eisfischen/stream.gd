extends RefCounted
## The fish on their way under the ice. Everybody fishes from the same stream: a lane runs
## through all holes of a row, and whoever pulls first has the fish.
## Per fish: id, kind, lane, x, z, dir, v, vis, hurry (it was startled), phase.

const Pond := preload("res://games/eisfischen/pond.gd")
const EDGE := 3.4              # fish start this far outside the last hole
const MOST := 18

## What comes in a round: groups of [kind, seconds after the group starts]. Every bag is used up
## before it is shuffled again, so all rounds bring about the same.
const BAGS := [
	[[["egli", 0.0]], [["egli", 0.0], ["egli", 1.6]], [["forelle", 0.0]], [["egli", 0.0], ["forelle", 2.4]], [["forelle", 0.0]]],
	[[["egli", 0.0], ["hecht", 2.6]], [["forelle", 0.0]], [["egli", 0.0], ["egli", 1.4], ["hecht", 3.6]], [["schaf", 0.0]], [["egli", 0.0], ["forelle", 2.0]], [["hecht", 0.0]]],
	[[["egli", 0.0], ["hecht", 2.4]], [["forelle", 0.0], ["egli", 1.2]], [["schaf", 0.0], ["egli", 1.5]], [["egli", 0.0], ["forelle", 1.8], ["hecht", 3.8]], [["hecht", 0.0]], [["egli", 0.0], ["forelle", 1.6]]],
]

var fish := []
var lanes := []                # arrays of hole centres, sorted by x
var level := 0
var _next := []                # per lane: seconds to the next group
var _dir := []
var _bag := []
var _due := []                 # {lane, kind, dir, t}
var _id := 0


func setup(holes: Array, p_level: int) -> void:
	level = p_level
	lanes = [holes] if holes.size() < 5 else [holes.filter(func(p): return p.z > 0.0), holes.filter(func(p): return p.z <= 0.0)]
	fish.clear()
	_due.clear()
	_bag.clear()
	_next = lanes.map(func(_l): return randf_range(0.0, 0.6))
	_dir = lanes.map(func(_l): return [-1.0, 1.0].pick_random())


func lane_of(p: Vector3) -> int:
	return 0 if lanes.size() == 1 or p.z > 0.0 else 1


func z_at(lane: int, x: float) -> float:
	var l: Array = lanes[lane]
	if x <= l[0].x:
		return l[0].z
	for i in l.size() - 1:
		if x < l[i + 1].x:
			return lerpf(l[i].z, l[i + 1].z, smoothstep(l[i].x, l[i + 1].x, x))
	return l[-1].z


func add(lane: int, kind: String, dir: float, x := INF) -> Dictionary:
	_id += 1
	var l: Array = lanes[lane]
	var f := {"id": _id, "kind": kind, "lane": lane, "dir": dir, "v": Pond.CATCH[kind].v, "vis": 0.0, "hurry": 0.0, "phase": randf() * 6.0,
		"x": x if x != INF else (l[0].x - EDGE if dir > 0.0 else l[-1].x + EDGE), "z": 0.0, "turn": 0.0}
	f.z = z_at(lane, f.x)
	fish.append(f)
	return f


func step(d: float, fresh: bool) -> void:
	for k in lanes.size():
		_next[k] -= d
		if fresh and _next[k] <= 0.0 and fish.size() + _due.size() < MOST - 2:
			if _bag.is_empty():
				_bag = BAGS[level].duplicate()
				_bag.shuffle()
			_dir[k] = -_dir[k]             # from the left, then from the right: nobody is always last
			var last := 0.0
			for q: Array in _bag.pop_back():
				_due.append({"lane": k, "kind": q[0], "dir": _dir[k], "t": q[1]})
				last = q[1]
			_next[k] = last + [3.0, 2.5, 2.1, 1.8, 1.6][mini(lanes[k].size(), 5) - 1]
	for q: Dictionary in _due.duplicate():
		q.t -= d
		if q.t <= 0.0:
			_due.erase(q)
			if fresh:
				add(q.lane, q.kind, q.dir)
	for f: Dictionary in fish.duplicate():
		f.hurry = maxf(0.0, f.hurry - d)
		f.x += f.dir * f.v * d * (2.3 if f.hurry > 0.0 else 1.0)
		var l: Array = lanes[f.lane]
		var out := maxf(l[0].x - f.x, f.x - l[-1].x)
		f.vis = clampf((EDGE - out) / 0.7, 0.0, 1.0)
		var z := z_at(f.lane, f.x)
		f.turn = atan2(z_at(f.lane, f.x + f.dir * 0.1) - z, f.dir * 0.1)
		f.z = z
		if out > EDGE and signf(f.x - l[0].x) == f.dir:
			fish.erase(f)


## Half the width of the good moment, in metres before and behind the hole.
static func reach(kind: String) -> float:
	return 0.42 + 0.20 * Pond.CATCH[kind].len


## Where the fish is seen from a hole: negative = still coming, positive = past. INF in another lane.
func off(f: Dictionary, hole: Vector3, lag := 0.0) -> float:
	if f.lane != lane_of(hole):
		return INF
	return (f.x - hole.x) * f.dir - f.v * lag


## The best fish a pull gets now ({} = none): inside the window, else the nearest miss.
func at(hole: Vector3, lag: float, extra := 0.0) -> Dictionary:
	var best := {}
	for f: Dictionary in fish:
		if absf(off(f, hole, lag)) > reach(f.kind) + extra:
			continue
		if best.is_empty() or (Pond.CATCH[f.kind].pts > Pond.CATCH[best.kind].pts if extra == 0.0 else absf(off(f, hole, lag)) < absf(off(best, hole, lag))):
			best = f
	return best
