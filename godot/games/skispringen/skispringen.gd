extends Game
## Skispringen: snowmen on skis, one after the other. Jerk the phone up to start,
## jerk it up again at the lip, then lean against the wind until the landing.
##
## Points per jump: metres plus three marks from the sheep. Two jumps each; with more
## than six players one each and then a final for the best three and the last one.
## The last round counts double.
##
## In the air the phone shows the view "steady", not "tilt": that one wants the phone
## turned sideways, which nobody can do in the moment after the jerk.

const Sim := preload("res://games/skispringen/sim.gd")
const Hill := preload("res://games/skispringen/hill.gd")
const Jumper := preload("res://games/skispringen/jumper.gd")
const Hud := preload("res://games/skispringen/hud.gd")
const HowTo := preload("res://games/skispringen/howto.gd")
const Sound := preload("res://assets/winter/audio.gd")

const CROWD := 6              # more players than this: final instead of a second round
const NUDGE_SEC := 9.0
const WAIT_SEC := 24.0        # then the snowman sets off alone
const WAIT_AGAIN_SEC := 9.0   # for somebody who slept through a turn already
const GONE_SEC := 5.0

signal tick(delta: float)

static var _taught := {}

enum Cam { INTRO, TOP, RUN, FLY, OUT, JURY, FINALE }

var hill: Hill
var hud: Hud
var snd: Sound
var sim := Sim.new()
var jumper: Jumper
var total := {}
var log_ := {}                # pid -> {best, falls, style}
var slept := {}
var turn := ""
var factor := 1
var best := 0.0

var _ready_go := false
var _air_view := false        # the phone already shows the balance view
var _x := 0.0
var _x_at := -10.0
var _zero := 0.0              # how the phone happened to be held after the jerk
var _zero_n := 0
var _zero_t := 0.0
var _skill := 0.5             # of a bot
var _bot_off := 0.0
var _playing := false         # still open for late guests
var _over := false
var _flags := 0
var _clock := 0.0
var _slow := 1.0
var _cam := Cam.INTRO
var _cam_t := 0.0
var _eye := Vector3.ZERO      # relative to the anchor
var _aim := Vector3.ZERO
var _fov := 45.0
var _snap := true
var _shake := 0.0


func start(p_players: Array[String]) -> void:
	super(p_players)
	hill = Hill.new()
	add_child(hill)
	hill.setup()
	for pid in players:
		_enter(pid)
	hud = Hud.new()
	add_child(hud)
	snd = Sound.new()
	add_child(snd)
	Room.reaction.connect(_on_cheer)
	_camera(0.0)
	_play()


func _enter(pid: String) -> void:
	total[pid] = 0
	slept[pid] = 0
	log_[pid] = {"best": 0.0, "falls": 0, "style": 0}
	hill.seat(pid, Room.color_of(pid))


# --- the evening's plan --------------------------------------------------------------------------

func _play() -> void:
	wait_all(Locale.t("Gleich geht's los"), "🎿")
	var info := Games.info("skispringen")
	hud.title(info.title, info.desc)
	await sleep(4.6)
	hud.clear_title()
	await _explain()
	_playing = true
	hud.build_table(players, 1 if players.size() > CROWD else 2)
	var crowd := players.size() > CROWD
	await _round(players, "")
	var last: Array[String] = _standing()
	if crowd and last.size() > 4:
		var four: Array[String] = [last[-1], last[2], last[1], last[0]]
		last = four
	else:
		last.reverse()        # the leader jumps last
	_playing = false
	factor = 2
	if Room.count_online() > 0:
		_cut(Cam.INTRO)
		hud.big(Locale.t("Finale") if crowd else Locale.t("Letzter Sprung"), Locale.t("Jetzt zählt alles doppelt!"))
		snd.play("cheer", -10.0)
		Sfx.play("finale", -4.0)
		wait_all(Locale.t("Finale!") if crowd else Locale.t("Letzter Sprung!"), "🏆")
		await sleep(2.8)
		if crowd:
			hud.big(Locale.t("Mit dabei"), Locale.t("Die besten drei und als Glückskind: %s") % Room.name_of(last[0]))
			await sleep(3.2)
		hud.clear_big()
	await _round(last, Locale.t("Doppelte Punkte!"))
	await _finale()


## Everybody in the list jumps once; guests who arrive meanwhile are appended to it.
func _round(who: Array[String], line: String) -> void:
	var done := {}
	while true:
		var next := ""
		for pid in who:
			if not done.has(pid) and not Room.p(pid).is_empty():
				next = pid
				break
		if next == "" or Room.count_online() == 0:
			return
		done[next] = true
		await _turn(next, line)


func _standing() -> Array[String]:
	var out: Array[String] = []
	for pid in players:
		if not Room.p(pid).is_empty():
			out.append(pid)
	out.sort_custom(func(a, b): return total[a] > total[b])
	return out


func _explain() -> void:
	if players.all(func(q): return _taught.has(q)):
		return
	var how: Control = hud.explain(HowTo)
	for i in HowTo.STEPS.size():
		if i > 0:
			how.show_step(i)
		snd.play("tick", -8.0)
		for q in players:
			show(q, {"kind": "wait", "title": Locale.t("So geht's"), "text": Locale.t(HowTo.STEPS[i][0]), "sub": Locale.t(HowTo.STEPS[i][1]), "emoji": HowTo.STEPS[i][2]})
		await sleep(4.4)
	hud.drop_explain()
	for q in players:
		_taught[q] = true


# --- one jump ------------------------------------------------------------------------------------

func _turn(pid: String, line: String) -> void:
	if is_instance_valid(jumper):
		jumper.queue_free()
	sim = Sim.new(0, 1.1 if factor == 2 else 1.0)
	jumper = Jumper.new()
	add_child(jumper)
	jumper.setup(hill, Room.color_of(pid))
	hill.lamps(-1)
	hill.clear_marks()
	turn = pid
	_ready_go = false
	_air_view = false
	_x = 0.0
	_slow = 1.0
	_skill = 0.35 + 0.6 * absf(sin(hash(pid) % 100))
	_bot_off = randfn(0.0, lerpf(0.25, 0.05, _skill))
	_cut(Cam.TOP)
	hud.active(pid)
	hud.turn(pid, line if line != "" else Locale.t("Reiss das Handy hoch: los geht's!"))
	for q in players:
		if q != pid:
			show(q, {"kind": "wait", "text": Locale.t("%s springt") % Room.name_of(pid), "sub": Locale.t("Feuert an!"), "emoji": "👀"})
	show(pid, {"kind": "motion", "mode": "yank", "title": Locale.t("Du bist dran"), "prompt": Locale.t("Handy hochreissen: los!"),
		"hint": Locale.t("Dann an der Kante nochmals. In der Luft: Handy aufrecht halten und sanft gegen den Wind kippen.")})
	Room.fx(pid, "vibrate", {"ms": 150})
	if not await _wait_go(pid):
		hud.clear_turn()
		hud.use_jump(pid)
		turn = ""
		if not Room.p(pid).is_empty():
			slept[pid] += 1
			hud.big(Locale.t("Kalte Füsse!"), Locale.t("%s setzt aus") % Room.name_of(pid))
			show(pid, {"kind": "wait", "text": Locale.t("Dein Sprung fiel aus"), "emoji": "🥶"})
			snd.play("aww", -10.0)
			await sleep(1.8)
			hud.clear_big()
		return
	await _inrun(pid)
	await _flight(pid)
	await _verdict(pid)
	hud.use_jump(pid)
	turn = ""


## True once the run may begin, false if the player is gone.
func _wait_go(pid: String) -> bool:
	var t := 0.0
	var gone := 0.0
	var nudged := false
	while not _ready_go:
		var d: float = await tick
		t += d
		gone = 0.0 if _online(pid) else gone + d
		if Room.p(pid).is_empty() or gone > GONE_SEC:
			return false
		if t > NUDGE_SEC and not nudged:
			nudged = true
			Room.fx(pid, "vibrate", {"ms": 350})
			hud.turn_line(Locale.t("Handy fest halten und kräftig hochreissen!"))
		if t > (WAIT_SEC if slept[pid] == 0 else WAIT_AGAIN_SEC):
			slept[pid] += 1
			hud.turn_line(Locale.t("Er fährt einfach schon mal los!"))
			return true
	slept[pid] = 0
	return true


func _ask_lip(pid: String) -> void:
	show(pid, {"kind": "motion", "mode": "yank", "title": Locale.t("Anlauf"), "prompt": Locale.t("An der Kante: hochreissen!"), "hint": Locale.t("Schau auf den Fernseher")})


func _inrun(pid: String) -> void:
	_ask_lip(pid)
	sim.start()
	_set_cam(Cam.RUN)
	snd.play("whoosh", -8.0, 0.8)
	hud.turn_line(Locale.t("An der Kante: Handy hochreissen!"))
	hud.show_lip(Room.color_of(pid))
	var lamp := -1
	while sim.state == Sim.RUNNING:
		await tick
		hud.lip.left = sim.to_lip()
		if _bot(pid) and sim.jerk == INF and -sim.to_lip() >= _bot_off + Sim.LAG:
			_jump(pid, 0.8)
		var now := 3 - ceili(sim.to_lip() / Hill.PULSE) if sim.state == Sim.RUNNING else 3
		if now > lamp and now >= 0:
			lamp = now
			hill.lamps(lamp)
			snd.play("tick" if lamp < 3 else "chime2", -5.0 if lamp < 3 else -8.0, 0.9 + 0.1 * lamp)
			if lamp < 3:
				Room.fx(pid, "vibrate", {"ms": 40})
		snd.bed("glide", linear_to_db(clampf(sim.vx / 22.0, 0.0, 1.0) * 0.6 + 0.0001), 0.6 + sim.vx * 0.035)
	if lamp < 3:
		hill.lamps(3)
		snd.play("chime2", -8.0, 1.2)


func _jump(pid: String, strength: float) -> void:
	if sim.jerk != INF:
		return
	if not sim.jump(strength):
		if sim.state == Sim.RUNNING:     # far too early: another try
			_ask_lip(pid)
		return
	print("[skispringen] jerk %+.2f s, strength %.2f" % [sim.jerk, strength])
	snd.play("whoosh", -5.0, 1.2)
	var q := Sim.timing(sim.jerk)
	if q > 0.88:
		hud.turn_line(Locale.t("Perfekt getroffen!"))
		snd.play("wow", -9.0)
		Room.fx(pid, "sound", {"name": "correct"})
	elif q > 0.7:
		hud.turn_line(Locale.t("Schön!"))
	else:
		hud.turn_line(Locale.t("Etwas früh") if sim.jerk < 0.0 else Locale.t("Etwas spät"))
	_ask_balance(pid)


func _ask_balance(pid: String) -> void:
	if _air_view:
		return
	_air_view = true
	_zero = 0.0
	_zero_n = 0
	_zero_t = _clock
	show(pid, {"kind": "motion", "mode": "steady", "title": Locale.t("Fliegen"), "prompt": Locale.t("Sanft gegen den Wind kippen"), "hint": Locale.t("Handy aufrecht halten, kleine Bewegungen")})


func _flight(pid: String) -> void:
	_set_cam(Cam.FLY)
	snd.bed("glide", -80.0)
	hud.hide_lip()
	hud.show_balance(Room.color_of(pid))
	var said := false
	var metres: Label = null
	var last := -1
	var oohed := false
	while sim.state == Sim.AIR:
		var d: float = await tick
		if sim.jerk == INF and _bot(pid) and sim.t >= _bot_off + Sim.LAG:
			_jump(pid, 0.8)
		if sim.t > Sim.LATE + Sim.LAG:
			_ask_balance(pid)
		if sim.t > 0.9 and not said:
			said = true
			hud.clear_turn()
			metres = hud.big("0 m", Locale.t("Gegen den Wind kippen!"))
		if metres:
			var m := int(Sim.metres(sim.s))
			if m != last:
				last = m
				metres.text = "%d m" % m
		if _bot(pid):
			sim.pilot(_skill, d)
		else:
			sim.steer = _x if _clock - _x_at < 0.8 else move_toward(sim.steer, 0.0, d * 2.0)
		if hud.balance:
			hud.balance.r = sim.r
			hud.balance.wind = sim.wind
		hill.blow(jumper.position + Vector3(0, 1, 0), sim.wind, sim.vx)
		snd.bed("wind", -20.0 + 13.0 * absf(sim.wind), 1.0 + 0.5 * absf(sim.wind))
		var high := sim.y - Sim.ground(sim.s)
		if sim.t > 1.0 and high < 3.2:     # the last moment gets time to breathe
			_slow = lerpf(_slow, 0.45, 1.0 - exp(-d * 9.0))
			if not oohed:
				oohed = true
				snd.play("ooh", -8.0)
	_slow = 1.0
	hill.blow(Vector3(0, -500, 0), 0.0, 0.0)
	snd.bed("wind", -24.0)
	hud.hide_balance()
	hud.clear_turn()


func _verdict(pid: String) -> void:
	_set_cam(Cam.OUT)
	var at := hill.at(sim.s, 0.0, 0.2)
	show(pid, {"kind": "wait", "text": Locale.t("Gelandet!") if not sim.crashed else Locale.t("Uiuiui!"), "sub": Locale.t("Was sagen die Schafe?"), "emoji": "🎿" if not sim.crashed else "☃️"})
	Room.fx(pid, "vibrate", {"ms": 400 if sim.crashed else 90})
	_shake = 1.0 if sim.crashed else 0.4
	hill.puff(at, 70 if sim.crashed else 34, 1.6 if sim.crashed else 1.0)
	log_[pid].best = maxf(log_[pid].best, sim.dist)
	hill.flag(sim.dist, Room.color_of(pid), _flags)
	_flags += 1
	var m := "%s m" % Hill.num(sim.dist)
	if sim.crashed:
		log_[pid].falls += 1
		jumper.fall_apart(sim)
		snd.play("snow", 0.0, 0.8)
		snd.play("thud", -3.0, 0.8)
		snd.play("wow", -7.0, 1.1)
		hud.big(m, Locale.t(["Der Kopf fährt schon mal vor!", "Puzzle mit fünf Teilen!", "Er rollt, er rollt, er rollt …", "Gleich ist er wieder ganz!"].pick_random()))
	else:
		snd.play("snow", -5.0, 1.1)
		snd.play("cheer" if sim.dist >= Sim.RECORD else "applause", -9.0)
		hud.big(m, Locale.t("Saubere Landung!") if sim.clean else Locale.t("Wacklig, aber er steht!"))
		for f: Node3D in hill.fans.values():
			hill.hop(f, 0.25 if sim.dist < Sim.RECORD else 0.45, 3)
	if sim.dist > best:
		best = sim.dist
		hill.best(best, Room.name_of(pid))
		hud.record("%s %s" % [m, Room.name_of(pid)])
		if _flags > 1:
			hud.big_sub(Locale.t("Neue Bestweite!"))
			snd.play("chime4", -6.0)
	var t := 0.0
	while t < (3.0 if sim.crashed else 2.3):
		t += await tick
		snd.bed("glide", linear_to_db(clampf(sim.vx / 25.0, 0.0, 1.0) * 0.5 + 0.0001) if not sim.crashed else -80.0, 0.5 + sim.vx * 0.04)
	snd.bed("glide", -80.0)
	if sim.crashed:
		jumper.whole()
		Sfx.play("pop", -4.0, 0.8)
		hud.big_sub(Locale.t("Zack, wieder ganz!"))
		await sleep(1.0)
	_cut(Cam.JURY)
	hud.big(m, Locale.t("Und die Noten?"))
	await sleep(0.45)
	var sum := 0
	for i in 3:
		sum += sim.marks[i]
		hill.mark(i, sim.marks[i])
		snd.play("chime%d" % clampi(1 + sim.marks[i] / 3, 1, 4), -7.0)
		hud.big_sub(Locale.t("Noten: +%d") % sum)
		await sleep(0.5)
	var got := sim.points() * factor
	if Room.p(pid).is_empty():     # removed meanwhile
		hud.clear_big()
		return
	total[pid] += got
	log_[pid].style = maxi(log_[pid].style, sum)
	var breakdown := Locale.t("%s + %d, doppelt!") if factor == 2 else Locale.t("%s + %d Noten")
	hud.big("+%d" % got, breakdown % [m, sum])
	if sum >= 27:
		snd.play("cheer", -9.0)
	hud.set_points(total)
	Room.send_standing(total, players)
	show(pid, {"kind": "result", "text": m, "sub": Locale.t("Noten: %d, %d, %d") % [sim.marks[0], sim.marks[1], sim.marks[2]], "points": got, "emoji": "☃️" if sim.crashed else ("🦅" if sim.dist >= Sim.RECORD else "🎿")})
	await sleep(1.8)
	hud.clear_big()


func _finale() -> void:
	turn = ""
	_over = true
	hud.active("")
	hud.chrome(false)
	hill.clear_marks()
	if is_instance_valid(jumper):
		jumper.queue_free()
		jumper = null
	var order := _standing()
	var rows := []
	for i in order.size():
		var pid: String = order[i]
		var rank := i + 1
		if i > 0 and total[pid] == total[order[i - 1]]:
			rank = rows[i - 1].rank
		rows.append({"pid": pid, "points": total[pid], "rank": rank, "note": Locale.t("bester Sprung %s m") % Hill.num(log_[pid].best) if log_[pid].best > 0.0 else Locale.t("warm geblieben")})
		var won: bool = rank == 1 and total[pid] > 0
		show(pid, {"kind": "result", "text": Locale.t("Gewonnen!") if won else Locale.t("Platz %d") % rank, "points": total[pid], "rank": rank, "emoji": "🏆" if won else "🎿"})
	var stars: Array[Node3D] = []
	for i in mini(3, rows.size()):
		var high: float = [1.3, 0.85, 0.5][i]
		var p := hill.at(Sim.END - 6.0, [-4.4, -2.0, -6.8][i])
		hill.box(Vector3(2.1, high, 2.0), hill.snow_mat(0.6, 0.5, 1.0), Transform3D(Basis.IDENTITY, p + Vector3(0, high * 0.5, 0)))
		stars.append(hill.snowman(p + Vector3(0, high, 0), PI, Room.color_of(rows[i].pid), 1.1))
	_cut(Cam.FINALE)
	if not rows.is_empty():
		hud.podium(rows)
	snd.play("win")
	snd.play("party", -4.0)
	for i in 5:
		await sleep(0.45 if i == 0 else 0.95)
		if not rows.is_empty():
			hill.firework(Vector3([-26, 14, -8, 24, -36][i], [22, 26, 32, 20, 28][i], -[20, 0, 30, 10, 40][i]), Room.color_of(rows[i % mini(rows.size(), 3)].pid))
			hill.hop(stars[0], 0.4, 3)
		snd.play("iceboom", -8.0, randf_range(1.1, 1.4))
	await sleep(2.6)
	finished.emit(_points(), _titles())


func _points() -> Dictionary:
	var out := {}
	for pid in _standing():
		out[pid] = total[pid]
	return out


func _titles() -> Array:
	var out := []
	for q: Array in [["best", "🦅", "Adler", "%s flog %s Meter weit", 60.0], ["falls", "☃️", "Rollender Schneeball", "%s zerfiel in Kugeln und lachte weiter (%s×)", 1.0], ["style", "🐑", "Liebling der Schafe", "%s bekam %s Punkte von den Schafen", 24.0]]:
		var top := ""
		for pid in _standing():
			if log_[pid][q[0]] >= q[4] and (top == "" or log_[pid][q[0]] > log_[top][q[0]]):
				top = pid
		if top != "" and not out.any(func(l): return l.pid == top):
			out.append(title_for(top, q[1], q[2], Locale.t(q[3]) % [Room.name_of(top), Hill.num(log_[top][q[0]])]))
	return out


func abort() -> void:
	finished.emit(_points(), [])


# --- phones --------------------------------------------------------------------------------------

func _bot(pid: String) -> bool:
	return Bots.is_bot(pid)


func _online(pid: String) -> bool:
	return Room.p(pid).get("online", false)


static func _num(v: Variant, lo: float, fallback: float) -> float:
	if (v is float or v is int) and is_finite(float(v)):
		return clampf(float(v), lo, 1.0)
	return fallback


func on_input(pid: String, value: Variant, view: Dictionary) -> void:
	if pid != turn or view.get("mode", "") != "yank":
		return
	if sim.state == Sim.READY:
		_ready_go = true
	elif not _bot(pid):      # bots answer at random; they jump in _inrun instead
		_jump(pid, _num(value.get("strength"), 0.0, 0.6) if value is Dictionary else 0.6)


func on_motion(pid: String, data: Dictionary) -> void:
	if pid != turn or not _air_view or not data.has("x"):
		return
	var x := _num(data.x, -1.0, 0.0)
	if x == 0.0 and _zero_n == 0:     # no reading yet
		return
	# However the phone is held after the jerk counts as upright, within reason.
	if _clock - _zero_t < 0.6 or _zero_n < 4:
		_zero_n += 1
		_zero += (clampf(x, -0.25, 0.25) - _zero) / _zero_n
	_x = clampf(x - _zero, -1.0, 1.0)
	_x_at = _clock


func on_player_joined(pid: String) -> void:
	if players.has(pid):
		return
	if not _playing or _over or players.size() >= Room.MAX_SEATS + 4:
		show(pid, {"kind": "wait", "text": Locale.t("Nächstes Spiel bist du dabei"), "emoji": "👋"})
		return
	players.append(pid)
	_enter(pid)
	hud.build_table(players, 1 if players.size() > CROWD else 2)
	hud.set_points(total)
	hud.record("%s m" % Hill.num(best) if best > 0.0 else "–")
	show(pid, {"kind": "wait", "text": Locale.t("Schön, bist du da!"), "sub": Locale.t("Du kommst noch dran."), "emoji": "👋"})


func _on_cheer(pid: String, _emoji: String) -> void:
	if hill.fans.has(pid):
		hill.hop(hill.fans[pid], 0.3, 1)


# --- frame ---------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if hill == null or hud == null:
		return
	var d := minf(delta, 0.1)
	_clock += d
	sim.step(d * _slow)
	if is_instance_valid(jumper):
		jumper.pose(sim, d * _slow)
	_camera(d)
	tick.emit(d)


## Waits game seconds. Uses our own signal so a freed game never resumes.
func sleep(sec: float) -> void:
	var t := 0.0
	while t < sec:
		t += await tick


func _set_cam(c: Cam) -> void:
	_cam = c
	_cam_t = 0.0


func _cut(c: Cam) -> void:
	_set_cam(c)
	_snap = true


## The camera keeps its place relative to an anchor, so the ride itself never lags.
func _camera(d: float) -> void:
	_cam_t += d
	var on := Vector3.ZERO
	if _cam in [Cam.TOP, Cam.RUN, Cam.FLY, Cam.OUT] and is_instance_valid(jumper):
		on = jumper.focus()
	var p := Vector3.ZERO
	var l := Vector3.ZERO
	var fov := 45.0
	var rate := 2.4
	var breathe := Vector3(sin(_clock * 0.5) * 0.15, sin(_clock * 0.7) * 0.08, 0)
	match _cam:
		Cam.INTRO:       # up from the valley, along the flight, to the top
			var u := smoothstep(0.0, 1.0, clampf(_cam_t / 5.4, 0.0, 1.0))
			p = hill.at(168.0, 5.0, 4.0).lerp(Vector3(17.0, 12.0, -14.0), u) + Vector3(sin(u * PI) * 16.0, sin(u * PI) * 12.0, 0)
			l = Vector3(-4.0, -28.0, -70.0).lerp(Vector3(-1.0, 6.0, 22.0), u)
			fov = 52.0
			rate = 60.0
		Cam.TOP:
			p = Vector3(4.2, 4.7, 5.2) + breathe
			l = Vector3(-3.0, -2.4, -9.0)
			fov = 50.0
		Cam.RUN:         # beside him, the lip comes into the picture from the right
			var u := smoothstep(1.6, 0.4, sim.to_lip())
			p = Vector3(lerpf(6.5, 11.0, u), lerpf(3.4, 2.6, u), lerpf(4.5, -2.0, u))
			l = Vector3(0, lerpf(0.0, 0.2, u), lerpf(-2.6, -4.0, u))
			fov = 50.0 + sim.vx * 0.4
			rate = 3.0
		Cam.FLY:         # from the side, with the ground below in the picture
			var high := sim.y - Sim.ground(sim.s)
			p = Vector3(9.6 + high * 0.5, 1.4 + high * 0.10, -2.4)
			l = Vector3(0, 0.2 - high * 0.22, -2.6 - high * 0.12)
			fov = 48.0
			rate = 2.8
		Cam.OUT:
			p = Vector3(9.5, 3.0, -7.5)
			l = Vector3(0, 0.8, 0.5)
			fov = 46.0
			rate = 2.6
		Cam.JURY:
			p = hill.at(Hill.JUDGES - 11.0, 0.8, 2.9) + breathe * 0.5
			l = hill.at(Hill.JUDGES, 0.2, 2.5)
			fov = 48.0
			rate = 60.0
		Cam.FINALE:
			p = hill.at(Sim.END + 5.0, 0.4, 2.2) + Vector3(sin(_cam_t * 0.12) * 1.2, _cam_t * 0.05, 0)
			l = hill.at(Sim.END - 6.0, -0.6, 4.2)
			fov = 58.0
			rate = 60.0
	var k := 1.0 if _snap else 1.0 - exp(-d * rate)
	_snap = false
	_eye = _eye.lerp(p, k)
	_aim = _aim.lerp(l, k)
	_fov = lerpf(_fov, fov, k)
	_shake = move_toward(_shake, 0.0, d * 1.6)
	var sh := Vector3(0, sin(_clock * 71.0), sin(_clock * 83.0 + 2.0)) * _shake * _shake * 0.18
	var eye := on + _eye
	eye.y = maxf(eye.y, hill.height(-eye.z, eye.x) + 1.3)
	hill.cam.position = eye + sh
	hill.cam.look_at(on + _aim + sh * 0.5)
	hill.cam.fov = _fov
	hill.focus(30.0, 6.0)
