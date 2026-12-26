extends RefCounted
## One run down the mountain: its shape and what stands on it. Pure numbers, so
## the rules can be tested without a picture. `s` is metres from the start, `x`
## metres to the right of the world's middle.

const LONG := 640.0
const HALF := 9.5        # the groomed part, left and right of its middle
const DROP := 0.17       # metres down per metre
const RUN_OUT := 90.0    # flat snow behind the finish

## {s, x, r, kind, hit}: kind is fir, man, sheep, cookie, pad or ramp
var things: Array[Dictionary] = []
var _a := 0.0
var _b := 0.0
var _r := RandomNumberGenerator.new()


func _init(seed_: int, hard: int) -> void:
	_r.seed = seed_
	_a = _r.randf_range(0, TAU)
	_b = _r.randf_range(0, TAU)
	# Open in clear lanes so there is time to find your own hat and try steering.
	# The groups alternate between open choices and obstacles. No blind landing
	# after a jump, no random clumps of three trees on top of each other.
	var side := 1.0 if _r.randf() < 0.5 else -1.0
	for lane: float in [-5.6, 0.0, 5.6]:
		_trail(44.0, lane, lane, 2)
	var s := 80.0
	var turn := 0
	while s < LONG - 36.0:
		var c := middle(s)
		var lane := side * _r.randf_range(3.4, 5.4)
		match turn % 4:
			0:
				_add(s, c + lane, 2.2, "pad")
				_trail(s, -lane, -lane * 0.55, 3)
			1:
				# Leave a generous safe lane and mark it with a biscuit.
				_add(s, c + lane, 0.8, "fir")
				if hard >= 1:
					_add(s, c + _r.randf_range(-0.9, 0.9), 0.8, "man")
				_trail(s, -lane, -lane, 1)
			2:
				_add(s, c - lane * 0.7, 2.8, "ramp")
				_trail(s, lane, lane + side, 2)
			3:
				_add(s, c - lane, 0.9, "sheep")
				if hard > 0:
					_add(s + 2.0, c + lane, 0.9, "sheep")
				if hard == 2:
					_add(s + 10.0, middle(s + 10.0), 0.8, "man")
				side *= -1.0
		# ~2 seconds to decide where to go, with a longer run-out after a ramp.
		s += (42.0 if turn % 4 == 2 else _r.randf_range(32.0, 36.0)) - 2.5 * hard
		turn += 1


func _trail(start: float, left: float, right: float, count: int) -> void:
	for i in count:
		var s := start + i * 5.5
		var x := lerpf(left, right, float(i) / maxi(1, count - 1))
		_add(s, middle(s) + x, 1.4, "cookie")


func _add(s: float, x: float, r: float, kind: String) -> void:
	things.append({"s": s, "x": x, "x0": x, "r": r, "kind": kind, "hit": -99.0, "phase": _r.randf_range(0, TAU)})


## Where the run bends to; straight at both ends.
func middle(s: float) -> float:
	var k := smoothstep(0.0, 90.0, s) * smoothstep(LONG + 20.0, LONG - 70.0, s)
	return k * (13.0 * sin(s * 0.0125 + _a) + 5.0 * sin(s * 0.031 + _b))


func lean(s: float) -> float:
	return middle(s + 1.0) - middle(s)


func height(s: float, x: float) -> float:
	var d := s
	if s > LONG:   # runs out flat
		var q := minf(s - LONG, 40.0)
		d = LONG + q - q * q / 80.0
	var y := (LONG - d) * DROP
	if s < 6.0:    # level ground at the start
		y -= (6.0 - s) * DROP * 0.8
	var off := absf(x - middle(clampf(s, 0.0, LONG)))
	y += 0.35 * sin(s * 0.11 + _b) * smoothstep(10.0, 60.0, s) * smoothstep(LONG, LONG - 40.0, s)
	var side := maxf(0.0, off - HALF)
	y += 1.5 * smoothstep(0.0, 5.0, side) + 0.10 * side + 0.8 * sin(x * 0.21 + s * 0.07) * smoothstep(5.0, 18.0, side)
	return y


func at(s: float, x: float, up := 0.0) -> Vector3:
	return Vector3(x, height(s, x) + up, -s)
