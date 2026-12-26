extends RefCounted
## One ride over the ridge as numbers: run-up, balance (an inverted pendulum that gets
## livelier with every metre), gusts and snow lumps. No nodes, so it can be simulated.

const Course := preload("res://games/gratwanderung/course.gd")
const RUN := 15.0              # metres of run-up
const SHAKE := 3.0             # seconds of shaking
const GOAL := Course.GOAL            # the ridge ends here
const TIP := 0.95              # radians; further over nobody comes back

enum { WAIT, SPEED, RIDE, FALL, DONE }

var course: Course
var state := WAIT
var s := -RUN                  # metres; 0 = the start arch
var v := 0.0
var a := 0.0                   # lean, + = right
var w := 0.0
var t := 0.0                   # seconds in this state
var boost := 0.0               # 0..1 how well it was shaken
var effort := 0.0              # the shaking right now, 0..1
var events: Array = []         # {s, dir, k, lump}
var next := 0
var push := 0.0                # the push right now, + = to the right
var hop := 0.0                 # just rode over a lump (1 -> 0)
var ease := 1.0                # how hard the wind blows for this one
var _gust := {}
var _gust_t := 0.0
var _sum := 0.0
var _bot := {"seen": [], "drift": 0.0}


## The same wind and lumps for everybody in one go: only the place on the ridge counts.
static func weather(seed_: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_ * 7919 + 13
	var out := []
	var at := 30.0
	var i := 0
	var dir := 1.0 if rng.randf() < 0.5 else -1.0
	while at < GOAL - 8.0:
		var far := clampf(at / 200.0, 0.0, 1.2)
		var lump := i % 3 == 1
		out.append({"s": at, "dir": dir, "k": lerpf(1.6, 4.6, far) * (0.85 if lump else 1.0), "lump": lump})
		dir = -dir if rng.randf() < 0.65 else dir
		at += lerpf(23.0, 15.0, minf(1.0, far)) + rng.randf_range(-2.5, 2.5)
		i += 1
	return out


func _init(track: Course) -> void:
	course = track


func lively() -> float:        # growth of a lean, 1/s²
	return -1.2 + 3.2 * smoothstep(0.0, 40.0, s) + 0.034 * maxf(0.0, s - 25.0) + 0.00016 * pow(maxf(0.0, s - 70.0), 2.0)


## Start the cue while a wobble is still small. Drop it as soon as the
## correction has enough momentum to bring the skater back to centre.
func cue() -> float:
	if state != RIDE or absf(a) < 0.075 or absf(a) + signf(a) * w * 0.27 < 0.16:
		return 0.0
	return -signf(a)


func begin() -> void:
	state = SPEED
	t = 0.0


## lean -1..1 from the phone, energy 0..1 from shaking
func step(d: float, lean: float, energy: float) -> void:
	t += d
	hop = maxf(0.0, hop - d * 3.0)
	match state:
		SPEED:
			effort = lerpf(effort, clampf(energy / 0.45, 0.0, 1.0), 1.0 - exp(-9.0 * d))
			_sum += clampf(energy / 0.45, 0.0, 1.0) * d
			boost = clampf(_sum / (SHAKE * 0.8), 0.0, 1.0)
			var k := clampf(t / SHAKE, 0.0, 1.0)
			v = RUN * 2.0 * k / SHAKE
			s = -RUN * (1.0 - k * k)
			a = sin(t * 9.0) * 0.07 * effort
			if t >= SHAKE:
				state = RIDE
				t = 0.0
				a = 0.0
		RIDE:
			var want := 9.2 + 3.0 * boost + 0.33 * t
			v = lerpf(v, want, 1.0 - exp(-2.2 * d))
			s += v * d
			_weather(d)
			var wide := course.profile(s).w
			# Ignore the last shake while the phone settles. A small dead zone
			# lets someone holding the phone nearly level coast straight.
			var steer := signf(lean) * maxf(0.0, absf(lean) - 0.045) / 0.955
			steer *= smoothstep(0.18, 0.85, t)
			# Both feet down: recover from a wobble before the next pinch.
			var wind := push * 0.66 + course.outward(s, v)
			# Brake near the middle so a delayed correction doesn't send the
			# skater straight over the opposite edge. Keep late falls recoverable.
			var drag := lerpf(3.3, 1.8, clampf(s / GOAL, 0, 1))
			var correcting := smoothstep(0.0, 0.12, -steer * a)
			var power := lerpf(5.2, 8.2, correcting)
			var edge := minf(lively(), 8.2) * sin(a) + steer * power - w * drag + wind
			var stable := -11.0 * a - 5.5 * w + steer * 3.8 + wind * 0.24
			var acc := lerpf(edge, stable, wide)
			w += acc * d
			a += w * d
			if s >= GOAL:
				s = GOAL
				state = DONE
				t = 0.0
			elif absf(a) > TIP:
				state = FALL
				t = 0.0


func _weather(d: float) -> void:
	push = 0.0
	if next < events.size():
		var e: Dictionary = events[next]
		if s >= e.s:
			next += 1
			_gust = e
			_gust_t = 0.0
			if e.lump:
				hop = 1.0
	if not _gust.is_empty():
		_gust_t += d
		var long := 0.28 if _gust.lump else 0.65
		var u := _gust_t / long
		if u < 1.0:
			push = _gust.dir * _gust.k * ease * sin(u * PI) * (1.7 if _gust.lump else 1.0)
		else:
			_gust = {}


## Somebody without a phone in the hand. skill 0..1; reacts late and not quite right.
func pilot(d: float, skill: float) -> Vector2:
	if state != RIDE:
		return Vector2(0, 0.25 + 0.3 * skill)
	_bot.seen.append([a, w])
	var late := int(lerpf(0.38, 0.17, skill) / maxf(d, 0.001))
	while _bot.seen.size() > late + 1:
		_bot.seen.pop_front()
	var q: Array = _bot.seen[0]
	_bot.drift = lerpf(_bot.drift, randfn(0.0, lerpf(2.2, 0.8, skill)), 1.0 - exp(-3.0 * d))
	return Vector2(clampf(-(q[0] * lerpf(1.1, 1.75, skill) + q[1] * lerpf(0.2, 0.5, skill)) + _bot.drift * 0.6, -1.0, 1.0), 0.0)
