extends Game
## Base for games where everybody moves a snowman at once: title, explanation, countdown,
## rounds with a clock, live points, table, titles, phones coming and going. A game sets
## the variables in _init() and overrides the functions marked "override".

const Lake := preload("res://assets/winter/lake.gd")
const Sound := preload("res://assets/winter/audio.gd")
const Hud := preload("res://scenes/kit/arcade_hud.gd")
const Man := preload("res://scenes/kit/man.gd")

signal tick(delta: float)

static var _taught := {}       # game title + pid

# --- set these in _init() ---
var title := ""
var slogan := ""               # one line under the title
var emoji := "⛄"
var steps: Array = []          # [heading, one short line, emoji for the phone]
var rounds: Array = []         # [name, line under it] per round; the last counts double
var round_sec := 45.0          # clock; < 0 = no clock, over() decides
var last_double := true
var clearing := Vector4(0, 0, 12, 0)   # x, z, radius of the swept ice
var phone := {"kind": "motion", "mode": "stick", "prompt": Locale.t("Lauf!")}  # view during a round
var music := "music_schoggi"

# --- use these ---
var lake: Lake
var hud: Hud
var snd: Sound
var men := {}                  # pid -> Man, for everybody in this round
var total := {}                # pid -> points of finished rounds
var gain := {}                 # pid -> points of the running round, before doubling
var log_ := {}                 # pid -> {anything: count}, for lines()
var round_no := 0
var factor := 1
var going := false             # the round is running
var left := 0.0                # seconds left
var clock := 0.0
var _said := {}                # pid -> {x, y, e, at}
var _shake := 0.0
var _eye := Vector3(0, 9, 12)
var _look := Vector3.ZERO
var _snap := true
var _scored := true


# --- override -------------------------------------------------------------------------------

## Build the place, once. `lake` is ready.
func build() -> void: pass
## Put everybody at the start of round i (men are fresh and visible) and reset things.
func line_up(_i: int) -> void: pass
## One step of the game while `going`; move the men here.
func step(_d: float) -> void: pass
## Every frame, also between rounds (props that move). Men not moved in step() still breathe.
func draw(_d: float) -> void: pass
## True ends the round before the clock does.
func over() -> bool: return false
## Somebody tapped the big button.
func pressed(_pid: String) -> void: pass
## What a bot (or a phone that went silent) does: the stick, length 0..1. May call pressed().
func pilot(_pid: String, _d: float) -> Vector2: return Vector2.ZERO
## Text for the table after a round, e.g. "3-mal geschubst".
func row_text(_pid: String) -> String: return ""
## Points for the end of a round (places and so on); called once, add to `gain`.
func settle() -> void: pass
## Titles for the end screen: [[key in log_, emoji, title, "%s … %d …", at least], ...]
func honours() -> Array: return []
## Draw step i of the explanation, see arcade_hud.gd (draw_man, draw_stick_phone …).
func paint_step(_h: Hud, _ci: Control, _i: int, _t: float) -> void: pass


# --- use --------------------------------------------------------------------------------------

## Points now, with a "+n" over the snowman and a buzz on the phone.
func award(pid: String, n: int, at := Vector3.INF) -> void:
	if not gain.has(pid) or n == 0:
		return
	gain[pid] = maxi(0, gain[pid] + n) if n < 0 else gain[pid] + n
	if at == Vector3.INF and men.has(pid):
		at = men[pid].position + Vector3(0, 2.2, 0)
	if at != Vector3.INF:
		hud.pop(at, "%+d" % (n * factor), UI.HONEY if n > 0 else UI.EMBER)
	Room.fx(pid, "vibrate", {"ms": 40 if n > 0 else 250})


func count(pid: String, key: String, n := 1) -> void:
	if log_.has(pid):
		log_[pid][key] = log_[pid].get(key, 0) + n


func shake(k := 0.35) -> void:
	_shake = maxf(_shake, k)


## Stick of a player, or what pilot() says for bots and silent phones. x right, y towards the camera.
func stick(pid: String, d: float) -> Vector2:
	var s: Dictionary = _said.get(pid, {})
	if Bots.is_bot(pid) or clock - float(s.get("at", -99.0)) > 1.5:
		return pilot(pid, d).limit_length(1.0)
	return Vector2(s.x, s.y)


## How much a player moves the phone (mode "run"), 0..1; -1 for bots and silent phones.
func energy(pid: String) -> float:
	var s: Dictionary = _said.get(pid, {})
	return -1.0 if Bots.is_bot(pid) or clock - float(s.get("at", -99.0)) > 1.5 else float(s.e)


## Camera that keeps everything within `radius` of `at` in the picture. pitch in degrees
## (90 = from straight above). Call it every frame or once; it glides there.
func frame(at: Vector3, radius: float, pitch := 30.0, fov := 38.0) -> void:
	lake.cam.fov = fov
	var far := radius / tan(deg_to_rad(fov / 2.0)) * 1.06
	var a := deg_to_rad(pitch)
	_look = at
	_eye = at + Vector3(0, sin(a), cos(a)) * far


func cut() -> void:            # jump there instead of gliding
	_snap = true


func puff(at: Vector3, amount := 26, power := 1.0, color := Color(0.95, 0.97, 1.0, 0.85)) -> void:
	var p := CPUParticles3D.new()
	p.mesh = lake.particle_quad(0.34, color)
	p.amount = amount
	p.one_shot = true
	p.explosiveness = 0.95
	p.lifetime = 0.8
	p.direction = Vector3.UP
	p.spread = 75.0
	p.initial_velocity_min = 1.5 * power
	p.initial_velocity_max = 5.0 * power
	p.gravity = Vector3(0, -8, 0)
	p.scale_amount_min = 0.3
	p.scale_amount_max = 1.2
	p.position = at
	lake.add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)


func sleep(sec: float) -> void:
	var t := 0.0
	while t < sec:
		t += await tick


## Players still in the room (not kicked), in seat order.
func here() -> Array:
	return players.filter(func(p): return not Room.p(p).is_empty())


func live() -> Dictionary:
	var out := {}
	for pid in players:
		out[pid] = int(total.get(pid, 0)) + (0 if _scored else int(gain.get(pid, 0)) * factor)
	return out


# --- flow ---------------------------------------------------------------------------------------

func start(p_players: Array[String]) -> void:
	super(p_players)
	for pid in players:
		_enter(pid)
	lake = Lake.new()
	add_child(lake)
	lake.setup(false, clearing)
	hud = Hud.new()
	hud.game = self
	add_child(hud)
	snd = Sound.new()
	add_child(snd)
	build()
	_play()


func _enter(pid: String) -> void:
	total[pid] = 0
	log_[pid] = {}


## Games with live practice can keep that step on repeat plays.
func teach(i: int, replay: bool) -> void:
	if replay:
		return
	hud.explain(i)
	snd.play("tick", -8.0)
	show_all({"kind": "wait", "title": Locale.t("So geht's"), "text": steps[i][0], "sub": steps[i][1], "emoji": steps[i][2]})
	await sleep(4.0)


func _play() -> void:
	_ready_round(0)
	show_all({"kind": "wait", "title": title, "text": Locale.t("Gleich geht's los"), "emoji": emoji})
	hud.board = false
	await sleep(0.4)
	hud.big(title, slogan)
	await sleep(3.6)
	hud.big("")
	var replay := players.all(func(q): return _taught.has(title + q))
	for i in steps.size():
		await teach(i, replay)
	hud.explain(-1)
	for q in players:
		_taught[title + q] = true
	hud.board = true
	for i in rounds.size():
		if i > 0:
			_ready_round(i)
		await _round(i)
		if Room.count_online() == 0:
			break
	finished.emit(total, _lines())


func _ready_round(i: int) -> void:
	round_no = i
	factor = 2 if last_double and i == rounds.size() - 1 else 1
	left = round_sec
	_scored = false
	gain.clear()
	for m in men.values():
		m.queue_free()
	men.clear()
	for pid in here():
		gain[pid] = 0
		var m := Man.new()
		lake.add_child(m)
		m.setup(lake, pid, Room.color_of(pid))
		men[pid] = m
	_snap = true
	line_up(i)


func _round(i: int) -> void:
	hud.big(rounds[i][0], Locale.t("Letzte Runde: alles zählt doppelt!") if factor == 2 else rounds[i][1])
	_said.clear()
	for pid in men:
		show(pid, phone_for(pid))
	Sfx.play("finale" if factor == 2 else "reveal", -4.0)
	await sleep(3.0)
	for s in ["3", "2", "1"]:
		hud.big(s)
		Sfx.play("count")
		await sleep(0.8)
	hud.big(Locale.t("Los!"))
	Sfx.music(music)
	going = true
	for pid in men:
		Room.fx(pid, "vibrate", {"ms": 150})
	var t := 0.0
	var beep := 6
	while (round_sec < 0.0 or left > 0.0) and not over() and t < 240.0:
		var d: float = await tick
		t += d
		left = maxf(0.0, left - d) if round_sec >= 0.0 else -1.0
		if t > 0.9 and t - d <= 0.9:
			hud.big("")
		if round_sec >= 0.0 and ceili(left) < beep and left > 0.0:
			beep = ceili(left)
			Sfx.play("tick", -4.0)
			Sfx.tempo(1.2, 0.3)
		if Room.count_online() == 0:
			break
	going = false
	Sfx.play("whoosh", -6.0)
	hud.big(Locale.t("Schluss!"))
	settle()
	await sleep(1.3)
	hud.big("")
	await _result(i)


## View on the phone during a round. Override for roles.
func phone_for(_pid: String) -> Dictionary:
	return phone.duplicate(true)


func _result(i: int) -> void:
	var ids := here().filter(func(p): return gain.has(p))
	ids.sort_custom(func(a, b): return gain[a] > gain[b] if gain[a] != gain[b] else Room.p(a).seat < Room.p(b).seat)
	var rows := []
	var place := 0
	for index in ids.size():
		var pid: String = ids[index]
		if index == 0 or gain[pid] != gain[ids[index - 1]]:
			place = index + 1
		rows.append({"pid": pid, "place": place, "text": row_text(pid), "points": gain[pid] * factor})
	for row in rows:
		var pid: String = row.pid
		total[pid] = total.get(pid, 0) + row.points
		var won: bool = row.place == 1 and row.points > 0
		var verdict := Locale.t("Gewonnen!") if won else Locale.t("%d. Platz") % row.place
		if row.place == 1 and not won:
			verdict = Locale.t("Keine Punkte")
		show(pid, {"kind": "result", "text": verdict, "sub": row.text, "points": row.points, "emoji": "🏆" if won else emoji})
		if won and men.has(pid):
			lake.hop(men[pid].body, 0.35, 5)
			lake.firework(men[pid].position + Vector3(randf_range(-6, 6), 15, -16), Room.color_of(pid))
	_scored = true
	hud.table(rows)
	Room.send_standing(total, players)
	Sfx.stop_music()
	snd.play("win" if i == rounds.size() - 1 else "applause", -5.0)
	await sleep(5.0)
	hud.table([])


func abort() -> void:
	finished.emit(live(), _lines())


func _lines() -> Array:
	var out := []
	for q: Array in honours():
		var best := ""
		for pid in log_:
			var n: int = log_[pid].get(q[0], 0)
			if pid in players and n >= q[4] and (best == "" or n > log_[best].get(q[0], 0)):
				best = pid
		if best != "" and not out.any(func(l): return l.pid == best):
			out.append(title_for(best, q[1], q[2], q[3] % [Room.name_of(best), log_[best][q[0]]]))
	return out


# --- phones ---------------------------------------------------------------------------------------

func on_motion(pid: String, d: Dictionary) -> void:
	var num := func(k: String) -> float: return clampf(float(d[k]), -1.0, 1.0) if d.get(k) is float or d.get(k) is int else 0.0
	_said[pid] = {"x": num.call("x"), "y": num.call("y"), "e": num.call("e"), "at": clock}


func on_input(pid: String, value: Variant, view: Dictionary) -> void:
	if going and men.has(pid) and view.get("kind", "") == "motion" and value is String and value == "boost":
		pressed(pid)


func on_player_joined(pid: String) -> void:
	if pid in players:
		return
	players.append(pid)
	_enter(pid)
	show(pid, {"kind": "wait", "text": Locale.t("Schön, bist du da!"), "sub": Locale.t("Bei der nächsten Runde bist du dabei."), "emoji": "👋"})


func on_player_left(pid: String) -> void:
	if not Room.p(pid).is_empty():
		return                     # asleep: pilot() takes over, the seat stays
	players.erase(pid)
	total.erase(pid)
	gain.erase(pid)
	if men.has(pid):
		gone(pid)
		men[pid].queue_free()
		men.erase(pid)


## A player was removed for good in the middle of a round; men[pid] still exists.
func gone(_pid: String) -> void: pass


# --- frame -----------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if lake == null:
		return
	var d := minf(delta, 0.05)
	clock += d
	if going:
		step(d)
	else:
		for m in men.values():
			m.vel *= exp(-4.0 * d)
			m.animate(d)
	draw(d)
	var k := 1.0 if _snap else 1.0 - exp(-3.0 * d)
	var cam: Camera3D = lake.cam
	if _snap:
		cam.position = _eye
		cam.set_meta("look", _look)
	_snap = false
	var look: Vector3 = cam.get_meta("look", _look).lerp(_look, k)
	cam.set_meta("look", look)
	cam.position = cam.position.lerp(_eye, k)
	cam.look_at(look)
	_shake = maxf(0.0, _shake - d)
	cam.h_offset = sin(clock * 71.0) * _shake * 0.35
	cam.v_offset = sin(clock * 57.0) * _shake * 0.35
	lake.focus(cam.position.distance_to(look), 1.6)
	tick.emit(d)
