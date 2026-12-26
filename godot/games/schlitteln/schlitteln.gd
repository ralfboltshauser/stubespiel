extends Game
## Schlitteln.  Everybody races down the mountain at once and only has to steer
## (phone like a wheel). Driving into somebody's side shoves them, off the run into
## the deep snow if the edge is near. The one button throws a snowball at whoever
## is next in front. Three runs, the last at night and for double points. Nobody
## drops out.
##
## Points per run: 10 for the first, 8, 7, 6 … at least 1, 1 for each Guetzli and
## 2 for everybody shoved off the run.

const Course := preload("res://games/schlitteln/course.gd")
const Sim := preload("res://games/schlitteln/sim.gd")
const Slope := preload("res://games/schlitteln/slope.gd")
const Hud := preload("res://games/schlitteln/hud.gd")
const Sound := preload("res://assets/winter/audio.gd")
const RUNS := [["Familienpiste", 0.0], ["Schafweide", 0.35], ["Nachtabfahrt", 1.0]]
const SHOVE := 2         # points for shoving somebody off the run
const WAIT_SEC := 9.0    # for the last ones after the first is home
const LONGEST := 90.0

signal tick(delta: float)

static var _taught := {}

var slope: Slope
var hud: Hud
var snd: Sound
var sim := Sim.new()
var total := {}
var log_ := {}           # pid -> {hits, crashes, cookies, wins}
var factor := 1
var _sleds := {}         # pid -> Node3D
var _balls: Array[Node3D] = []
var _x := {}             # pid -> {x, at}: the last word from the phone
var _clock := 0.0
var _fly := true
var _eye := Vector3.ZERO
var _look := Vector3.ZERO
var _snap := true
var _scored := true      # this run is already in `total`
var _shake := 0.0


func start(p_players: Array[String]) -> void:
	super(p_players)
	for pid in players:
		_enter(pid)
	slope = Slope.new()
	add_child(slope)
	slope.setup()
	hud = Hud.new()
	hud.game = self
	add_child(hud)
	snd = Sound.new()
	add_child(snd)
	sim.event.connect(_on_event)
	_play()


func _enter(pid: String) -> void:
	total[pid] = 0
	log_[pid] = {"hits": 0, "crashes": 0, "cookies": 0, "wins": 0, "shoves": 0, "drops": 0}


func _play() -> void:
	var title: String = Games.info("schlitteln").title
	show_all({"kind": "wait", "title": title, "text": Locale.t("Gleich geht's los"), "emoji": "🛷"})
	_line_up(0)
	await sleep(0.4)
	hud.big(title, Locale.t("Alle zusammen den Berg hinunter!"))
	await sleep(4.0)
	hud.big("")
	if not players.all(func(q): return _taught.has(q)):
		for i in ([0, 3] if players.size() == 1 else [0, 3, 1, 2]):
			hud.explain(i)
			snd.play("tick", -8.0)
			show_all({"kind": "wait", "title": Locale.t("So geht's"), "text": Locale.t(Hud.STEPS[i][0]), "sub": Locale.t(Hud.STEPS[i][1]), "emoji": Hud.STEPS[i][2]})
			await sleep(3.3)
		hud.explain(-1)
		for q in players:
			_taught[q] = true
	for i in RUNS.size():
		if i > 0:
			_line_up(i)
		await _race(i)
		if Room.count_online() == 0:
			break
	finished.emit(total, end_lines())


# --- a run ------------------------------------------------------------------------------------

func _line_up(i: int) -> void:
	factor = 2 if i == RUNS.size() - 1 else 1
	var seed_ := randi()
	var course := Course.new(seed_, i)
	slope.build(course, seed_)
	slope.mood(RUNS[i][1])
	var here := players.filter(func(p): return not Room.p(p).is_empty())
	sim.setup(course, here)
	for pid in _sleds.keys():
		if pid not in here:
			_sleds[pid].queue_free()
			_sleds.erase(pid)
	for pid in here:
		if not _sleds.has(pid):
			_sleds[pid] = slope.sledge(Room.color_of(pid))
	for b in _balls:
		b.queue_free()
	_balls.clear()
	_scored = false
	_snap = true
	_draw_all(0.0)


func _race(i: int) -> void:
	_fly = false
	hud.racing = true
	hud.big(Locale.t(RUNS[i][0]), Locale.t("Letzte Fahrt: alles zählt doppelt!") if factor == 2 else Locale.t("%d. Fahrt") % (i + 1))
	for pid in sim.r:
		_x.erase(pid)
		show(pid, {"kind": "motion", "mode": "tilt", "prompt": Locale.t("Lenk deinen Schlitten"), "hint": Locale.t("Dreh das Handy quer und halte es wie ein Lenkrad."),
			"button": {"label": Locale.t("Schub") if sim.r.size() == 1 else Locale.t("Schneeball"), "emoji": "🚀" if sim.r.size() == 1 else "❄️", "wait": Sim.BALL_WAIT + 0.15}})
	Sfx.play("finale" if factor == 2 else "reveal", -4.0)
	await sleep(4.2 if i == 0 else 3.0)
	for s in ["3", "2", "1"]:
		hud.big(s)
		Sfx.play("count")
		await sleep(0.85)
	hud.big(Locale.t("Los!"))
	Sfx.music("music_schoggi")
	Sfx.tempo(1.25, 0.1)
	snd.play("cheer", -10.0)
	sim.going = true
	for pid in sim.r:
		Room.fx(pid, "vibrate", {"ms": 150})
	var t := 0.0
	while t < LONGEST:
		t += await tick
		if t > 1.2 and t < 1.4:
			hud.big("")
		if Room.count_online() == 0:
			break
		if sim.first_home >= 0.0 and (sim.places.size() == sim.r.size() or sim.t - sim.first_home > WAIT_SEC):
			break
	await sleep(1.0)
	await _result(i)


func place_points(rank: int) -> int:
	return 10 if rank == 0 else maxi(1, 9 - rank)


## Points if the run ended now; for the board at the side.
func live() -> Dictionary:
	var out := {}
	for pid in players:
		out[pid] = total.get(pid, 0)
		if not _scored and sim.r.has(pid):
			var p: Dictionary = sim.r[pid]
			out[pid] += (p.cookies + p.shoves * SHOVE) * factor
			if p.home >= 0.0:
				out[pid] += place_points(sim.order().find(pid)) * factor
	return out


func _result(i: int) -> void:
	var order := sim.order().filter(func(pid): return pid in players)
	var rows := []
	for k in order.size():
		var pid: String = order[k]
		var p: Dictionary = sim.r[pid]
		var n: int = (place_points(k) + p.cookies + p.shoves * SHOVE) * factor
		var time := "%.1f s" % p.home
		if Locale.code in ["fr", "it", "es"]:
			time = time.replace(".", ",")
		rows.append({"pid": pid, "text": time if p.home >= 0.0 else Locale.t("unterwegs"), "cookies": p.cookies, "shoves": p.shoves, "points": n})
		total[pid] = total.get(pid, 0) + n
		log_[pid].cookies += p.cookies
		log_[pid].hits += p.hits
		log_[pid].shoves += p.shoves
		log_[pid].drops += p.drops
		log_[pid].wins += 1 if k == 0 else 0
		show(pid, {
			"kind": "result",
			"text": Locale.t("Gewonnen!") if k == 0 else Locale.t("%d. Platz") % (k + 1),
			"sub": Locale.t("%d Guetzli, %d-mal geschubst") % [p.cookies, p.shoves] if p.shoves > 0 else Locale.t("%d Guetzli gesammelt") % p.cookies,
			"points": n, "emoji": "🏆" if k == 0 else "🛷"
		})
	_scored = true
	sim.going = false
	hud.racing = false
	hud.big("")
	hud.table(rows)
	Room.send_standing(total, players)
	Sfx.stop_music()
	snd.play("win" if i == RUNS.size() - 1 else "applause", -5.0)
	await sleep(5.5)
	hud.table([])


func abort() -> void:
	finished.emit(live(), end_lines())


func end_lines() -> Array:
	var out := []
	for q: Array in [["shoves", "💥", "Pistenrowdy", "%s schubste %d-mal jemanden in den Schnee", 2], ["drops", "⛄", "Tiefschneeprofi", "%s landete %d-mal im Tiefschnee", 3], ["hits", "❄️", "Schneeballkanone", "%s traf %d-mal", 3], ["cookies", "🍪", "Guetzlimonster", "%s sammelte %d Guetzli", 4], ["crashes", "🌲", "Tannenfreund", "%s umarmte %d Hindernisse", 3]]:
		var best := ""
		for pid in log_:
			if pid in players and log_[pid][q[0]] >= q[4] and (best == "" or log_[pid][q[0]] > log_[best][q[0]]):
				best = pid
		if best != "" and not out.any(func(l): return l.pid == best):
			out.append(title_for(best, q[1], q[2], Locale.t(q[3]) % [Room.name_of(best), log_[best][q[0]]]))
	return out


# --- phones --------------------------------------------------------------------------------------

func on_motion(pid: String, d: Dictionary) -> void:
	if d.get("x") is float or d.get("x") is int:
		_x[pid] = {"x": clampf(float(d.x), -1.0, 1.0), "at": _clock}


func on_input(pid: String, value: Variant, view: Dictionary) -> void:
	if view.get("mode", "") == "tilt" and value is String and value == "boost":
		sim.throw(pid)


func on_player_joined(pid: String) -> void:
	if pid in players:
		return
	players.append(pid)
	_enter(pid)
	show(pid, {"kind": "wait", "text": Locale.t("Schön, bist du da!"), "sub": Locale.t("Bei der nächsten Fahrt bist du dabei."), "emoji": "👋"})


func on_player_left(pid: String) -> void:
	if Room.p(pid).is_empty():
		players.erase(pid)
		total.erase(pid)


# --- what happens ------------------------------------------------------------------------------

func _on_event(kind: String, pid: String, at: Vector3, other: String) -> void:
	match kind:
		"crash":
			log_[pid].crashes += 1
			slope.puff(at, 34, 1.2)
			snd.play("snow", -5.0, randf_range(0.9, 1.1))
			snd.play("ooh" if other != "sheep" else "wow", -13.0, randf_range(0.95, 1.15))
			Room.fx(pid, "vibrate", {"ms": 350})
			_shake = 0.4
		"hit":
			slope.puff(at, 26, 0.9)
			snd.play("thud", -7.0, 1.3)
			Room.fx(pid, "vibrate", {"ms": 220})
			Room.fx(pid, "flash", {"color": "#dcebf1"})
			Room.fx(other, "sound", {"name": "correct"})
		"ram", "clash":
			slope.puff(at, 20, 1.0)
			snd.play("thud", -5.0, randf_range(0.95, 1.15))
			snd.play("clack%d" % randi_range(1, 3), -9.0, 0.7)
			Room.fx(pid, "vibrate", {"ms": 260})
			Room.fx(other, "vibrate", {"ms": 90})
			_shake = maxf(_shake, 0.28)
		"out":
			slope.puff(at, 30, 1.2)
			snd.play("whoosh", -7.0, 0.7)
			snd.play("wow", -8.0, randf_range(0.95, 1.1))
			Room.fx(pid, "vibrate", {"ms": 500})
			if not Room.p(other).is_empty():
				hud.news(other, pid, SHOVE * factor)
				Room.fx(other, "sound", {"name": "correct"})
		"stuck":
			slope.puff(at, 44, 1.5)
			snd.play("snow", -3.0, 0.75)
			_shake = maxf(_shake, 0.35)
		"back":
			slope.puff(at, 16, 0.7)
			Sfx.play("pop", -8.0, 0.8)
			Room.fx(pid, "vibrate", {"ms": 80})
		"splash":
			slope.puff(at, 14, 0.6)
			snd.play("snow", -16.0, 1.3)
		"throw":
			snd.play("whoosh", -15.0, 1.4)
		"cookie":
			Sfx.play("pop", -7.0, 1.1 + 0.12 * (sim.r[pid].cookies % 4))
			hud.reward(pid, "+%d" % factor)
			Room.fx(pid, "vibrate", {"ms": 30})
		"boost":
			hud.reward(pid, Locale.t("Turbo!"))
			snd.play("whoosh", -9.0, 1.1)
			Room.fx(pid, "vibrate", {"ms": 80})
		"jump":
			snd.play("whoosh", -11.0, 0.8)
		"land":
			hud.reward(pid, Locale.t("Turbo!"))
			slope.puff(at, 18, 0.7)
			snd.play("thud", -14.0, 0.8)
		"bump":
			snd.play("clack%d" % randi_range(1, 3), -13.0, 0.8)
			Room.fx(pid, "vibrate", {"ms": 50})
			Room.fx(other, "vibrate", {"ms": 50})
		"home":
			var k := sim.places.size()
			if k == 1:
				hud.finish(Room.name_of(pid))
				Sfx.play("fanfare", -4.0)
				for q in 3:
					slope.firework(sim.course.at(Course.LONG + 90.0, sim.course.middle(Course.LONG) + (q - 1) * 24.0, 32.0 + q * 3.0), Room.color_of(pid))
			else:
				Sfx.play("lead", -9.0)
			show(pid, {"kind": "wait", "text": Locale.t("Im Ziel!"), "sub": Locale.t("Du bist Erste oder Erster!") if k == 1 else Locale.t("Du bist auf Platz %d") % k, "emoji": "🏁"})


# --- frame ---------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if slope == null or sim.course == null:
		return
	var d := minf(delta, 0.05)
	_clock += d
	for pid in sim.r:
		var p: Dictionary = sim.r[pid]
		var said: Dictionary = _x.get(pid, {"x": 0.0, "at": -99.0})
		if Bots.is_bot(pid):
			p.steer = lerpf(p.steer, sim.pilot(pid, 0.25 + 0.6 * absf(sin(hash(pid) % 100)), 0.35), 1.0 - exp(-d * 6.0))
			if sim.going and randf() < d * 0.3:
				sim.throw(pid)
		elif _clock - said.at > 1.2:   # phone away: the sledge finds its own way
			p.steer = sim.pilot(pid, 0.4)
		else:
			# Forgive a slightly crooked phone and ease into the first few degrees.
			var x: float = said.x
			var amount := clampf((absf(x) - 0.055) / 0.945, 0.0, 1.0)
			p.steer = signf(x) * amount * (0.72 + 0.28 * amount)
	sim.step(d)
	_draw_all(d)
	var v := 0.0
	for p in sim.r.values():
		v = maxf(v, p.v)
	snd.bed("glide", linear_to_db(clampf(v / 22.0, 0.0, 1.0) * 0.35 + 0.0001) if sim.going else -80.0, 0.8 + v * 0.02)
	tick.emit(d)


func _draw_all(d: float) -> void:
	var c := sim.course
	for pid in sim.r:
		var p: Dictionary = sim.r[pid]
		var n: Node3D = _sleds.get(pid)
		if n == null:
			continue
		n.position = c.at(p.s, p.x, p.up + 0.06)
		var pitch := atan2(c.height(p.s - 0.9, p.x) - c.height(p.s + 0.9, p.x), 1.8)
		if p.up > 0.0:
			pitch = -clampf(p.vy * 0.06, -0.4, 0.4)
		var yaw := -atan2(p.vx, maxf(5.0, p.v))
		n.basis = Basis.from_euler(Vector3(-pitch, yaw, 0))
		var tilt: Node3D = n.get_node("Tilt")
		var spin: float = p.tumble / Sim.TUMBLE
		tilt.rotation = Vector3(0, spin * TAU * 1.0, -p.steer * 0.22 + 0.5 * sin(spin * PI))
		tilt.get_node("Man").rotation.z = p.steer * 0.25
		tilt.position.y = 0.5 * sin(spin * PI)
		if p.out > 0.0:   # flies in a wide arc, sticks head first in the snow, pops out again
			var k: float = 1.0 - p.out / Sim.OUT
			var roll := 0.0
			var deep := 0.0
			if k < 0.36:
				roll = k / 0.36 * (TAU + PI)
			elif k < 0.66:
				roll = PI + 0.16 * sin(_clock * 26.0)
				deep = 1.0
			else:
				var u := (k - 0.66) / 0.34
				roll = PI * (1.0 - smoothstep(0.0, 0.8, u))
				deep = 1.0 - smoothstep(0.0, 0.25, u)
			tilt.rotation = Vector3(0, 0, -p.side * roll)
			# the middle of sledge and snowman turns, not the runners
			tilt.position = Vector3(0, 0.9, 0) - tilt.basis * Vector3(0, 0.9, 0) + Vector3(0, -0.45 * deep, 0)
		else:
			tilt.position.x = 0.0
			tilt.position.z = 0.0
		(n.get_node("Spray") as CPUParticles3D).emitting = p.v > 6.0 and p.up <= 0.0 and p.out <= 0.0 and (absf(p.steer) > 0.3 or p.boost > 0.0 or p.shove > 0.0)
		# Keep the rider visible during immunity and mark a speed burst behind them.
		(n.get_node("Trail") as CPUParticles3D).emitting = p.boost > 0.0 and p.out <= 0.0
	for th in c.things:
		var n: Node3D = th.get("node")
		if n == null:
			continue
		if th.kind == "cookie":
			n.visible = th.hit < 0.0
			if not n.visible:
				continue
			n.position.y = th.base_y + 0.12 * sin(_clock * 4.5 + th.s * 0.22)
			n.get_node("Spin").rotation.y = _clock * 2.6 + th.phase
		elif th.kind == "sheep" and th.hit < 0.0:
			n.position = c.at(th.s, th.x)
			n.rotation.y = 0.0 if cos(sim.t * 0.8 + th.phase) > 0.0 else PI
		elif th.hit >= 0.0 and th.kind in ["fir", "man", "sheep"]:  # knocked out of the way
			var k: float = sim.t - th.hit
			n.visible = k < 1.4
			n.position = c.at(th.s + k * 5.0, th.x + signf(th.x - c.middle(th.s)) * k * 7.0, 9.0 * k - 8.0 * k * k)
			n.rotation = Vector3(-k * 6.0, 0, k * 4.0)
	while _balls.size() < sim.balls.size():
		var ball := SphereMesh.new()
		ball.radius = 0.24
		ball.height = 0.48
		ball.material = slope.snow_mat(0.75, 0.8, 0.7)
		_balls.append(slope.place(ball, Transform3D.IDENTITY))
	for i in _balls.size():
		_balls[i].visible = i < sim.balls.size()
		if _balls[i].visible:
			_balls[i].position = sim.balls[i].at
	_camera(d)


## Behind the last ones and high enough to have the first in the picture too.
func _camera(d: float) -> void:
	var c := sim.course
	var back := 1e9
	var front := -1e9
	var mid := 0.0
	for p in sim.r.values():
		var s := minf(p.s, Course.LONG + 8.0)
		back = minf(back, s)
		front = maxf(front, s)
		mid += p.x / sim.r.size()
	if sim.r.is_empty():
		return
	var quick := 0.0
	for p in sim.r.values():
		quick += p.v / sim.r.size()
	slope.cam.fov = lerpf(slope.cam.fov, 50.0 + clampf(quick - 10.0, 0.0, 9.0) * 1.0, 1.0 if _snap else 1.0 - exp(-d * 2.0))
	var far := clampf(front - back, 0.0, 60.0)
	var from := back - 10.6 - far * 0.23
	var ex := lerpf(mid, c.middle(clampf(back, 0, Course.LONG)), 0.4)
	var more := 0.0   # somebody far out at the side: step back until they fit
	for p in sim.r.values():
		more = maxf(more, absf(p.x - ex) / 0.62 - (minf(p.s, Course.LONG + 8.0) - from))
	from -= more
	far += more
	var eye := Vector3(ex, 0, -from)
	eye.y = c.height(maxf(from, 0.0), c.middle(clampf(from, 0.0, Course.LONG))) + 7.15 + far * 0.32
	var aim_s := back + 9.0 + far * 0.45
	slope.update_banners(front)
	var look := c.at(aim_s, lerpf(mid, c.middle(clampf(aim_s, 0, Course.LONG)), 0.6), 0.6)
	if _fly:   # before the first run: up from the valley side, round to the start
		var u := smoothstep(0.0, 1.0, clampf(_clock / 5.0, 0.0, 1.0))
		eye += Vector3(lerpf(-13.0, 0.0, u), lerpf(1.0, 0.0, u), lerpf(-24.0, 0.0, u))
		look += Vector3(0, lerpf(1.5, 0.0, u), lerpf(4.0, 0.0, u))
	var k := 1.0 if _snap else 1.0 - exp(-d * 4.5)
	# the ride itself must not lag behind, only the changes of view
	_eye = Vector3(lerpf(_eye.x, eye.x, k), lerpf(_eye.y, eye.y, 1.0 if _snap else 1.0 - exp(-d * 9.0)), lerpf(_eye.z, eye.z, 1.0 if _snap else 1.0 - exp(-d * 9.0)))
	_look = look if _snap else _look.lerp(look, 1.0 - exp(-d * 7.0))
	_snap = false
	_shake = move_toward(_shake, 0.0, d)
	var sh := Vector3(sin(_clock * 71.0), sin(_clock * 83.0), 0) * _shake * _shake * 0.5
	slope.cam.position = _eye + sh
	slope.cam.look_at(_look + sh)


## Waits game seconds. Uses our own signal so a freed game never resumes.
func sleep(sec: float) -> void:
	var t := 0.0
	while t < sec:
		t += await tick
