extends RefCounted
## One ski jump in pure numbers: the shape of the hill, the flight, the landing and
## the marks. `s` is metres forward from the lip (negative on the inrun), `y` metres
## up from it. Balance `r`: 0 is perfect, + is too far forward, - too far back.

const RUN := 58.0            # length of the inrun
const V0 := 2.5              # speed at the top, at the lip
const V1 := 19.5
const RUN_SEC := RUN * 2.0 / (V0 + V1)
const STEP_DOWN := 2.8       # the snow lies this much below the lip
const FLAT := 128.0          # the hill runs out here
const END := 172.0           # where a jumper comes to rest at the latest
const RECORD := 90.0         # the red line
const LATE := 0.45           # a jerk after the lip still counts a little
const EARLY := 0.95          # earlier than this and the player may try again
const LAG := 0.13            # from the start of the jerk until we hear of it
const GAIN := 1.4            # how much a tilt of the phone turns the jumper
const CLEAN := 0.33
const CRASH := 0.54
const H := 1.0 / 120.0

enum { READY, RUNNING, AIR, DOWN }

var state := READY
var t := 0.0                 # seconds since the run or the flight began
var s := -RUN
var y := 0.0
var vx := 0.0
var vy := 0.0
var steer := 0.0             # phone, -1..1
var r := 0.0
var wind := 0.0
var jerk := INF              # seconds off the lip, - is early; INF is no jump at all
var boost := 0.0
var dist := 0.0              # metres, once landed
var crashed := false
var clean := false
var wobble := 0.0            # mean |r| of the flight
var marks: Array[int] = []
var rng := RandomNumberGenerator.new()

var _gusts: Array[Vector3] = []   # start, length, strength
var _kick := 0.0             # a mistimed jump leaves the lip crooked
var _late := 0.0             # |r| of the last moments
var _left := 0.0             # time not yet stepped

static var _ground := PackedFloat32Array()
static var _way := PackedFloat32Array()
static var _track := PackedFloat32Array()


func _init(seed_ := 0, wild := 1.0) -> void:
	rng.seed = seed_ if seed_ != 0 else randi()
	y = track(s)
	var at := rng.randf_range(0.35, 0.6)
	var sign_ := 1.0 if rng.randf() < 0.5 else -1.0
	while at < 7.0:
		var long := rng.randf_range(1.3, 1.8)
		_gusts.append(Vector3(at, long, sign_ * rng.randf_range(0.6, 0.9) * wild))
		at += long * rng.randf_range(0.7, 0.95)
		sign_ = -sign_ if rng.randf() < 0.75 else sign_


# --- shape --------------------------------------------------------------------------------------

static func _steep(q: float) -> float:
	return 0.12 + 0.23 * smoothstep(0.0, 15.0, q) + 0.35 * smoothstep(12.0, 45.0, q) - 0.70 * smoothstep(80.0, FLAT, q)


static func _tables() -> void:
	var g := -STEP_DOWN
	var w := 0.0
	for i in 401:            # half-metre steps
		_ground.append(g)
		_way.append(w)
		var k := _steep(i * 0.5 + 0.25)
		g -= k * 0.5
		w += 0.5 * sqrt(1.0 + k * k)
	var h := 0.0
	for i in 401:
		_track.append(h)
		h += 0.5 * lerpf(0.17, 0.68, smoothstep(4.0, 34.0, i * 0.5 + 0.25))


static func _read(a: PackedFloat32Array, q: float) -> float:
	var f := clampf(q * 2.0, 0.0, 399.99)
	var i := int(f)
	return lerpf(a[i], a[i + 1], f - i)


## Height of the snow under the flight and in the outrun.
static func ground(q: float) -> float:
	if _ground.is_empty():
		_tables()
	return _read(_ground, q) if q >= 0.0 else track(q) - STEP_DOWN


## Height of the inrun.
static func track(q: float) -> float:
	if _track.is_empty():
		_tables()
	return _read(_track, -q)


## Metres along the slope from the lip, as they are measured, and back.
static func metres(q: float) -> float:
	if _way.is_empty():
		_tables()
	return _read(_way, q)


static func at_metres(m: float) -> float:
	var lo := 0.0
	var hi := 199.0
	for i in 24:
		var mid := (lo + hi) * 0.5
		if metres(mid) < m:
			lo = mid
		else:
			hi = mid
	return lo


# --- the jump -----------------------------------------------------------------------------------

func start() -> void:
	state = RUNNING
	t = 0.0


## Seconds until the lip.
func to_lip() -> float:
	return RUN_SEC - t


## The phone was jerked up. False: far too early, try again.
func jump(strength := 1.0) -> bool:
	if jerk != INF:
		return true
	var off := 0.0
	if state == RUNNING:
		off = t - LAG - RUN_SEC
		if off < -EARLY:
			return false
	elif state == AIR and t < LATE + LAG:
		off = t - LAG
	else:
		return true
	jerk = off
	boost = 5.0 * timing(off) * lerpf(0.88, 1.0, clampf(strength * 1.6, 0.0, 1.0))
	_kick = clampf(off * 0.8, -0.35, 0.35)
	if state == AIR:
		vy += boost
	return true


## 1 at the lip, 0 far off.
static func timing(off: float) -> float:
	return pow(1.0 - clampf((absf(off) - 0.035) / 0.65, 0.0, 1.0), 1.6)


func gust(at: float) -> float:
	var w := 0.0
	for g in _gusts:
		if at > g.x and at < g.x + g.y:
			w += g.z * pow(sin((at - g.x) / g.y * PI), 2.0)
	return clampf(w, -0.95, 0.95)


func step(d: float) -> void:
	_left += d
	while _left >= H:
		_left -= H
		_step()


func _step() -> void:
	match state:
		RUNNING:
			t += H
			var k := minf(t, RUN_SEC)
			vx = V0 + (V1 - V0) * k / RUN_SEC
			s = -RUN + V0 * k + (V1 - V0) * k * k / RUN_SEC * 0.5
			y = track(s)
			if t >= RUN_SEC:
				state = AIR
				t = 0.0
				s = 0.0
				y = 0.0
				vx = V1
				vy = -0.17 * V1 + boost
		AIR:
			t += H
			wind = gust(t)
			_kick *= exp(-H * 1.4)
			r += (clampf(wind + _kick + steer * GAIN, -1.3, 1.3) - r) * (1.0 - exp(-H * 5.5))
			var off := absf(r)
			wobble += (off - wobble) * H / t
			_late += (off - _late) * (1.0 - exp(-H * 5.0))
			# air under the skis carries, a crooked jumper drops
			vy -= lerpf(4.9, 7.6, smoothstep(0.08, 0.85, off)) * H
			vx = maxf(12.0, vx - lerpf(0.15, 1.5, smoothstep(0.1, 0.9, off)) * H)
			s += vx * H
			y += vy * H
			if y <= ground(s) and s > 4.0:
				_land()
		DOWN:
			t += H
			y = ground(s)
			vx = maxf(0.0, vx - (2.4 if s < FLAT else maxf(3.0, vx * vx / 2.0 / maxf(3.0, END - s))) * H)
			s = minf(s + vx * H, END)


func _land() -> void:
	state = DOWN
	t = 0.0
	y = ground(s)
	dist = snappedf(metres(s), 0.5)
	crashed = _late > CRASH
	clean = _late < CLEAN
	_judge()


## The first sheep is strict, the second kind, the third loves a good crash.
func _judge() -> void:
	if crashed:
		marks = [rng.randi_range(1, 2), rng.randi_range(3, 4), rng.randi_range(6, 8)]
		return
	var m := 10.4 - 7.0 * maxf(0.0, wobble - 0.06) - (0.0 if clean else 1.6)
	for bias: float in [-0.7, 0.4, 0.0]:
		marks.append(clampi(roundi(m + bias + rng.randf_range(-0.35, 0.35)), 3, 10))


func points() -> int:
	var sum := roundi(dist)
	for m in marks:
		sum += m
	return sum


## A player made of numbers, for bots and tests: skill 0..1.
func pilot(skill: float, d: float) -> void:
	var seen := gust(t - lerpf(0.40, 0.17, skill)) if state == AIR else 0.0
	var want := -(seen + _kick) / GAIN * lerpf(0.35, 0.95, skill)
	steer = lerpf(steer, clampf(want, -1.0, 1.0), 1.0 - exp(-d * lerpf(5.0, 12.0, skill)))
