extends RefCounted
## A single profile for both the ice and the skaters. Each sample stores
## side offset, rise, half-width and how much room there is for a second foot.
const GOAL := 250.0
const DEPTH := 0.56      # scene units per metre down the course
const DENSITY := 4
const START := -16.0
const COUNT := int((GOAL + 2.0 - START) * DENSITY) + 1
# Start of flare, fully wide, end of rest, back on one skate.
enum { VILLAGE, FOREST, GORGE }
const MAPS := [
	{"title": "Lichterdorf", "hint": "Bei «Los!» schütteln, dann durch die weiten Kurven.",
		"rests": [Vector4(68, 77, 94, 100), Vector4(128, 136, 150, 154), Vector4(184, 191, 205, 210)]},
	{"title": "Schäfliwald", "hint": "Kurze Kurven. Auf breitem Eis fängst du dich wieder.",
		"rests": [Vector4(58, 66, 80, 85), Vector4(109, 116, 131, 135), Vector4(162, 168, 183, 188), Vector4(209, 215, 228, 233)]},
	{"title": "Kristallschlucht", "hint": "Nach der letzten Pause geht’s lange auf einer Kufe weiter.",
		"rests": [Vector4(72, 80, 100, 108), Vector4(138, 145, 162, 168), Vector4(183, 189, 203, 207)]},
]
var map: Dictionary
var samples := PackedVector4Array()


func _init(attempt := 0) -> void:
	map = MAPS[attempt]
	samples.resize(COUNT)
	for i in COUNT:
		var s := START + float(i) / DENSITY
		var wide := 1.0 - smoothstep(5, 44, s)
		for rest in map.rests:
			wide += smoothstep(rest.x, rest.y, s) - smoothstep(rest.z, rest.w, s)
		wide += smoothstep(GOAL - 7, GOAL - 1, s)
		var half := lerpf(0.105, 1.05, wide) + 0.17 * (1.0 - smoothstep(-8, 4, s))
		# Even two neighbours at opposite points on the course must never cross.
		var room := lerpf(1.12, 0.22, wide)
		var fade := smoothstep(1, 17, s) * (1.0 - smoothstep(GOAL - 10, GOAL, s))
		var bend := 0.0
		var rise := 0.0
		match attempt:
			VILLAGE:
				bend = sin(s * 0.141 + 0.00013 * s * s + 0.48 * sin(s * 0.078))
				rise = 0.28 * (1.0 - cos(s * 0.16))
			FOREST:
				# A tighter slalom with a short flat between pairs of bends.
				bend = -sin(0.224 * s + 0.78 * sin(s * 0.106))
				rise = 0.14 * (1.0 - cos(s * 0.29))
			GORGE:
				# Long high sweeps give way to a quick S on the other side.
				bend = sin(0.157 * s + 1.19 * sin(0.098 * s + 1.0))
				rise = 0.40 * (1.0 - cos(s * 0.119))
		samples[i] = Vector4(room * bend * fade, rise * fade, half, wide)


func profile(s: float) -> Vector4:
	var at := clampf((s - START) * DENSITY, 0.0, COUNT - 1.0)
	var i := mini(floori(at), COUNT - 2)
	return samples[i].lerp(samples[i + 1], at - i)


func texture() -> ImageTexture:
	var image := Image.create_from_data(COUNT, 1, false, Image.FORMAT_RGBAF, samples.to_byte_array())
	return ImageTexture.create_from_image(image)


## A right bend throws the rider left. Sample over a few metres so even
## the short pinches are readable, and cap the shove at high speed.
func outward(s: float, speed: float) -> float:
	var curvature := (2.0 * profile(s).x - profile(s - 3).x - profile(s + 3).x) / 9.0
	return clampf(curvature * speed * speed * 0.19, -1.95, 1.95)
