extends Game
## Eisstock: players take turns sliding stones at the house. One total per player:
## each stone scores its ring, the stone nearest the centre earns +5, and knocking
## someone else's stone out of the house earns +2.

const Sim := preload("res://games/eisstock/sim.gd")
const Rink := preload("res://games/eisstock/rink.gd")
const Hud := preload("res://games/eisstock/hud.gd")
const HowTo := preload("res://games/eisstock/howto.gd")
const Sound := preload("res://assets/winter/audio.gd")

const NEAR_BONUS := 5
const KNOCK_BONUS := 2
const NUDGE_SEC := 30.0        # remind a player who has not thrown
const SKIP_SEC := 70.0
const SKIP_CROWD_SEC := 45.0   # the same with many people waiting
const SKIP_AGAIN_SEC := 25.0   # after someone has already slept through a turn
const GONE_SEC := 6.0          # wait for a dropped phone to come back

signal tick(delta: float)

static var _taught := {}       # pid -> has seen the explanation this evening

enum Cam { INTRO, AIM, RUN, CLOSE, MEASURE, LOOK, FINALE }

var sim := Sim.new()
var rink: Rink
var hud: Hud
var snd: Sound
var each := 3
var nodes := {}                # Sim.Stone -> Node3D
var bonus := {}                # pid -> knock-out points
var slept := {}                # pid -> turns missed
var log_ := {}                 # pid -> {best, knocks}

var turn := ""                 # whose throw it is
var thrown: Dictionary = {}    # the swing, once it arrives
var run: Sim.Stone = null      # the stone in play
var aim := 0.0                 # direction as set on the phone; the curl stays a surprise
var _aim_shown := -9.0
var sweep_in := 0.0            # last value from the phone
var sweep_at := -10.0
var sweep := 0.0
var swept := 0.0               # metres gained by sweeping, for the record
var slow := 1.0                # slow motion factor for the ice, not for the clock

var _speed := 1.0              # headless tests run faster
var _clock := 0.0
var _cam := Cam.INTRO
var _cam_t := 0.0
var _pos := Vector3.ZERO
var _look := Vector3.ZERO
var _fov := 38.0
var _shake := 0.0
var _focus := 10.0
var _look_at := Vector2.ZERO
var _in_house_before := {}
var _oohed := false


func start(p_players: Array[String]) -> void:
	super(p_players)
	if DisplayServer.get_name() == "headless":
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--bot-speed="):
				_speed = maxf(1.0, float(a.substr(12)) * 0.5)
	each = 3 if players.size() <= 3 else 2
	for pid in players:
		bonus[pid] = 0
		slept[pid] = 0
		log_[pid] = {"best": 99.0, "knocks": 0}
	rink = Rink.new()
	add_child(rink)
	rink.setup(players.map(func(q): return Room.color_of(q)))
	hud = Hud.new()
	add_child(hud)
	snd = Sound.new()
	add_child(snd)
	sim.hit.connect(_on_hit)
	sim.kerb.connect(_on_kerb)
	sim.bank.connect(_on_bank)
	_set_cam(Cam.INTRO)
	_place_camera(0.0, true)
	_play()


# --- the evening's plan -----------------------------------------------------------------------

func _play() -> void:
	wait_all(Locale.t("Gleich geht's los"), "🥌")
	hud.title(Locale.t("Eisstock"), Locale.t("Schwing dein Handy und triff die Mitte"))
	await sleep(0.6)
	rink.prewarm()
	await sleep(0.3)
	rink.animate(Vector2(0, 20), Vector2.ZERO, 0.0, 1.0)
	rink.hide_tape()
	await sleep(3.7)
	hud.clear_title()
	await _explain()
	hud.build_table(players, each)
	for r in each:
		for i in players.size():
			# a different player opens each round, so the last throw is shared out
			await _turn(players[(i + r * maxi(1, players.size() / each)) % players.size()], r)
	await _finale()


## Step by step on the TV and the same on the phones. Only while somebody is new.
func _explain() -> void:
	if players.all(func(q): return _taught.has(q)):
		return
	var how: Control = hud.explain(HowTo)
	for i in HowTo.STEPS.size():
		if i > 0:
			how.show_step(i)
		snd.play("tick", -8.0)
		for q in players:
			show(q, {"kind": "wait", "title": Locale.t("So geht's"), "text": Locale.t(HowTo.STEPS[i][0]), "sub": Locale.t(HowTo.STEPS[i][1]), "emoji": ["🎯", "💪", "👆", "🏆"][i]})
		await sleep(4.4)
	hud.drop_explain()
	for q in players:
		_taught[q] = true


func _turn(pid: String, round_: int) -> void:
	if Room.online().is_empty():      # everybody left: finish quickly
		hud.use_stone(pid)
		return
	turn = pid
	thrown = {}
	run = null
	aim = 0.0
	_aim_shown = -9.0
	var col := players.find(pid)
	var node := rink.add_stone(col, Vector2(0, Sim.START_Z))
	_set_cam(Cam.AIM)
	hud.active(pid)
	hud.turn(pid, Locale.t("1. Zieh den Strich auf dein Ziel") if round_ == 0 else (Locale.t("Letzter Stein!") if round_ == each - 1 else Locale.t("Du bist dran")))
	for q in players:
		if q != pid:
			show(q, {"kind": "wait", "text": Locale.t("%s wirft") % Room.name_of(pid), "emoji": "👀"})
	_ask_swing(pid, round_ == 0)
	Room.fx(pid, "vibrate", {"ms": 120})
	var t := 0.0
	var gone := 0.0
	var nudged := false
	var aimed := -1.0          # when the line was first moved
	var limit := (SKIP_CROWD_SEC if players.size() > 6 else SKIP_SEC) if slept[pid] == 0 else SKIP_AGAIN_SEC
	while thrown.is_empty() and t < limit and gone < GONE_SEC:
		var d: float = await tick
		t += d
		_show_way(pid, d)
		gone = 0.0 if _online(pid) else gone + d
		if round_ == 0 and aimed < 0.0 and (absf(aim) > 0.01 or t > 6.0):
			aimed = t
		if aimed >= 0.0 and t > aimed + 1.6 and not nudged:
			aimed = INF
			hud.turn_line(Locale.t("2. Knopf halten und Arm nach vorne schwingen"))
		if not nudged and t > minf(NUDGE_SEC, limit * 0.5):
			nudged = true
			Room.fx(pid, "vibrate", {"ms": 350})
			hud.turn_line(Locale.t("Knopf halten, ausholen und schwingen!"))
	rink.way(PackedVector2Array())
	hud.clear_turn()
	hud.use_stone(pid)
	if thrown.is_empty():
		await _skip(pid, node)
		return
	slept[pid] = 0
	if round_ == 0:
		hud.turn(pid, Locale.t("3. Reib auf dem Handy, damit er weiter rutscht"))
	await _glide(pid, node)
	hud.clear_turn()
	await _measure(pid)
	turn = ""


func _ask_swing(pid: String, coach := false) -> void:
	show(pid, {"kind": "motion", "mode": "swing", "title": Locale.t("Du bist dran"), "prompt": Locale.t("Zielen, dann schwingen"), "coach": coach,
		"rink": _phone_rink()})


## What the phone needs to draw the sheet and the aiming line.
func _phone_rink() -> Dictionary:
	var lying := []
	for s in sim.stones:
		if not s.buried:
			lying.append([snappedf(s.pos.x, 0.01), snappedf(s.pos.y, 0.01), "#" + Room.color_of(s.owner).to_html(false)])
	return {"start": Sim.START_Z, "half": Sim.HALF_W, "aim": Sim.AIM_X, "ideal": Sim.IDEAL_POWER, "stones": lying}


func _show_way(pid: String, d: float) -> void:
	var now := aim if _aim_shown < -1.0 else lerpf(_aim_shown, aim, 1.0 - exp(-d * 18.0))
	if absf(now - _aim_shown) < 0.0005:
		return
	_aim_shown = now
	var way := PackedVector2Array()
	for i in 121:
		way.append(Vector2(0, Sim.START_Z).lerp(Vector2(now * Sim.AIM_X, 0.0), i / 120.0))
	rink.way(way, Room.color_of(pid).lightened(0.35))


func _online(pid: String) -> bool:
	return Room.p(pid).get("online", false)


## Nobody threw: the stone slides off politely and the game goes on.
func _skip(pid: String, node: Node3D) -> void:
	slept[pid] += 1
	turn = ""
	show(pid, {"kind": "wait", "text": Locale.t("Dein Stein ist festgefroren"), "sub": Locale.t("Nächstes Mal schneller schwingen"), "emoji": "🥶"})
	hud.big(Locale.t("Festgefroren!"), Locale.t("%s setzt aus") % Room.name_of(pid))
	snd.play("aww", -8.0)
	rink.burst(node.position + Vector3(0, 0.1, 0), 40, 0.7, 0.09)
	var tw := node.create_tween()
	tw.tween_property(node, "scale", Vector3.ONE * 0.01, 0.3).set_ease(Tween.EASE_IN)
	tw.tween_callback(node.hide)
	await sleep(1.9)
	hud.clear_big()


func _glide(pid: String, node: Node3D) -> void:
	_in_house_before = {}
	for s in sim.stones:
		_in_house_before[s] = Sim.ring_points(s.dist()) > 0
	print("[eisstock] throw ", thrown)  # for tuning after a real evening
	run = sim.throw(pid, thrown.power, thrown.angle, thrown.spin)
	nodes[run] = node
	sweep = 0.0
	swept = 0.0
	_oohed = false
	snd.play("whoosh", -7.0, 0.9)
	snd.play("thud", -10.0)
	Room.fx(pid, "vibrate", {"ms": 60})
	hud.gauge(thrown.power, Sim.IDEAL_POWER, Room.color_of(pid), thrown.spin)
	show(pid, {"kind": "motion", "mode": "sweep", "title": Locale.t("Wischen"), "prompt": Locale.t("Reib, damit er weiter rutscht!"),
		"hint": Locale.t("Der Lichtring auf dem Eis zeigt, wo dein Stein stehen bleibt")})
	_set_cam(Cam.RUN)
	var t := 0.0
	var plain_goal := sim.predict(run)
	while sim.moving() and t < 40.0:
		var d: float = await tick
		t += d
		if t > 3.2:
			hud.clear_gauge()
		_run_frame(d, plain_goal)
	run.sweep = 0.0
	rink.marker(Vector2.ZERO, 0.0)
	hud.clear_gauge()
	slow = 1.0
	snd.bed("glide", -80.0)
	snd.bed("sweep", -80.0)
	rink.animate(run.pos, Vector2.ZERO, 0.0, 0.1)


func _run_frame(d: float, plain_goal: Vector2) -> void:
	var live := run.moving() and not run.touched
	var want := sweep_in if live and _clock - sweep_at < 0.35 else 0.0
	sweep = move_toward(sweep, want, d * 4.0)
	run.sweep = sweep
	var goal := sim.predict(run) if live else run.pos
	swept = maxf(swept, plain_goal.y - goal.y)
	var v := run.vel.length()
	# the last metres of a good stone get time to breathe
	var tense := live and v < 1.35 and v > 0.0 and goal.length() < 1.15
	slow = lerpf(slow, 0.42 if tense else 1.0, 1.0 - exp(-d * 5.0))
	if _cam == Cam.RUN and run.pos.y < 3.4 and v < 2.0 and goal.length() < 2.4:
		_set_cam(Cam.CLOSE)
	if tense and not _oohed:
		_oohed = true
		snd.play("ooh", -9.0)
	rink.marker(goal, (0.9 if live else 0.0) * clampf(run.pos.distance_to(goal) * 1.5, 0.0, 1.0), Room.color_of(turn).lightened(0.25))
	rink.animate(run.pos, run.vel, sweep, d)
	snd.bed("glide", linear_to_db(clampf(_total_speed() / 6.0, 0.0, 1.0) ** 0.7 * 0.62 + 0.0001), (0.62 + 0.10 * v) * lerpf(0.72, 1.0, slow))
	snd.bed("sweep", linear_to_db(sweep * 0.5 + 0.0001), 0.85 + 0.35 * sweep)


func _total_speed() -> float:
	var v := 0.0
	for s in sim.stones:
		v = maxf(v, s.vel.length())
	return v


func _measure(pid: String) -> void:
	var s := run
	var d := s.dist()
	var ring := Sim.ring_points(d)
	log_[pid].best = minf(log_[pid].best, d)
	var knocks := 0
	for q in _in_house_before:
		if q != s and _in_house_before[q] and q.owner != pid and Sim.ring_points(q.dist()) == 0:
			knocks += 1
	bonus[pid] += knocks * KNOCK_BONUS
	log_[pid].knocks += knocks
	var best := sim.nearest()
	var lines: Array[String] = []
	if ring > 0:
		lines.append("+%d" % ring)
		if best == s:
			lines.append(Locale.t("am nächsten +%d") % NEAR_BONUS)
	if knocks > 0:
		lines.append(Locale.t("rausgekickt +%d") % (knocks * KNOCK_BONUS))
	var fan: Node3D = rink.fans[players.find(pid)]
	if ring > 0:
		_set_cam(Cam.MEASURE)
		await sleep(0.55)
		var l := hud.big("0 cm", " ")
		var cm := d * 100.0
		var t := 0.0
		var shown := -1
		while t < 1.0:
			t = minf(1.0, t + (await tick) / 0.85)
			var e := 1.0 - pow(1.0 - t, 3.0)
			rink.tape(s.pos, e)
			l.text = "%d cm" % roundi(cm * e)
			var notch := int(e * 14.0)
			if notch != shown:
				shown = notch
				snd.play("tick", -12.0, 0.9 + 0.5 * e)
		hud.big_sub("   ".join(lines))
		snd.play("chime%d" % clampi([2, 4, 6, 10].find(ring) + 1, 1, 4), -6.0)
		if ring >= 6 or best == s:
			snd.play("cheer" if ring == 10 else "wow", -9.0 if ring == 10 else -11.0)
			lake_hop(fan, ring)
		if ring == 10:
			rink.burst(Vector3(s.pos.x, 0.2, s.pos.y), 90, 1.6, 0.05)
	else:
		_look_at = s.pos
		_set_cam(Cam.LOOK)
		await sleep(0.3)
		var short := s.pos.y > 1.8
		hud.big(Locale.t("Zu kurz!") if short else (Locale.t("Zu weit!") if s.pos.y < -1.8 else Locale.t("Daneben!")),
			"   ".join(lines) if knocks > 0 else (Locale.t("Etwas mehr Schwung") if short else (Locale.t("Etwas sanfter") if s.pos.y < -1.8 else Locale.t("Gerader schwingen"))))
		snd.play("aww", -11.0)
	hud.set_points(points())
	Room.send_standing(points(), players)
	var phone := {"kind": "result", "text": Locale.t("%d cm zur Mitte") % roundi(d * 100.0) if ring > 0 else (Locale.t("Zu kurz") if s.pos.y > 1.8 else (Locale.t("Zu weit") if s.pos.y < -1.8 else Locale.t("Daneben"))),
		"emoji": "🎯" if ring >= 6 else ("👍" if ring > 0 else "🥌")}
	var got := ring + knocks * KNOCK_BONUS + (NEAR_BONUS if best == s else 0)
	if got > 0:
		phone["points"] = got
	show(pid, phone)
	await sleep(2.1)
	hud.clear_big()
	rink.hide_tape()


func lake_hop(fan: Node3D, ring: int) -> void:
	rink.lake.hop(fan, 0.28, 3)
	if ring == 10:
		for f in rink.fans:
			if f != fan:
				rink.lake.hop(f, 0.14, 2)


## Totals if the game ended now.
func points() -> Dictionary:
	var out := {}
	for pid in players:
		out[pid] = bonus[pid]
	for s in sim.stones:
		out[s.owner] += Sim.ring_points(s.dist())
	var best := sim.nearest()
	if best:
		out[best.owner] += NEAR_BONUS
	return out


func _finale() -> void:
	turn = ""
	hud.active("")
	var pts := points()
	var best := sim.nearest()
	_set_cam(Cam.FINALE)
	hud.chrome(false)
	var order := players.duplicate()
	order.sort_custom(func(a, b): return pts[a] > pts[b])
	var rows := []
	for i in order.size():
		var pid: String = order[i]
		var rank := i + 1
		if i > 0 and pts[pid] == pts[order[i - 1]]:
			rank = rows[i - 1].rank
		var note := ""
		if best and best.owner == pid:
			note = Locale.t("am nächsten dran")
		elif log_[pid].knocks > 0:
			note = Locale.t("%d× rausgekickt") % log_[pid].knocks
		elif log_[pid].best < 3.0:
			note = Locale.t("bester %d cm") % roundi(log_[pid].best * 100.0)
		rows.append({"pid": pid, "points": pts[pid], "rank": rank, "note": note})
	hud.podium(rows)
	for r in rows:
		show(r.pid, {"kind": "result", "text": Locale.t("Gewonnen!") if r.rank == 1 and r.points > 0 else Locale.t("Platz %d") % r.rank, "points": r.points, "rank": r.rank,
			"emoji": "🏆" if r.rank == 1 and r.points > 0 else "🥌"})
	snd.play("win")
	snd.play("party", -4.0)
	for i in 5:
		await sleep(0.45 if i == 0 else 0.95)
		var c: Color = Room.color_of(rows[i % mini(rows.size(), 3)].pid)
		rink.lake.firework(Vector3([-14, 13, -2, 22, -24][i], [33, 37, 40, 32, 36][i], -90), c)
		snd.play("iceboom", -8.0, randf_range(1.1, 1.4))
		for r in rows:
			if r.rank == 1:
				rink.lake.hop(rink.fans[players.find(r.pid)], 0.32, 3)
	await sleep(2.6)
	var lines := []
	if best:
		lines.append(title_for(best.owner, "🎯", "Millimeterarbeit", Locale.t("%s lag %d cm neben der Mitte") % [Room.name_of(best.owner), roundi(best.dist() * 100.0)]))
	var bully := ""
	for pid in players:
		if log_[pid].knocks > 0 and (bully == "" or log_[pid].knocks > log_[bully].knocks):
			bully = pid
	if bully != "":
		var k: int = log_[bully].knocks
		lines.append(title_for(bully, "💥", "Abrissbirne", Locale.t("%s hat %s rausgekickt") % [Room.name_of(bully), Locale.t("einen Stein") if k == 1 else Locale.t("%d Steine") % k]))
	finished.emit(pts, lines)


func abort() -> void:
	finished.emit(points(), [])


# --- phones -----------------------------------------------------------------------------------

func on_input(pid: String, value: Variant, view: Dictionary) -> void:
	if pid != turn:
		return
	match view.get("mode", ""):
		"swing":
			if thrown.is_empty() and value is Dictionary:
				thrown = {"power": _num(value.get("power"), 0.0, 0.5), "angle": _num(value.get("angle"), -1.0, 0.0), "spin": _num(value.get("spin"), -1.0, 0.0)}
		"sweep":
			sweep_in = 0.0
			show(pid, {"kind": "wait", "text": Locale.t("Jetzt gleitet er …"), "emoji": "🤞"})


static func _num(v: Variant, lo: float, fallback: float) -> float:
	if (v is float or v is int) and is_finite(float(v)):
		return clampf(float(v), lo, 1.0)
	return fallback


func on_motion(pid: String, data: Dictionary) -> void:
	if pid == turn and run == null and data.has("aim"):
		aim = _num(data.aim, -1.0, 0.0)
	if pid == turn and run != null and data.has("sweep"):
		sweep_in = _num(data.sweep, 0.0, 0.0)
		sweep_at = _clock


func on_player_joined(pid: String) -> void:
	if not players.has(pid):
		show(pid, {"kind": "wait", "text": Locale.t("Nächstes Spiel bist du dabei"), "emoji": "👋"})


# --- ice events ------------------------------------------------------------------------------

func _on_hit(a: Sim.Stone, b: Sim.Stone, speed: float) -> void:
	var k := clampf(speed / 2.5, 0.0, 1.0)
	snd.play("clack%d" % randi_range(1, 3), lerpf(-22.0, 0.0, sqrt(k)), randf_range(0.94, 1.05))
	if k > 0.25:
		snd.play("thud", lerpf(-20.0, -3.0, k))
		_shake = maxf(_shake, k)
		var m := (a.pos + b.pos) * 0.5
		rink.burst(Vector3(m.x, 0.10, m.y), int(24 + 50 * k), 0.6 + k, 0.035)
		if a.owner != b.owner and k > 0.4:
			snd.play("ooh", -12.0, 1.1)
	for s in [a, b]:
		Room.fx(s.owner, "vibrate", {"ms": int(30 + 90 * k)})


func _on_kerb(s: Sim.Stone, speed: float) -> void:
	snd.play("thud", lerpf(-16.0, -4.0, clampf(speed, 0.0, 1.0)), 1.25)
	rink.burst(Vector3(s.pos.x + signf(s.pos.x) * 0.2, 0.12, s.pos.y), 26, 0.7)


func _on_bank(s: Sim.Stone, speed: float) -> void:
	var k := clampf(speed / 2.0, 0.15, 1.0)
	snd.play("snow", lerpf(-12.0, 0.0, k))
	rink.burst(Vector3(s.pos.x, 0.15, s.pos.y - 0.2), int(40 + 120 * k), 0.8 + k, 0.10)
	_shake = maxf(_shake, k * 0.5)


# --- frame -----------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if rink == null:
		return
	var d := minf(delta, 0.1) * _speed
	_clock += d
	sim.step(d * slow)
	for s in nodes:
		var n: Node3D = nodes[s]
		n.position = Vector3(s.pos.x, 0.001, s.pos.y)
		n.rotation.y = s.rot
	_place_camera(d, false)
	tick.emit(d)


## Waits game seconds. Uses our own signal so a freed game never resumes.
func sleep(sec: float) -> void:
	var t := 0.0
	while t < sec:
		t += await tick


func _set_cam(c: Cam) -> void:
	_cam = c
	_cam_t = 0.0


func _place_camera(d: float, snap: bool) -> void:
	_cam_t += d
	var t := _clock
	var breathe := Vector3(sin(t * 0.37) * 0.05, sin(t * 0.53 + 1.0) * 0.025, 0)
	var p := _pos
	var l := _look
	var fov := 38.0
	var rate := 3.0
	var focus := 10.0
	match _cam:
		Cam.INTRO:
			var u := smoothstep(0.0, 1.0, clampf(_cam_t / 5.4, 0.0, 1.0))
			p = Vector3(-6.5, 3.4, 1.0).lerp(Vector3(0.9, 1.5, 27.6), u) + Vector3(sin(u * PI) * -2.6, sin(u * PI) * 1.9, 0)
			l = Vector3(-3.0, 3.6, -40.0).lerp(Vector3(0, 0.7, 2.0), u)
			fov = lerpf(46.0, 38.0, u)
			rate = 60.0
			focus = 16.0
		Cam.AIM:
			# high enough to read a curved path all the way to the house
			p = Vector3(0.0, 2.7, Sim.START_Z + 6.3) + breathe
			l = Vector3(0.0, 0.0, Sim.START_Z - 9.5)
			fov = 31.0
			focus = 18.0
			rate = 2.6
		Cam.RUN:
			var s := run.pos
			var v := run.vel.length()
			var near := smoothstep(9.0, 2.5, s.y)
			p = Vector3(s.x * 0.7 + lerpf(0.50, 1.15, near), lerpf(0.62, 1.75, near), s.y + lerpf(2.1, 2.9, near) + v * 0.06) + breathe * 0.6
			l = Vector3(s.x * 0.8, 0.12, s.y - lerpf(3.2, 1.6, near))
			fov = 40.0 + v * 1.3
			focus = 5.0
			rate = 5.5 if _cam_t > 0.6 else 3.0
		Cam.CLOSE:
			var s := run.pos
			var c := s * 0.6
			p = Vector3(c.x + 0.95, 1.55 + s.length() * 0.35, c.y + 2.5) + breathe * 0.4
			l = Vector3(c.x, 0.05, c.y - 0.1)
			fov = 34.0
			focus = 3.4
			rate = 2.6
		Cam.MEASURE:
			p = Vector3(0.0, 8.3, 1.6)
			l = Vector3(0, 0, -0.52)
			fov = 36.0
			focus = 7.2
			rate = 4.2
		Cam.LOOK:
			p = Vector3(_look_at.x * 0.6 + 0.8, 1.35, _look_at.y + 2.7) + breathe
			l = Vector3(_look_at.x, 0.1, _look_at.y)
			fov = 38.0
			focus = 3.2
			rate = 3.2
		Cam.FINALE:
			var a := 0.30 - _cam_t * 0.045
			p = Vector3(sin(a) * 5.4 - 1.0, 0.95 + 0.03 * _cam_t, cos(a) * 6.2)
			l = Vector3(-3.4, 2.7, -8.0)
			fov = 50.0
			focus = 9.0
			rate = 1.7
	var k := 1.0 if snap else 1.0 - exp(-d * rate)
	_pos = _pos.lerp(p, k)
	_look = _look.lerp(l, k)
	_fov = lerpf(_fov, fov, k)
	_focus = lerpf(_focus, focus, k)
	_shake = move_toward(_shake, 0.0, d * 2.6)
	var sh := Vector3(sin(t * 71.0), sin(t * 83.0 + 2.0), 0) * _shake * _shake * 0.035
	var cam := rink.lake.cam
	cam.position = _pos + sh
	cam.look_at(_look + sh * 0.5)
	cam.fov = _fov
	rink.lake.focus(_focus)
