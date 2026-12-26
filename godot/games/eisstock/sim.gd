extends RefCounted
## Stone physics on the ice, in the plane (x, z). Pure logic: no nodes, deterministic,
## so the throw mapping can be tested on a grid. The house centre is the origin and
## stones are thrown from START_Z towards -z.

signal hit(a: Stone, b: Stone, speed: float)
signal kerb(s: Stone, speed: float)
signal bank(s: Stone, speed: float)

const R := 0.2                 # stone radius
const HALF_W := 2.5            # kerbs
const BACK := -3.75            # snow bank behind the house
const START_Z := 25.2
const HOUSE := 1.8
const DT := 1.0 / 240.0

const FRICTION := 0.62         # m/s2 at speed; rises as the stone slows, like real pebbled ice
const SWEEP_GAIN := 0.115      # share of friction that full sweeping removes
const CURL := 0.225            # sideways pull at full spin: bends the path by about 1.8 m
const AIM_X := 2.0             # full aim points this far beside the centre
const RESTITUTION := 0.84
const IDEAL_POWER := 0.58      # a comfortable swing reaches the centre


class Stone:
	var pos := Vector2.ZERO
	var vel := Vector2.ZERO
	var rot := 0.0
	var spin := 0.0            # -1..1, drives the curl
	var owner := ""
	var sweep := 0.0
	var touched := false       # has hit something, so predictions no longer hold
	var buried := false        # stuck in the snow bank

	func moving() -> bool:
		return vel != Vector2.ZERO

	## Distance from the centre of the house, stone centre to centre.
	func dist() -> float:
		return pos.length()


var stones: Array[Stone] = []


## How deep a throw comes to rest when nobody sweeps and nothing is in the way.
## Flat around the ideal, so a swing that is nearly right still reaches the house.
static func depth(power: float) -> float:
	if power < IDEAL_POWER:
		return 10.0 * pow((IDEAL_POWER - power) / IDEAL_POWER, 1.8)
	return -3.2 * pow((power - IDEAL_POWER) / (1.0 - IDEAL_POWER), 1.8)


## Launch: `angle` alone sets the starting line and `spin` bends the path away from
## it. The curl is never corrected for: aiming right and curling back in is the point.
static func launch(power: float, angle: float, spin: float) -> Vector2:
	var dir := (Vector2(angle * AIM_X, 0.0) - Vector2(0, START_Z)).normalized()
	var goal := depth(power)
	var lo := 1.5
	var hi := 9.0
	for k in 16:
		var v := (lo + hi) * 0.5
		if _rest(Vector2(0, START_Z), dir * v, spin, 0.0).y > goal:
			lo = v
		else:
			hi = v
	return dir * hi


## Puts the thrown stone on the ice, already moving.
func throw(owner: String, power: float, angle: float, spin: float) -> Stone:
	var s := Stone.new()
	s.owner = owner
	s.pos = Vector2(0, START_Z)
	s.vel = launch(power, angle, spin)
	s.spin = spin
	stones.append(s)
	return s


## Rest position of a stone if it meets nobody, at its current sweep level.
func predict(s: Stone) -> Vector2:
	return _rest(s.pos, s.vel, s.spin, s.sweep)


static func _rest(p: Vector2, v: Vector2, spin: float, sweep: float) -> Vector2:
	var dt := 1.0 / 60.0
	for i in 2400:
		var n := _glide(v, spin, sweep, dt)
		p += (v + n) * 0.5 * dt
		v = n
		if v == Vector2.ZERO:
			break
	return Vector2(clampf(p.x, -HALF_W + R, HALF_W - R), maxf(p.y, BACK + R))


static func _glide(v: Vector2, spin: float, sweep: float, dt: float) -> Vector2:
	var sp := v.length()
	if sp < 0.004:
		return Vector2.ZERO
	var slow := exp(-sp * 0.9)
	var a := FRICTION * (1.0 + 0.55 * slow) * (1.0 - SWEEP_GAIN * sweep)
	var next := sp - a * dt
	if next <= 0.0:
		return Vector2.ZERO
	var dir := v / sp
	var side := Vector2(-dir.y, dir.x)     # +spin pulls to +x when travelling towards -z
	var pull := CURL * spin * (0.3 + 2.0 * slow) * (1.0 - 0.45 * sweep)
	return (dir * next + side * pull * dt).limit_length(next)


func moving() -> bool:
	for s in stones:
		if s.moving():
			return true
	return false


## Advance by dt seconds in fixed substeps.
var _left := 0.0
func step(dt: float) -> void:
	_left += dt
	while _left >= DT:
		_left -= DT
		_substep()


func _substep() -> void:
	for s in stones:
		if not s.moving():
			continue
		var before := s.vel.length()
		s.vel = _glide(s.vel, s.spin, s.sweep, DT)
		s.pos += s.vel * DT
		s.rot -= s.spin * (0.35 + 0.42 * before) * DT * 2.0
		if absf(s.pos.x) > HALF_W - R:
			var sp := absf(s.vel.x)
			s.pos.x = signf(s.pos.x) * (HALF_W - R)
			s.vel = Vector2(-s.vel.x * 0.35, s.vel.y * 0.82)
			s.spin *= 0.5
			s.touched = true
			if sp > 0.05:
				kerb.emit(s, sp)
		if s.pos.y < BACK + R:
			var sp := s.vel.length()
			s.pos.y = BACK + R
			s.vel = Vector2.ZERO
			s.buried = true
			s.touched = true
			bank.emit(s, sp)
	for i in stones.size():
		for j in range(i + 1, stones.size()):
			_collide(stones[i], stones[j])


func _collide(a: Stone, b: Stone) -> void:
	if not a.moving() and not b.moving():
		return
	var d := b.pos - a.pos
	var l := d.length()
	if l >= R * 2.0 or l < 1e-6:
		return
	var n := d / l
	var push := (R * 2.0 - l) * 0.5
	a.pos -= n * push
	b.pos += n * push
	var rel := a.vel - b.vel
	var vn := rel.dot(n)
	if vn <= 0.0:
		return
	var t := Vector2(-n.y, n.x)
	var jn := (1.0 + RESTITUTION) * 0.5 * vn
	var jt := clampf(rel.dot(t) * 0.16 + (a.spin + b.spin) * 0.05 * vn, -0.12 * jn, 0.12 * jn)
	a.vel -= n * jn + t * jt
	b.vel += n * jn + t * jt
	b.spin = clampf(b.spin - a.spin * 0.5 + jt * 0.6, -1.0, 1.0)
	a.spin *= 0.6
	a.touched = true
	b.touched = true
	hit.emit(a, b, vn)


# --- scoring --------------------------------------------------------------------------------

## A ring counts as soon as the stone touches it.
static func ring_points(d: float) -> int:
	var edge := d - R
	if edge < 0.20:
		return 10
	if edge < 0.60:
		return 6
	if edge < 1.20:
		return 4
	if edge < HOUSE:
		return 2
	return 0


## The stone nearest to the centre, if any is in the house.
func nearest() -> Stone:
	var best: Stone = null
	for s in stones:
		if ring_points(s.dist()) > 0 and (best == null or s.dist() < best.dist()):
			best = s
	return best
