extends "res://scenes/kit/arcade.gd"

const Chlaus := preload("res://games/samichlaus/chlaus.gd")
const START := 4.65
const GOAL := -4.15
const GREEN := Color("#39ed96")
const RED := Color("#ff4836")
enum { RUN, BELL, WATCH }

var chlaus := Chlaus.new()
var phase := RUN
var elapsed := 0.0
var duration := 0.0
var surprise := 0.0
var turn := 0.0
var cheer_at := -99.0
var completed := 0.0
var sacks: Array[Node3D] = []


func _init() -> void:
	title = Locale.t("Pssst, Samichlaus!")
	slogan = Locale.t("Wer schleicht am schnellsten zum Sack?")
	emoji = "🎅"
	steps = [
		[Locale.t("Lauf zum Sack"), Locale.t("Schüttle dein Handy leicht, wenn er wegschaut."), "👣"],
		[Locale.t("Die Glocke läutet"), Locale.t("Halt still, sonst schickt er dich zurück!"), "🤫"],
	]
	rounds = [[Locale.t("Der erste Streich"), Locale.t("Je früher am Sack, desto mehr Punkte!")],
		[Locale.t("Alle auf Zehenspitzen"), Locale.t("Jetzt dreht er sich öfter um.")],
		[Locale.t("Ein letzter Streich"), ""]]
	round_sec = 36.0
	phone = {"kind": "motion", "mode": "run", "prompt": Locale.t("Bei der Glocke stillhalten!"), "button": {"label": Locale.t("Lauf"), "emoji": "👣"}}


func build() -> void:
	chlaus.setup(lake)
	hud.paint.draw.connect(_signal_card)
	var line := BoxMesh.new()
	line.size = Vector3(14, 0.012, 0.08)
	for z: float in [START, GOAL]:
		lake.place(line, Transform3D(Basis.IDENTITY, Vector3(0, 0, z))).material_override = lake.material("clock")


func line_up(i: int) -> void:
	for bag in sacks:
		bag.queue_free()
	sacks.clear()
	phase = RUN
	elapsed = 0.0
	duration = 4.9 - i * 0.55
	turn = 0.0
	surprise = 0.0
	completed = 0.0
	var n := men.size()
	var gap := minf(2.65, 13.3 / maxf(n, 1))
	var lane := 0
	for pid in men:
		var m: Man = men[pid]
		var x := (lane - 0.5 * (n - 1)) * gap
		m.position = Vector3(x, 0, START)
		m.face = PI
		m.turn_to_go = false
		var sack := chlaus.sack(Vector3(x, 0, GOAL - 0.69))
		sacks.append(sack)
		m.bag = {"sack": sack, "done": false, "caught": false, "misses": 0,
			"noise": 0.0, "reaction": randf_range(0.17, 0.66), "wait": 0.0,
			"effort": randf_range(0.22, 0.46), "time": 0.0}
		lane += 1
	frame(Vector3(-1.43, 1.1, 0.12), 5.68, 26, 31)


func _next() -> void:
	elapsed = 0.0
	match phase:
		RUN:
			phase = BELL
			# Allow time to hear the bell, react and for the phone's meter to decay.
			duration = 1.12 - round_no * 0.1
			snd.play("ring", -2.0)
			for m: Man in men.values():
				m.bag.caught = false
				m.bag.noise = 0.0
				m.bag.wait = randf_range(0.35, duration + 0.37)
		BELL:
			phase = WATCH
			duration = randf_range(1.22, 2.36)
			snd.play("clack1", -5.0)
		WATCH:
			phase = RUN
			duration = randf_range(3.2, 5.0) - 0.52 * round_no
			snd.play("chime3", -3.0)


func pilot(pid: String, _d: float) -> Vector2:
	var b: Dictionary = men[pid].bag
	if phase == RUN and elapsed >= b.reaction:
		return Vector2(b.effort, 0)
	if phase != RUN and elapsed + (1.12 - round_no * 0.1 if phase == WATCH else 0.0) < b.wait:
		return Vector2(b.effort, 0)
	return Vector2.ZERO


func step(d: float) -> void:
	elapsed += d
	if elapsed >= duration:
		_next()
	var all_done := true
	for pid in men:
		var m: Man = men[pid]
		if m.bag.done:
			m.move(Vector2.ZERO, 0, 12, d)
			continue
		all_done = false
		var e := energy(pid)
		if e < 0:
			e = pilot(pid, d).x
		elif clock - float(_said[pid].at) > 0.26:
			e = 0.0
		if phase == WATCH and not m.bag.caught:
			# Require sustained motion, so one stale packet or a tremor is harmless.
			m.bag.noise = maxf(0, m.bag.noise + d * (1.0 if e > 0.15 else -2.0))
			if m.bag.noise >= 0.14:
				_caught(m)
		# A gentle shake is almost as fast as a vigorous one.
		var pace := pow(clampf((e - 0.055) / 0.36, 0.0, 1.0), 0.4)
		if phase != RUN:
			pace = 0
		m.move(Vector2.UP * pace, 0.69 + 0.035 * round_no, 13.0, d)
		m.position.z = minf(START, m.position.z)
		if m.position.z <= GOAL:
			_finish(m)
		else:
			gain[pid] = floori(40.0 * (START - m.position.z) / (START - GOAL))
	if all_done:
		completed += d


func _caught(m: Man) -> void:
	m.bag.caught = true
	m.bag.misses += 1
	count(m.pid, "caught")
	m.vel.z = 2.65
	m.dizzy = 0.85
	m.jump(3.2)
	puff(m.position, 15)
	Room.fx(m.pid, "vibrate", {"ms": 160})
	if surprise < 0.65:
		snd.play("ooh", -5.0, randf_range(0.9, 1.15))
		shake(0.17)
	surprise = 1.0


func _finish(m: Man) -> void:
	m.bag.done = true
	m.bag.time = round_sec - left
	m.position.z = GOAL
	m.vel = Vector3.ZERO
	m.face = 0.0
	m.jump(3.4)
	var bag: Node3D = m.bag.sack
	bag.reparent(m.tilt, false)
	bag.position = Vector3(0.36, 0.48, -0.38)
	bag.rotation.z = -0.42
	bag.scale = Vector3.ONE * 0.79
	puff(m.position, 18, 1, UI.HONEY)
	gain[m.pid] = 40
	award(m.pid, 5 + ceili(left))
	count(m.pid, "sacks")
	if m.bag.misses == 0:
		count(m.pid, "clean")
	if clock - cheer_at > 0.24:
		snd.play("cheer", -7.0)
		cheer_at = clock


func gone(pid: String) -> void:
	var sack: Node3D = men[pid].bag.sack
	sacks.erase(sack)
	sack.queue_free()


func over() -> bool:
	return completed > 1.25 or men.is_empty()


func row_text(pid: String) -> String:
	var b: Dictionary = men[pid].bag
	if b.done:
		return Locale.t("Am Sack in %.1f s") % b.time
	return Locale.t("%d %% geschafft") % roundi(gain[pid] * 2.5)


func honours() -> Array:
	return [["clean", "🤫", "Auf Samtpfoten", Locale.t("%s blieb %d-mal unentdeckt."), 1],
		["caught", "🔔", "Glöcklikönig", Locale.t("%s wurde %d-mal erwischt."), 2],
		["sacks", "🎁", "Sackprofi", Locale.t("%s holte %d Säcke."), 2]]


func draw(d: float) -> void:
	surprise = maxf(0.0, surprise - d)
	turn = move_toward(turn, 0.0 if phase == RUN else 1.0, d * (2.7 if phase == RUN else 1.23))
	chlaus.pose(smoothstep(0, 1, turn), clock, surprise, GREEN if phase == RUN else RED)


func settle() -> void:
	phase = WATCH
	frame(Vector3(0, 1.75, -5.4), 4.75, 17, 34)


func _signal_card() -> void:
	if not going:
		return
	var ci := hud.paint
	var run := phase == RUN
	var at := Vector2(ci.size.x * 0.5, ci.size.y - 84)
	var c := GREEN if run else RED
	var pulse := 1.0 + 0.1 * maxf(0, 1.0 - elapsed * 3)
	ci.draw_set_transform(at, 0, Vector2.ONE * pulse)
	ci.draw_style_box(UI.box(UI.NIGHT, 54, 0, false), Rect2(-220, -54, 440, 108))
	ci.draw_circle(Vector2(-157, 0), 42, c, true, -1, true)
	UI.draw_emoji(ci, "👣" if run else "🤫", Vector2(-157, 0), 59)
	ci.draw_string(UI.font(), Vector2(-115, 24), Locale.t("Lauf!") if run else Locale.t("Still!"), HORIZONTAL_ALIGNMENT_CENTER, 305, 78, c)
	ci.draw_set_transform(Vector2.ZERO)


func paint_step(h: Hud, ci: Control, i: int, t: float) -> void:
	var run := i == 0
	var shift := Vector2(10 * sin(15*t), 28 * sin(19*t)) if run else Vector2.ZERO
	h.draw_shaken_phone(ci, Vector2(354, 272), shift, not run)
	var p := Vector2(736 + (235 * fmod(t, 2.4) / 2.4 if run else 122), 485)
	h.draw_man(ci, p, UI.EMBER, 1.13, 0.13 * sin(9*t) if run else 0.0)
	UI.draw_emoji(ci, "🎁" if run else "🎅", Vector2(1200, 358), 205)
	UI.draw_emoji(ci, "👣" if run else "🔔", Vector2(p.x, 193), 80)
