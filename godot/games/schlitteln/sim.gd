extends RefCounted
## The race. Everybody goes downhill by themselves and only steers. Whoever drives
## into somebody's side shoves them, near the edge right off the run. Nobody drops
## out: the deep snow lets go after a moment and gives a push and some peace, and
## the ones behind are a little quicker, so the field stays together.

const Course := preload("res://games/schlitteln/course.gd")
const CRUISE := 15.0
const DEEP := 7.5         # speed in the deep snow beside the run
const TUMBLE := 0.75
const SAFE := 1.6         # after a tumble nothing can hit you
const BALL_WAIT := 3.5
const RAM := 17.5         # sideways speed of somebody who has been shoved
const RAM_FROM := 5.5     # so fast you must come from the side
const CALM := 2.2        # between two shoves or snowballs on the same person
const OUT := 1.45          # off the run: flight, stuck in the snow, hop back
const PEACE := 2.4        # after that nobody can shove or hit you

signal event(kind: String, pid: String, at: Vector3, other: String)

var course: Course
var r := {}               # pid -> racer
var balls: Array[Dictionary] = []
var t := 0.0
var going := false
var first_home := -1.0
var places: Array[String] = []


func setup(p_course: Course, pids: Array) -> void:
	course = p_course
	r = {}
	balls = []
	places = []
	t = 0.0
	first_home = -1.0
	going = false
	var n := pids.size()
	for i in n:
		r[pids[i]] = {"pid": pids[i], "s": 2.0 if n <= 6 or i % 2 == 0 else -1.2, "x": (i - (n - 1) / 2.0) * minf(2.4, 16.0 / maxf(1.0, n)), "v": 0.0, "vx": 0.0,
			"steer": 0.0, "up": 0.0, "vy": 0.0, "tumble": 0.0, "safe": 0.0, "boost": 0.0, "cold": 0.0, "wait": 0.0,
			"cookies": 0, "hits": 0, "home": -1.0, "top": 0.0,
			"shove": 0.0, "calm": 3.0, "by": "", "by_at": -9.0, "out": 0.0, "side": 1.0, "from": 0.0, "shoves": 0, "drops": 0}


func order() -> Array:
	var ids := r.keys()
	ids.sort_custom(func(a, b):
		if r[a].home >= 0.0 or r[b].home >= 0.0:
			return r[b].home < 0.0 or (r[a].home >= 0.0 and r[a].home < r[b].home)
		return r[a].s > r[b].s)
	return ids


func throw(pid: String) -> void:
	if not going or not r.has(pid):
		return
	var me: Dictionary = r[pid]
	if me.wait > 0.0 or me.tumble > 0.0 or me.out > 0.0 or me.home >= 0.0:
		return
	me.wait = BALL_WAIT
	if r.size() == 1:
		me.boost = 1.2
		event.emit("boost", pid, course.at(me.s, me.x), "")
		return
	var goal := ""
	var near := 42.0
	for q in r:
		var d: float = r[q].s - me.s
		if q != pid and d > 0.5 and d < near and r[q].home < 0.0 and r[q].safe <= 0.0 and r[q].calm <= 0.0:
			near = d
			goal = q
	balls.append({"by": pid, "to": goal, "from": course.at(me.s, me.x, me.up + 1.3), "k": 0.0, "sec": clampf(near / 30.0, 0.45, 1.1) if goal != "" else 0.9,
		"at": course.at(me.s, me.x, me.up + 1.3), "end": course.at(me.s + 26.0, me.x)})
	event.emit("throw", pid, balls[-1].at, goal)


func step(dt: float) -> void:
	if not going:
		return
	t += dt
	var racing := r.values().filter(func(p): return p.home < 0.0)
	var front := -99.0
	for p in racing:
		front = maxf(front, p.s)
	for th in course.things:
		if th.kind == "sheep":
			th.x = th.x0 + 2.6 * sin(t * 0.8 + th.phase)
	for p in r.values():
		_move(p, dt, front)
	_bump(dt)
	for i in range(balls.size() - 1, -1, -1):
		var b: Dictionary = balls[i]
		b.k += dt / b.sec
		var end: Vector3 = b.end
		if b.to != "" and r.has(b.to):
			end = course.at(r[b.to].s, r[b.to].x, r[b.to].up + 0.9)
		b.at = (b.from as Vector3).lerp(end, minf(b.k, 1.0)) + Vector3(0, 7.0 * b.k * (1.0 - b.k), 0)
		if b.k >= 1.0:
			balls.remove_at(i)
			event.emit("splash", b.by, end, b.to)
			if b.to != "" and r.has(b.to) and r[b.to].home < 0.0 and r[b.to].safe <= 0.0 and r[b.to].calm <= 0.0:
				r[b.to].cold = 0.9
				r[b.to].v *= 0.8
				if r.has(b.by):
					r[b.by].hits += 1
				var off: float = r[b.to].x - course.middle(clampf(r[b.to].s, 0.0, Course.LONG))
				_shove(r[b.to], b.by, (1.0 if off >= 0.0 else -1.0) * RAM * 0.5, 0.45)
				event.emit("hit", b.to, end, b.by)


func _move(p: Dictionary, dt: float, front: float) -> void:
	if p.out > 0.0:
		_beside(p, dt)
		return
	for k in ["tumble", "safe", "boost", "cold", "wait", "shove", "calm"]:
		p[k] = maxf(0.0, p[k] - dt)
	var c: float = course.middle(clampf(p.s, 0.0, Course.LONG))
	var off: float = p.x - c
	var want := CRUISE - 1.2 * absf(p.steer)
	if p.home >= 0.0:
		want = maxf(0.0, (Course.LONG + 24.0 + p.x * 0.4 - p.s) * 0.9)
	else:
		# Stay together on one TV. A small lead is yours to keep.
		want += clampf((front - p.s - 4.0) * 0.18, 0.0, 5.0)
		if absf(off) > Course.HALF:
			want = minf(want, DEEP + clampf((front - p.s) * 0.1, 0.0, 5.0))
		if p.boost > 0.0:
			want += 7.0
		if p.cold > 0.0:
			want *= 0.62
		if p.tumble > 0.0:
			want = 4.5
		# next to somebody and steering at them: stay level, so that ramming is easy
		for q in r.values():
			var dx: float = q.x - p.x
			if q != p and p.home < 0.0 and absf(p.steer) > 0.35 and dx * p.steer > 0.0 and absf(dx) < 6.0 and absf(q.s - p.s) < 5.0 and q.safe <= 0.0:
				want += clampf((q.s - p.s) * 1.6, -3.0, 3.0)
				break
	p.v = move_toward(p.v, want, dt * (9.0 if want > p.v else 14.0))
	if p.up <= 0.0:
		var grip := 0.0 if p.tumble > 0.0 else (0.4 if p.shove > 0.0 else 1.0)
		# Hands level should follow the current lane even through bends.
		# Soften only the outward input near the edge. Shoves still carry
		# momentum across the bank, but the wheel alone cannot get stuck there.
		var steering: float = p.steer * 10.5 * grip
		if steering * off > 0.0:
			steering *= 1.0 - smoothstep(Course.HALF - 2.25, Course.HALF, absf(off))
		var side: float = steering + course.lean(clampf(p.s + p.v * 0.07, 0.0, Course.LONG)) * p.v
		if absf(off) > Course.HALF:  # the bank leads back
			side -= signf(off) * minf(8.0, (absf(off) - Course.HALF) * 3.0)
		p.vx = lerpf(p.vx, side, 1.0 - exp(-dt * (2.2 if p.shove > 0.0 else 9.5)))
	p.s += p.v * dt
	p.x += p.vx * dt
	if absf(off) > Course.HALF + 0.5 and t - p.by_at < 1.1 and p.vx * off > 0.0 and p.safe <= 0.0 and p.up <= 0.6 and p.s < Course.LONG - 16.0:
		_drop(p, signf(off))
		return
	p.x = clampf(p.x, c - Course.HALF - 4.0, c + Course.HALF + 4.0)
	p.top = maxf(p.top, p.v)
	if p.up > 0.0 or p.vy > 0.0:
		p.vy -= 13.0 * dt
		p.up += p.vy * dt
		if p.up <= 0.0:
			p.up = 0.0
			p.vy = 0.0
			p.boost = maxf(p.boost, 1.25)
			event.emit("land", p.pid, course.at(p.s, p.x), "")
	if p.home < 0.0 and p.s >= Course.LONG:
		p.home = t - (p.s - Course.LONG) / maxf(1.0, p.v)
		p.boost = 0.0
		if first_home < 0.0:
			first_home = t
		places.append(p.pid)
		event.emit("home", p.pid, course.at(p.s, p.x), "")
	if p.home >= 0.0:
		return
	for th in course.things:
		var ds: float = p.s - th.s
		if ds < -4.0:
			break # course is ordered by distance
		if absf(ds) > th.r + 0.9 or absf(p.x - th.x) > th.r + 0.55:
			continue
		match th.kind:
			"cookie":
				if th.hit < 0.0:
					if p.up < 2.0:
						th.hit = t
						p.cookies += 1
						p.boost = maxf(p.boost, 0.5)
						event.emit("cookie", p.pid, course.at(th.s, th.x, 1.0), "")
			"pad":
				if p.up <= 0.2 and p.boost < 1.4:
					p.boost = 1.7
					event.emit("boost", p.pid, course.at(p.s, p.x), "")
			"ramp":
				if p.up <= 0.0 and p.vy <= 0.0 and ds > -0.5 and p.tumble <= 0.0:
					p.vy = 6.6
					p.up = 0.9
					event.emit("jump", p.pid, course.at(p.s, p.x), "")
			_:
				if p.up < 1.4 and p.safe <= 0.0 and th.hit < 0.0:
					th.hit = t
					p.tumble = TUMBLE
					p.safe = TUMBLE + SAFE
					p.boost = 0.0
					p.v = minf(p.v, 6.0)
					event.emit("crash", p.pid, course.at(th.s, th.x, 0.7), th.kind)


## Sideways push. Somebody has to answer for it if it ends in the deep snow.
func _shove(p: Dictionary, by: String, vx: float, sec: float) -> void:
	p.vx = vx
	p.shove = sec
	p.calm = CALM
	p.by = by
	p.by_at = t


func _drop(p: Dictionary, side: float) -> void:
	p.out = OUT
	p.side = side
	p.from = p.x - course.middle(p.s)
	p.safe = OUT + PEACE
	p.drops += 1
	p.boost = 0.0
	p.cold = 0.0
	p.shove = 0.0
	if r.has(p.by):
		r[p.by].shoves += 1
	event.emit("out", p.pid, course.at(p.s, p.x, 0.5), p.by)


## Off the run: a flight, head first into the snow, a hop back.
func _beside(p: Dictionary, dt: float) -> void:
	var was: float = 1.0 - p.out / OUT
	p.out = maxf(0.0, p.out - dt)
	p.safe = maxf(0.0, p.safe - dt)
	p.wait = maxf(0.0, p.wait - dt)
	var k: float = 1.0 - p.out / OUT
	p.v = 11.0 * (1.0 - k / 0.36) + 2.0 if k < 0.36 else (0.0 if k < 0.66 else 9.0)
	p.s += p.v * dt
	var deep: float = p.side * (Course.HALF + 3.4)
	var off := deep
	p.up = 0.0
	if k < 0.36:
		var q := k / 0.36
		off = lerpf(p.from, deep, q)
		p.up = 9.0 * q * (1.0 - q)
	elif k > 0.66:
		var q := (k - 0.66) / 0.34
		off = lerpf(deep, p.side * (Course.HALF - 3.0), q)
		p.up = 5.0 * q * (1.0 - q)
	p.x = course.middle(p.s) + off
	if was < 0.36 and k >= 0.36:
		event.emit("stuck", p.pid, course.at(p.s, p.x, 0.3), p.by)
	if p.out <= 0.0:
		p.up = 0.0
		p.vy = 0.0
		p.vx = 0.0
		p.v = 14.0
		p.boost = 1.3
		event.emit("back", p.pid, course.at(p.s, p.x), "")


## Sledges push each other aside. Whoever comes in faster from the side wins; if
## both drive at each other, both bounce off.
func _bump(_dt: float) -> void:
	var ids := r.keys()
	for i in ids.size():
		for j in range(i + 1, ids.size()):
			var a: Dictionary = r[ids[i]]
			var b: Dictionary = r[ids[j]]
			var dx: float = b.x - a.x
			if a.out > 0.0 or b.out > 0.0 or absf(b.s - a.s) > 1.9 or absf(dx) > 1.3 or absf(a.up - b.up) > 1.0:
				continue
			var way := signf(dx) if absf(dx) > 0.01 else (1.0 if i % 2 == 0 else -1.0)
			var push := (1.3 - absf(dx)) * 0.5
			var at_b: float = a.vx * way       # how fast each drives at the other
			var at_a: float = -b.vx * way
			var closing := at_a + at_b
			a.x -= way * push
			b.x += way * push
			var free: bool = a.safe <= 0.0 and b.safe <= 0.0 and a.calm <= 0.0 and b.calm <= 0.0 and a.home < 0.0 and b.home < 0.0
			if free and closing > RAM_FROM and maxf(at_a, at_b) > 3.0:
				if minf(at_a, at_b) > 3.0:
					_shove(a, b.pid, -way * RAM * 0.55, 0.4)
					_shove(b, a.pid, way * RAM * 0.55, 0.4)
					event.emit("clash", a.pid, course.at((a.s + b.s) / 2.0, (a.x + b.x) / 2.0, 0.8), b.pid)
				else:
					var win: Dictionary = a if at_b > at_a else b
					var lose: Dictionary = b if win == a else a
					var to := way if lose == b else -way
					_shove(lose, win.pid, to * RAM, 0.75)
					win.vx = -to * 2.0
					event.emit("ram", lose.pid, course.at((a.s + b.s) / 2.0, (a.x + b.x) / 2.0, 0.8), win.pid)
				continue
			a.vx -= way * 1.5
			b.vx += way * 1.5
			if closing > 2.5:
				event.emit("bump", a.pid, course.at((a.s + b.s) / 2.0, (a.x + b.x) / 2.0, 0.6), b.pid)


## Steering for bots and for phones that are asleep: round the next obstacle, else to the middle.
## `rude` bots shove the ones beside them now and then.
func pilot(pid: String, skill := 0.6, rude := 0.0) -> float:
	var p: Dictionary = r[pid]
	if rude > 0.0 and sin(t * 0.9 + hash(pid) % 60) > 1.0 - 2.0 * rude and p.s > 40.0:
		for q in r.values():
			if q != p and q.safe <= 0.0 and q.home < 0.0 and absf(q.s - p.s) < 4.0 and absf(q.x - p.x) < 6.0:
				return signf(q.x - p.x)
	var aim: float = course.middle(minf(p.s + 14.0, Course.LONG)) + 3.0 * sin(p.s * 0.03 + hash(pid) % 7)
	var near := 6.0 + 12.0 * skill
	for th in course.things:
		var ds: float = th.s - p.s
		if ds < 1.0 or ds > near:
			continue
		if th.kind in ["fir", "man", "sheep"] and th.hit < 0.0 and absf(th.x - p.x) < 2.2:
			aim = th.x + (3.4 if p.x > th.x else -3.4)
			near = ds
		elif th.kind in ["cookie", "pad"] and th.hit < 0.0 and near > 12.0 and absf(th.x - p.x) < 5.0 * skill:
			aim = th.x
	return clampf((aim - p.x) * 0.35, -1.0, 1.0)
