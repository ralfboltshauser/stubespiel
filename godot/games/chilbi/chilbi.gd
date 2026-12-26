extends Game
## Chilbi: throw snowballs at towers of tin cans. Three rounds with fresh cans for
## everybody: a pyramid, two towers with a cheeky snowman between them, and a giant
## tower with a golden can where everything counts double.

const Stall := preload("res://games/chilbi/stall.gd")
const Hud := preload("res://games/chilbi/hud.gd")
const HowTo := preload("res://games/chilbi/howto.gd")
const Sound := preload("res://assets/winter/audio.gd")

const ROUNDS := 3
const CLEAR_BONUS := 5
const CHEEKY_BONUS := 3
const GOLD_BONUS := 5
const NUDGE_SEC := 30.0
const SKIP_SEC := 70.0
const SKIP_CROWD_SEC := 45.0
const SKIP_AGAIN_SEC := 25.0
const GONE_SEC := 6.0
const CUT_SEC := 5.0           # the cans get this long after a hit, then we count
const INTRO := [
	["Runde 1", "Die Pyramide: wirf möglichst viele Büchsen um"],
	["Runde 2", "Wirf, wenn der freche Schneemann oben ist!"],
	["Letzte Runde", "Der Riesenturm: alles zählt doppelt!"],
]

signal tick(delta: float)

static var _taught := {}       # pid -> has seen the explanation this evening

enum Cam { INTRO, AIM, FLY, CLOSE, GREAT, FINALE }

var stall: Stall
var hud: Hud
var snd: Sound
var throws := 1                # per turn
var pts := {}                  # pid -> points
var slept := {}                # pid -> turns missed
var log_ := {}                 # pid -> {cans, cheeky, gold, clears}
var turn := ""
var round_no := 0
var thrown: Dictionary = {}
var aim := 0.0
var _aim_shown := 0.0
var _down := 0                 # cans in this throw
var _counting := false
var _gold := false
var _cheeky := false
var _smashed := -1.0           # clock at the first impact
var _smash_at := Vector3.ZERO
var _count: Label = null
var _great := false
var _slow := 1.0
var _slow_until := -1.0        # clock

var _clock := 0.0
var _cam := Cam.INTRO
var _cam_t := 0.0
var _pos := Vector3.ZERO
var _look := Vector3.ZERO
var _fov := 38.0
var _focus := 10.0
var _shake := 0.0
var _side := 1.0
var _tins: Array[AudioStreamWAV] = []
var _tin_at := -1.0


func start(p_players: Array[String]) -> void:
	super(p_players)
	throws = 2 if players.size() <= 3 else 1
	for pid in players:
		pts[pid] = 0
		slept[pid] = 0
		log_[pid] = {"cans": 0, "cheeky": 0, "gold": 0, "clears": 0}
	stall = Stall.new()
	add_child(stall)
	stall.setup(players.map(func(q: String) -> Color: return Room.color_of(q)))
	hud = Hud.new()
	add_child(hud)
	snd = Sound.new()
	add_child(snd)
	for i in 3:
		_tins.append(_make_tin([830.0, 1010.0, 1240.0][i]))
	stall.smash.connect(_on_smash)
	stall.fell.connect(_on_fell)
	stall.clink.connect(_on_clink)
	stall.cheeky_hit.connect(_on_cheeky)
	stall.build(0)
	_set_cam(Cam.INTRO)
	_place_camera(0.0, true)
	_play()


func _exit_tree() -> void:
	Engine.time_scale = 1.0


# --- the evening's plan -----------------------------------------------------------------------

func _play() -> void:
	wait_all(Locale.t("Gleich geht's los"), "🥫")
	hud.title(Locale.t("Chilbi"), Locale.t("Schwing dein Handy und wirf die Büchsen um"))
	await sleep(0.6)
	stall.prewarm()
	await sleep(3.6)
	hud.clear_title()
	await _explain()
	hud.build_table(players, ROUNDS)
	for r in ROUNDS:
		await _announce(r)
		for i in players.size():
			await _turn(players[(i + r * maxi(1, players.size() / ROUNDS)) % players.size()], r)
	await _finale()


func _explain() -> void:
	if players.all(func(q: String) -> bool: return _taught.has(q)):
		return
	var how: Control = hud.explain(HowTo)
	for i in HowTo.STEPS.size():
		if i > 0:
			how.show_step(i)
		snd.play("tick", -8.0)
		for q in players:
			show(q, {"kind": "wait", "title": Locale.t("So geht's"), "text": Locale.t(HowTo.STEPS[i][0]), "sub": Locale.t(HowTo.STEPS[i][1]), "emoji": ["🎯", "💪", "🏆"][i]})
		await sleep(4.4)
	hud.drop_explain()
	for q in players:
		_taught[q] = true


func _announce(r: int) -> void:
	round_no = r
	if Room.online().is_empty():
		return
	stall.build(r)
	_rattle(stall.cans.size())
	_set_cam(Cam.CLOSE)
	_smash_at = Vector3(0, 1.4, 0)
	var k := 2 if r == 2 else 1
	var rows := [[Locale.t("Büchse"), "+%d" % k]]
	if r == 1:
		rows.append([Locale.t("Schneemann"), "+%d" % CHEEKY_BONUS])
	if r == 2:
		rows.append([Locale.t("Goldene"), "+%d" % GOLD_BONUS])
	rows.append([Locale.t("Alle weg"), "+%d" % CLEAR_BONUS])
	hud.legend(rows)
	var heading := Locale.t(INTRO[r][0])
	hud.big(heading, Locale.t(INTRO[r][1]))
	wait_all(heading, ["🥫", "⛄", "🏆"][r])
	snd.play("chime%d" % (r + 2), -8.0)
	await sleep(3.2)
	hud.clear_big()


func _turn(pid: String, r: int) -> void:
	if Room.online().is_empty():      # everybody left: finish quickly
		hud.use_turn(pid)
		return
	turn = pid
	stall.build(r)
	_rattle(stall.cans.size())
	hud.active(pid)
	for n in throws:
		if n > 0:
			stall.tidy()
		if not await _one_throw(pid, r, n):
			break
		if stall.standing() == 0:
			break
	hud.use_turn(pid)
	turn = ""


## One throw from aiming to counting. False when nobody threw.
func _one_throw(pid: String, r: int, n: int) -> bool:
	thrown = {}
	aim = 0.0
	_aim_shown = 0.0
	_set_cam(Cam.AIM)
	var first := r == 0 and n == 0
	var line := Locale.t("Du bist dran")
	if first:
		line = Locale.t("1. Zieh den Strich auf dein Ziel")
	elif r == 1:
		line = Locale.t("Wirf, wenn der Schneemann oben ist!")
	elif n > 0:
		line = Locale.t("Zweiter Wurf: räum den Rest ab")
	elif r == 2:
		line = Locale.t("Letzte Runde, alles doppelt!")
	hud.turn(pid, line)
	for q in players:
		if q != pid:
			show(q, {"kind": "wait", "text": Locale.t("%s wirft") % Room.name_of(pid), "emoji": "👀"})
	show(pid, {"kind": "motion", "mode": "swing", "title": Locale.t("Du bist dran"), "prompt": Locale.t("Zielen, dann werfen"), "coach": first, "rink": _phone_rink()})
	Room.fx(pid, "vibrate", {"ms": 120})
	var t := 0.0
	var gone := 0.0
	var nudged := false
	var aimed := -1.0
	var limit := (SKIP_CROWD_SEC if players.size() > 6 else SKIP_SEC) if slept[pid] == 0 else SKIP_AGAIN_SEC
	while thrown.is_empty() and t < limit and gone < GONE_SEC:
		var d: float = await tick
		t += d
		_aim_shown = lerpf(_aim_shown, aim, 1.0 - exp(-d * 18.0))
		stall.way(_aim_shown, Room.color_of(pid).lightened(0.35))
		gone = 0.0 if Room.p(pid).get("online", false) else gone + d
		if first and aimed < 0.0 and (absf(aim) > 0.01 or t > 6.0):
			aimed = t
		if first and aimed >= 0.0 and t > aimed + 1.6 and not nudged:
			aimed = INF
			hud.turn_line(Locale.t("2. Knopf halten und Arm nach vorne schwingen"))
		if not nudged and t > minf(NUDGE_SEC, limit * 0.5):
			nudged = true
			Room.fx(pid, "vibrate", {"ms": 350})
			hud.turn_line(Locale.t("Knopf halten, ausholen und schwingen!"))
	stall.way(0.0, Color.WHITE, false)
	hud.clear_turn()
	if thrown.is_empty():
		await _skip(pid)
		return false
	slept[pid] = 0
	await _fly(pid)
	await _result(pid, r, n)
	return true


## The cans from above, for the picture on the phone.
func _phone_rink() -> Dictionary:
	var dots := []
	var seen := {}
	var cans := []
	for c in stall.cans:
		var b: RigidBody3D = c.body
		if not c.down:
			var paint: Color = Color("#ffc93d") if c.gold else Stall.COLORS[cans.size() % Stall.COLORS.size()]
			cans.append([snappedf(b.position.x, 0.01), snappedf(b.position.y - Stall.TOP - Stall.H / 2.0, 0.01), "#" + paint.to_html(false)])
		var x := snappedf(b.position.x, 0.01)
		if not c.down and not seen.has(x):
			seen[x] = true
			dots.append([x, 0.0, "#ffc93d" if c.gold else "#c9ced8"])
	return {"start": Stall.HAND.z, "half": 2.0, "aim": Stall.AIM_X, "ideal": Stall.IDEAL_POWER, "stones": dots, "cans": cans}


func _skip(pid: String) -> void:
	slept[pid] += 1
	turn = ""
	show(pid, {"kind": "wait", "text": Locale.t("Dein Schneeball ist geschmolzen"), "sub": Locale.t("Nächstes Mal schneller werfen"), "emoji": "💧"})
	hud.big(Locale.t("Geschmolzen!"), Locale.t("%s setzt aus") % Room.name_of(pid))
	snd.play("aww", -8.0)
	await sleep(1.9)
	hud.clear_big()


func _fly(pid: String) -> void:
	print("[chilbi] throw ", thrown)  # for tuning after a real evening
	_down = 0
	_gold = false
	_cheeky = false
	_great = false
	_smashed = -1.0
	_count = null
	_counting = true
	_side = -1.0 if thrown.angle > 0.05 else 1.0
	stall.throw(thrown.angle, thrown.power, thrown.spin, Room.color_of(pid))
	snd.play("whoosh", -6.0, 1.05)
	Room.fx(pid, "vibrate", {"ms": 60})
	show(pid, {"kind": "wait", "text": Locale.t("Flieg, Schneeball!"), "emoji": "🤞"})
	hud.gauge(thrown.power, Stall.IDEAL_POWER, Room.color_of(pid), thrown.spin)
	_set_cam(Cam.FLY)
	var t := 0.0
	# Two clocks: `t` is real time and always ends this, whatever the cans do.
	while t < CUT_SEC + 4.0:
		t += await tick
		var ball := stall.ball
		if _smashed < 0.0 and ball and ball.position.z < 1.9 and ball.position.z > 0.0:
			_slow_until = _clock + 0.35      # hold your breath
		if _smashed >= 0.0:
			var since := _clock - _smashed
			if since > CUT_SEC or (since > 1.5 and stall.calm()):
				break
		elif t > 2.2:
			break
	_counting = false
	_slow_until = -1.0
	hud.clear_gauge()


func _result(pid: String, r: int, n: int) -> void:
	var k := 2 if r == 2 else 1
	var cleared := stall.standing() == 0
	var got := _down * k + (CHEEKY_BONUS if _cheeky else 0) + (GOLD_BONUS if _gold else 0) + (CLEAR_BONUS if cleared else 0)
	pts[pid] += got
	log_[pid].cans += _down
	log_[pid].cheeky += 1 if _cheeky else 0
	log_[pid].gold += 1 if _gold else 0
	log_[pid].clears += 1 if cleared else 0
	var lines: Array[String] = []
	if _down > 0:
		lines.append("%s +%d" % [_cans(_down), _down * k])
	if _cheeky:
		lines.append(Locale.t("Schneemann +%d") % CHEEKY_BONUS)
	if _gold:
		lines.append(Locale.t("Goldene +%d") % GOLD_BONUS)
	if cleared:
		lines.append(Locale.t("alle weg +%d") % CLEAR_BONUS)
	var head := ""
	if cleared:
		head = Locale.t("Abgeräumt!")
	elif _gold:
		head = Locale.t("Gold!")
	elif _cheeky:
		head = Locale.t("Volltreffer!")
	elif got == 0:
		head = Locale.t("Daneben!")
		lines.append(_advice())
		stall.taunt()
	elif _great:
		head = Locale.t("Das hat gescheppert!")
	else:
		head = Locale.t(["Klirr!", "Schepper!", "Getroffen!"][_down % 3])
	hud.big(head, "   ".join(lines), UI.HONEY if cleared or _gold else UI.SNOW)
	hud.set_points(pts)
	Room.send_standing(pts, players)
	var fan := stall.fans[players.find(pid)]
	if cleared or _great or _gold or _cheeky:
		snd.play("cheer" if cleared or _gold else "wow", -8.0)
		snd.play("chime4", -6.0)
		stall.lake.hop(fan, 0.34, 4)
		for f in stall.fans:
			if f != fan:
				stall.lake.hop(f, 0.16, 2)
		if cleared:
			stall.burst(Vector3(0, 1.6, 0.3), 120, 2.0, 0.07, Color(1.0, 0.78, 0.3), true)
			stall.lake.firework(Vector3(randf_range(-10, 10), 34, -90), Room.color_of(pid))
	elif got > 0:
		snd.play("chime%d" % clampi(1 + _down / 3, 1, 3), -7.0)
		stall.lake.hop(fan, 0.2, 2)
	else:
		snd.play("aww", -10.0)
	var phone := {"kind": "result", "text": _cans(_down) if got > 0 else Locale.t("Daneben"), "emoji": "🏆" if cleared else ("🥫" if got > 0 else "🙈")}
	if cleared:
		phone["party"] = true
	if got > 0:
		phone["points"] = got
	show(pid, phone)
	Room.fx(pid, "vibrate", {"ms": 220 if cleared else 90})
	await sleep(2.4 if got > 0 else 2.0)
	hud.clear_big()
	_count = null


static func _cans(n: int) -> String:
	return Locale.t("1 Büchse") if n == 1 else Locale.t("%d Büchsen") % n


func _advice() -> String:
	if thrown.power > 0.8:
		return Locale.t("Etwas sanfter werfen")
	if thrown.power < 0.3:
		return Locale.t("Etwas mehr Schwung")
	if absf(thrown.spin) > 0.35:
		return Locale.t("Die Kurve war zu stark")
	return Locale.t("Der Schneemann war weg") if round_no == 1 and absf(thrown.angle) < 0.2 else Locale.t("Ziel mehr auf die Büchsen")


func _finale() -> void:
	turn = ""
	hud.active("")
	stall.build(2)
	_set_cam(Cam.FINALE)
	hud.chrome(false)
	var order := players.duplicate()
	order.sort_custom(func(a: String, b: String) -> bool: return pts[a] > pts[b])
	var rows := []
	for i in order.size():
		var pid: String = order[i]
		var rank := i + 1
		if i > 0 and pts[pid] == pts[order[i - 1]]:
			rank = rows[i - 1].rank
		rows.append({"pid": pid, "points": pts[pid], "rank": rank, "note": _cans(log_[pid].cans)})
	hud.podium(rows)
	for r: Dictionary in rows:
		var won: bool = r.rank == 1 and r.points > 0
		show(r.pid, {"kind": "result", "text": Locale.t("Gewonnen!") if won else Locale.t("Platz %d") % r.rank, "points": r.points, "rank": r.rank, "emoji": "🏆" if won else "🥫"})
	snd.play("win")
	snd.play("party", -4.0)
	for i in 5:
		await sleep(0.45 if i == 0 else 0.95)
		var c: Color = Room.color_of(rows[i % mini(rows.size(), 3)].pid)
		stall.lake.firework(Vector3([-14, 13, -2, 22, -24][i], [33, 37, 40, 32, 36][i], -90), c)
		snd.play("iceboom", -8.0, randf_range(1.1, 1.4))
		for r: Dictionary in rows:
			if r.rank == 1:
				stall.lake.hop(stall.fans[players.find(r.pid)], 0.32, 3)
	await sleep(2.6)
	finished.emit(pts, _titles(order))


func _titles(order: Array) -> Array:
	var lines := []
	var had := {}
	var best := func(key: String) -> String:
		var w := ""
		for pid: String in order:
			if log_[pid][key] > 0 and not had.has(pid) and (w == "" or log_[pid][key] > log_[w][key]):
				w = pid
		return w
	var a: String = best.call("cans")
	if a != "":
		had[a] = true
		lines.append(title_for(a, "🥫", "Abräumer", Locale.t("%s hat %s umgeworfen") % [Room.name_of(a), _cans(log_[a].cans)]))
	var b: String = best.call("cheeky")
	if b != "":
		had[b] = true
		lines.append(title_for(b, "⛄", "Schneemannschreck", Locale.t("%s hat den frechen Schneemann erwischt") % Room.name_of(b)))
	# the last one gets something nice too
	var z: String = order[-1]
	if order.size() > 2 and not had.has(z):
		lines.append(title_for(z, "🕊️", "Büchsenfreund", Locale.t("%s hat die meisten Büchsen verschont") % Room.name_of(z)))
	return lines


func abort() -> void:
	finished.emit(pts, [])


# --- phones -----------------------------------------------------------------------------------

func on_input(pid: String, value: Variant, view: Dictionary) -> void:
	if pid == turn and view.get("mode", "") == "swing" and thrown.is_empty() and value is Dictionary:
		thrown = {"power": _num(value.get("power"), 0.0, 0.5), "angle": _num(value.get("angle"), -1.0, 0.0), "spin": _num(value.get("spin"), -1.0, 0.0)}


static func _num(v: Variant, lo: float, fallback: float) -> float:
	if (v is float or v is int) and is_finite(float(v)):
		return clampf(float(v), lo, 1.0)
	return fallback


func on_motion(pid: String, data: Dictionary) -> void:
	if pid == turn and thrown.is_empty() and data.has("aim"):
		aim = _num(data.aim, -1.0, 0.0)


func on_player_joined(pid: String) -> void:
	if not players.has(pid):
		show(pid, {"kind": "wait", "text": Locale.t("Nächstes Spiel bist du dabei"), "emoji": "👋"})


# --- what the cans do ------------------------------------------------------------------------

func _on_smash(at: Vector3, strength: float) -> void:
	_smashed = _clock
	_smash_at = at
	var hit := at.y > Stall.TOP - 0.05 and at.z < 0.6 and at.z > -0.4
	snd.play("snow", -2.0)
	snd.play("thud", lerpf(-12.0, -2.0, strength))
	stall.burst(at, 70, 1.0 + strength, 0.09)
	_shake = maxf(_shake, 0.5 + 0.5 * strength if hit else 0.25)
	_set_cam(Cam.CLOSE)
	if hit:
		_slow_until = _clock + 0.7
	Room.fx(turn, "vibrate", {"ms": 110 if hit else 40})


func _on_fell(gold: bool, at: Vector3) -> void:
	if not _counting:
		return
	_down += 1
	_gold = _gold or gold
	if gold:
		stall.burst(at, 90, 1.8, 0.08, Color(1.0, 0.78, 0.3), true)
		snd.play("chime4", -4.0, 1.15)
	snd.play("tick", -9.0, 1.0 + 0.07 * _down)
	if _count == null:
		_count = hud.big("1", Locale.t("Büchse"))
	else:
		_count.text = str(_down)
		hud.big_sub(Locale.t("Büchsen"))
		UI.bump(_count, 1.18)
	if _down >= 6 and not _great:
		_great = true
		_slow_until = _clock + 1.5
		_set_cam(Cam.GREAT)
		snd.play("ooh", -7.0, 1.05)
		for q in players:
			Room.fx(q, "vibrate", {"ms": 80})


func _on_cheeky(at: Vector3) -> void:
	_cheeky = true
	stall.burst(at, 80, 1.8, 0.10)
	snd.play("plop", -2.0)
	snd.play("wow", -8.0, 1.1)
	_slow_until = _clock + 1.2


func _on_clink(_at: Vector3, strength: float) -> void:
	if _clock - _tin_at < 0.035:
		return
	_tin_at = _clock
	_tin(lerpf(-20.0, -5.0, sqrt(strength)), randf_range(0.85, 1.2))


func _rattle(n: int) -> void:
	for i in mini(n, 8):
		get_tree().create_timer(0.12 + i * 0.055).timeout.connect(_tin.bind(-22.0, 1.0 + i * 0.05))


func _tin(db: float, pitch: float) -> void:
	var a := AudioStreamPlayer.new()
	a.bus = "Effects"
	a.stream = _tins.pick_random()
	a.volume_db = db
	a.pitch_scale = pitch * lerpf(0.7, 1.0, _slow)
	a.finished.connect(a.queue_free)
	add_child(a)
	a.play()


## An empty tin: a few partials that do not fit together, and a short rattle at the start.
static func _make_tin(base: float) -> AudioStreamWAV:
	var rate := 22050
	var n := int(rate * 0.32)
	var data := PackedByteArray()
	data.resize(n * 2)
	var parts := [[1.0, 0.5, 13.0], [2.31, 0.36, 18.0], [3.87, 0.24, 26.0], [5.43, 0.16, 38.0]]
	for i in n:
		var t := float(i) / rate
		var v := randf_range(-1.0, 1.0) * exp(-t * 140.0) * 0.5
		for p: Array in parts:
			v += sin(TAU * base * float(p[0]) * t) * float(p[1]) * exp(-t * float(p[2]))
		data.encode_s16(i * 2, int(clampf(v * 0.6, -1.0, 1.0) * 32000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = rate
	s.data = data
	return s


# --- frame -----------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if stall == null:
		return
	# delta follows Engine.time_scale; our own clock must not
	var d := minf(delta / maxf(Engine.time_scale, 0.05), 0.1)
	_clock += d
	var want := (0.22 if _great else 0.34) if _clock < _slow_until else 1.0
	_slow = lerpf(_slow, want, 1.0 - exp(-d * (16.0 if want < _slow else 5.0)))
	if want == 1.0 and _slow > 0.985:
		_slow = 1.0
	Engine.time_scale = _slow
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
	var focus := 9.0
	match _cam:
		Cam.INTRO:
			var u := smoothstep(0.0, 1.0, clampf(_cam_t / 4.4, 0.0, 1.0))
			p = Vector3(-7.5, 4.6, 13.0).lerp(Vector3(0.4, 2.2, 9.0), u) + Vector3(0, sin(u * PI) * 0.6, 0)
			l = Vector3(3.0, 4.5, -20.0).lerp(Vector3(0, 2.1, 0), u)
			fov = lerpf(48.0, 36.0, u)
			rate = 60.0
			focus = lerpf(16.0, 9.0, u)
		Cam.AIM:
			p = Vector3(0.0, 2.15, 9.3) + breathe
			l = Vector3(0.0, 1.95, 0.0)
			fov = 29.0
			rate = 3.4
		Cam.FLY:
			var b := stall.ball
			if b:
				var q := b.position
				p = Vector3(q.x * 0.7 + 0.35 * _side, q.y + 0.40, maxf(q.z + 2.3, 3.4))
				l = Vector3(q.x * 0.5, 1.5, 0.0)
			fov = 42.0
			rate = 9.0
			focus = 4.5
		Cam.CLOSE:
			p = Vector3(_side * (1.1 + 0.10 * _cam_t), 1.95, 4.5) + breathe * 0.5
			l = Vector3(_smash_at.x * 0.3, 1.80, 0.0)
			fov = 46.0
			rate = 3.6
			focus = 4.6
		Cam.GREAT:
			p = Vector3(_side * (1.35 + 0.22 * _cam_t), 1.45 + 0.05 * _cam_t, 3.4)
			l = Vector3(0.0, 1.85, 0.0)
			fov = 52.0
			rate = 4.5
			focus = 3.6
		Cam.FINALE:
			var a := 0.12 - _cam_t * 0.02
			p = Vector3(sin(a) * 9.0 - 0.6, 1.7 + 0.03 * _cam_t, cos(a) * 9.6)
			l = Vector3(-2.3, 3.4, -4.0)
			fov = 48.0
			rate = 1.7
	var k := 1.0 if snap else 1.0 - exp(-d * rate)
	_pos = _pos.lerp(p, k)
	_look = _look.lerp(l, k)
	_fov = lerpf(_fov, fov, k)
	_focus = lerpf(_focus, focus, k)
	_shake = move_toward(_shake, 0.0, d * 2.4)
	var sh := Vector3(sin(t * 71.0), sin(t * 83.0 + 2.0), 0) * _shake * _shake * 0.04
	var cam := stall.lake.cam
	cam.position = _pos + sh
	cam.look_at(_look + sh * 0.5)
	cam.fov = _fov
	stall.lake.focus(_focus)
