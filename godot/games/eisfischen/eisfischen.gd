extends Game
## Eisfischen: one stream of fish for everybody, seen as shadows under the ice with their
## worth written on them. Three rounds, the last one doubles everything.
##  - Yank when a fish is under your own hole. Right in the middle ("Genau!") adds 1, or 2 for a big one.
##  - A line is busy for a while after each catch: take the small one now or wait for the
##    big one behind it? Whoever sits earlier in the stream can snatch it.
##  - Big ones fight: rub to reel, let go while they pull. Reeling on is quicker (Turbo),
##    but too much tears the line and the fish swims on to the neighbours.
##  - Too early, too late or no fish at all: junk with a joke; every third piece is a flea market.
##  - Robbi the seal robs whoever leads and gives it to the last one, unless chased away.

const Pond := preload("res://games/eisfischen/pond.gd")
const Stream := preload("res://games/eisfischen/stream.gd")
const Hud := preload("res://games/eisfischen/hud.gd")
const Howto := preload("res://games/eisfischen/howto.gd")
const Sound := preload("res://assets/winter/audio.gd")

## sec, seal and gold: seconds since the round began.
const ROUNDS := [
	{"name": "Zum Aufwärmen", "sub": "Wer zieht im richtigen Moment?", "sec": 42.0, "seal": [], "gold": []},
	{"name": "Die Grossen kommen", "sub": "Warten lohnt sich!", "sec": 52.0, "seal": [12.0, 34.0], "gold": [24.0]},
	{"name": "Finale", "sub": "Alles zählt doppelt!", "sec": 52.0, "seal": [14.0, 36.0], "gold": [8.0, 28.0]},
]
const LAG := 0.18              # a yank is measured, sent and seen a little late
const NEAR := 0.45             # this much outside the window still counts as "too early / too late"
const GENAU := 0.40            # part of the window that counts as right in the middle
const PULL_EVERY := 1.7        # a fighting fish pulls this often …
const PULL_SEC := 0.95         # … for this long
const GRACE := 0.35            # time to notice that it pulls
const FIGHT_SEC := 12.0
const TURBO_SEC := 4.9         # landed faster than this: bonus
const TURBO := 2
const MARKET := 4              # points for every third piece of junk
const SEAL_V := 2.0
const SEAL_UP := 2.8           # seconds to chase him away
const SEAL_PRIZE := 2
const SEAL_MOST := 16          # a dearer fish is too heavy for him

signal tick(delta: float)

enum { READY, FIGHT, REEL, PAUSE, IDLE }

static var _taught := {}
static var bot_style := []     # tests: skill 0..1 per seat, -1 = yanks blindly

var pond: Pond
var hud: Hud
var snd: Sound
var stream := Stream.new()
var st := {}                   # pid -> state, see _enter()
var playing := false
var _open := false             # the bell has not rung yet
var factor := 1

var _speed := 1.0
var _clock := 0.0
var _cam := 0
var _cam_t := 0.0
var _winner := 0
var _pos := Vector3.ZERO
var _look := Vector3.ZERO
var _fov := 40.0
var _punch := 0.0
var _over := false
var _last_round := false
var _new: Array[String] = []   # joined in the middle of a round
var _junk := []                # bag of junk, so everything turns up
var _seal := {}                # {s: "come"/"wait"/"up"/"go", pid, x, lane, dir, t}


func start(p_players: Array[String]) -> void:
	super(p_players)
	if DisplayServer.get_name() == "headless":
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--bot-speed="):
				_speed = maxf(1.0, float(a.substr(12)) * 0.5)
	pond = Pond.new()
	add_child(pond)
	pond.setup(players.map(func(q): return Room.color_of(q)))
	hud = Hud.new()
	add_child(hud)
	snd = Sound.new()
	add_child(snd)
	for pid in players:
		_enter(pid)
	_camera(0.0, true)
	_play()


func _enter(pid: String) -> void:
	var i := st.size()
	st[pid] = {"i": i, "s": IDLE, "t": 0.0, "wait": 1.0, "kind": "egli", "genau": false, "at": -10.0,
		"pts": 0, "n": 0, "best": 0.0, "best_kind": "", "junk": 0, "big": 0, "exact": 0, "chased": 0, "robbed": 0, "tore": 0,
		"rub": 0.0, "won": 0.0, "strain": 0.0, "down": false, "near": 0, "miss": "",
		"skill": bot_style[i] if i < bot_style.size() else [0.85, 0.4, 0.65, 0.25, 0.75][i % 5], "plan": {}, "blind": 2.0, "brave": 0.0}


func _play() -> void:
	wait_all(Locale.t("Gleich geht's los"), "🎣")
	hud.title(Locale.t("Eisfischen"), Locale.t("Wer holt die dicksten Fische aus dem Eis?"))
	await sleep(0.6)
	pond.splash(pond.spots[0], 0.1)           # first use builds the effects while the title is up
	pond.lake.firework(Vector3(-4, -14, -330), Color.BLACK, 0.0)
	var warm := []
	for k in Pond.CATCH:
		var n := pond.make(k)
		n.position = Vector3(0, 1.0, -14.0)
		n.scale = Vector3.ONE * 0.02
		warm.append(n)
	await sleep(0.4)
	for n in warm:
		n.queue_free()
	await sleep(3.6)
	hud.clear_title()
	_set_cam(1)
	if not players.all(func(q): return _taught.has(q)):
		for i in Howto.STEPS.size():
			hud.explain(i)
			snd.play("tick", -8.0)
			show_all({"kind": "wait", "title": Locale.t("So geht's"), "text": Locale.t(Howto.STEPS[i][0]), "sub": Locale.t(Howto.STEPS[i][1]), "emoji": Howto.STEPS[i][2]})
			await sleep(4.2)
		hud.explain(-1)
		for q in players:
			_taught[q] = true
	hud.build(players)
	for i in ROUNDS.size():
		_last_round = i == ROUNDS.size() - 1
		_make_room()
		await _round(i)
		if Room.count_online() == 0 or players.is_empty():
			break
		if not _last_round:
			await _between()
	await _finale()


## Seats for those who joined since the last round.
func _make_room() -> void:
	for pid in _new:
		if Room.p(pid).is_empty() or st.has(pid) or st.size() >= 10:
			continue
		players.append(pid)
		_enter(pid)
		pond.grow(Room.color_of(pid))
		hud.add_plate(pid, st.size())
	_new.clear()


func _round(i: int) -> void:
	var r: Dictionary = ROUNDS[i]
	factor = 2 if _last_round else 1
	hud.clock(r.sec)
	hud.news("%s: %s" % [Locale.t(r.name), Locale.t(r.sub)], 3, 3.4)
	if factor == 2:
		hud.rush()
	snd.play("ring", -6.0)
	stream.setup(pond.spots.map(func(s): return s.pos), i)
	playing = true
	for pid in players:
		_ready_again(pid)
		Room.fx(pid, "vibrate", {"ms": 90})
	var t := 0.0
	var empty := 0.0
	var seals: Array = r.seal.duplicate()
	var golds: Array = r.gold.duplicate()
	while true:
		var d: float = await tick
		t += d
		empty = empty + d if Room.online().is_empty() else 0.0
		if empty > 8.0 or players.is_empty():
			break
		# whoever has a big one on the hook when the bell rings may still land it
		if t > r.sec and (t > r.sec + 7.0 or not players.any(func(q): return st[q].s == FIGHT)):
			break
		_open = t < r.sec
		hud.clock(r.sec - t)
		if not seals.is_empty() and t > seals[0] and _seal.is_empty():
			seals.pop_front()
			_send_seal()
		if not golds.is_empty() and t > golds[0]:
			golds.pop_front()
			_send_gold()
		stream.step(d, t < r.sec - 3.0)
		_step_seal(d)
		for pid in players.duplicate():
			_update(pid, d, t < r.sec)
		_shadows()
	playing = false
	snd.play("bell", -12.0)
	stream.fish.clear()
	_seal = {}
	pond.seal.hide()
	pond.shadows = []
	hud.tags([])
	for pid in players:
		hud.reel(pid, -1.0)
		hud.hush(pid)
		if st[pid].s != REEL:
			st[pid].s = IDLE


func _rows() -> Array:
	var order := players.duplicate()
	order.sort_custom(func(a, b): return st[a].pts > st[b].pts if st[a].pts != st[b].pts else st[a].best > st[b].best)
	var rows := []
	for i in order.size():
		var pid: String = order[i]
		var rank := i + 1
		if i > 0 and st[pid].pts == st[order[i - 1]].pts:
			rank = rows[i - 1].rank
		var note := "%s %s kg" % [Locale.t(st[pid].best_kind), _kg(st[pid].best)] if st[pid].best > 0.0 else (Locale.t("%d-mal Fundbüro") % st[pid].junk if st[pid].junk > 0 else Locale.t("geniesst die Aussicht"))
		rows.append({"pid": pid, "points": st[pid].pts, "rank": rank, "note": note})
	return rows


func _between() -> void:
	wait_all(Locale.t("Pause: Tee trinken"), "🫖")
	await sleep(1.9)           # let the last catch land
	var rows := _rows()
	hud.table(rows)
	snd.play("applause", -9.0)
	for r in rows:
		show(r.pid, {"kind": "result", "text": Locale.t("Platz %d") % r.rank, "points": r.points, "rank": r.rank, "sub": r.note, "emoji": "🎣"})
	await sleep(4.6)
	hud.table([])


# --- one player's line -----------------------------------------------------------------------

func _spot(pid: String) -> Pond.Spot:
	return pond.spots[st[pid].i]


func _ask(pid: String) -> void:
	show(pid, {"kind": "motion", "mode": "yank", "title": Locale.t("Eisfischen"), "prompt": Locale.t("Schau auf den Fernseher!"),
		"hint": Locale.t("Fisch unter deinem Loch? Handy hochreissen!")})


func _ready_again(pid: String) -> void:
	var s: Dictionary = st[pid]
	s.s = READY
	s.t = 0.0
	s.near = 0
	s.plan = {}
	s.blind = randf_range(0.8, 3.2)
	_ask(pid)


func _busy(pid: String, sec: float) -> void:
	st[pid].s = PAUSE
	st[pid].t = 0.0
	st[pid].wait = sec


func _update(pid: String, d: float, open: bool) -> void:
	var s: Dictionary = st[pid]
	var sp := _spot(pid)
	s.t += d
	match s.s:
		READY:
			var f := stream.at(sp.pos, 0.0)
			var deep := 0.0
			if not f.is_empty():
				deep = 1.0 - 0.75 * absf(stream.off(f, sp.pos)) / Stream.reach(f.kind)
				if s.near != f.id:
					s.near = f.id
					sp.ring = 0.0
					snd.play("plop", -15.0, 1.25 - 0.05 * Pond.CATCH[f.kind].pts)
					Room.fx(pid, "vibrate", {"ms": 60 + 30 * Pond.CATCH[f.kind].pts})
			sp.dunk = lerpf(sp.dunk, deep, 1.0 - exp(-d * 18.0))
			sp.bend = lerpf(sp.bend, 0.05 + 0.25 * deep, 1.0 - exp(-d * 12.0))
			sp.stir = lerpf(sp.stir, deep, 1.0 - exp(-d * 8.0))
			sp.lift = lerpf(sp.lift, 0.0, 1.0 - exp(-d * 5.0))
			if open and Bots.is_bot(pid) and Room.p(pid).get("online", false):
				_bot(pid, d)
		FIGHT:
			_fight(pid, d)
		REEL:
			sp.bend = lerpf(sp.bend, 0.24 + 0.04 * sin(_clock * 13.0), 1.0 - exp(-d * 9.0))
			sp.stir = maxf(0.0, sp.stir - d * 2.0)
		PAUSE, IDLE:
			sp.dunk = lerpf(sp.dunk, 0.0, 1.0 - exp(-d * 9.0))
			sp.bend = lerpf(sp.bend, 0.05, 1.0 - exp(-d * 7.0))
			sp.lift = lerpf(sp.lift, 0.0, 1.0 - exp(-d * 5.0))
			sp.stir = maxf(0.0, sp.stir - d * 2.0)
			if s.s == PAUSE and s.t > s.wait and open:
				_ready_again(pid)


func on_input(pid: String, _value: Variant, view: Dictionary) -> void:
	if view.get("mode", "") == "yank" and st.has(pid) and not Bots.is_bot(pid):      # bots pull by themselves, see _bot()
		_pull(pid, LAG)


## Somebody yanks: everything that can come of it.
func _pull(pid: String, lag: float) -> void:
	var s: Dictionary = st[pid]
	if not playing or not _open or s.s != READY:
		return
	var sp := _spot(pid)
	sp.lift = 0.7
	if _seal.get("s", "") == "up" and _seal.pid == pid:
		_chase(pid)
		return
	var f := stream.at(sp.pos, lag)
	if not f.is_empty():
		stream.fish.erase(f)
		s.kind = f.kind
		s.genau = absf(stream.off(f, sp.pos, lag)) < Stream.reach(f.kind) * GENAU
		s.exact += 1 if s.genau else 0
		_snatched(pid, f)
		if Pond.CATCH[f.kind].has("big"):
			_hook(pid)
		else:
			_catch(pid)
		return
	f = stream.at(sp.pos, lag, NEAR)
	s.miss = Locale.t("Kein Fisch da!")
	if not f.is_empty():               # close, but the fish takes fright
		s.miss = Locale.t("Zu früh!") if stream.off(f, sp.pos, lag) < 0.0 else Locale.t("Zu spät!")
		f.hurry = 0.9
		snd.play("splash2", -14.0, 1.3)
	if _junk.is_empty():
		_junk = Pond.CATCH.keys().filter(func(k): return Pond.CATCH[k].has("junk"))
		_junk.shuffle()
	s.kind = _junk.pop_back()
	s.genau = false
	_catch(pid)


## Did it swim towards somebody who was already waiting for it?
func _snatched(pid: String, f: Dictionary) -> void:
	if Pond.CATCH[f.kind].pts < 6:
		return
	var here := _spot(pid).pos
	for q in players:
		var ahead: float = (_spot(q).pos.x - here.x) * f.dir
		if q != pid and st[q].s == READY and stream.lane_of(_spot(q).pos) == f.lane and ahead > 0.1 and ahead < 3.0:
			hud.news(Locale.t("%s schnappt %s den Fisch vor der Nase weg!") % [Room.name_of(pid), Room.name_of(q)], 1)
			snd.play("ooh", -10.0)
			Room.fx(q, "vibrate", {"ms": 200})
			return


## A big fish is hooked: rub to reel, but not while it pulls.
func _hook(pid: String) -> void:
	var s: Dictionary = st[pid]
	s.s = FIGHT
	s.t = 0.0
	s.rub = 0.0
	s.won = 0.0
	s.strain = 0.0
	s.down = false
	s.brave = randf()
	pond.splash(_spot(pid), 0.8)
	snd.play("splash1", -6.0, 0.8)
	snd.play("reel", -12.0)
	hud.shout(pid, Locale.t("KURBELN!"), "", true)
	Room.fx(pid, "vibrate", {"ms": 160})
	show(pid, {"kind": "motion", "mode": "sweep", "tool": "reel", "title": Locale.t("%s am Haken!") % Locale.t(Pond.CATCH[s.kind].name), "prompt": Locale.t("Kurbeln!"),
		"hint": Locale.t("Schnell reiben. Zieht der Fisch: loslassen!")})


func _fight(pid: String, d: float) -> void:
	var s: Dictionary = st[pid]
	var sp := _spot(pid)
	var phase := fmod(s.t, PULL_EVERY + PULL_SEC)
	var pulls: bool = phase > PULL_EVERY
	var rub: float = s.rub if _clock - s.at < 0.6 else 0.0
	if Bots.is_bot(pid):
		rub = 0.8 if not pulls or s.brave > 0.45 + 0.5 * maxf(s.skill, 0.0) else 0.0
	if pulls != s.down:
		s.down = pulls
		hud.shout(pid, Locale.t("LOSLASSEN!") if pulls else Locale.t("KURBELN!"), "", true, 1.6, pulls)
		if pulls:
			pond.splash(sp, 0.5)
			snd.play("splash2", -9.0, 0.9)
			Room.fx(pid, "vibrate", {"ms": 500})
			Room.fx(pid, "sound", {"name": "wrong"})
			Room.fx(pid, "flash", {"color": "#e8553f"})
	s.won += d * rub / (2.6 * Pond.CATCH[s.kind].big)
	if not pulls:
		s.strain = maxf(0.0, s.strain - d * 0.5)
	elif phase > PULL_EVERY + GRACE and rub > 0.25:
		s.strain += d * rub * 2.7
	sp.stir = 1.0
	sp.dunk = lerpf(sp.dunk, 1.0 if pulls else 0.5, 1.0 - exp(-d * 12.0))
	sp.bend = lerpf(sp.bend, (0.62 if pulls else 0.34) + 0.08 * sin(_clock * 34.0), 1.0 - exp(-d * 12.0))
	hud.reel(pid, clampf(s.won, 0.0, 1.0), s.strain)
	if s.strain >= 1.0:
		s.tore += 1
		_lose(pid, Locale.t("Schnur gerissen!"), Locale.t("Zieht er: loslassen"))
	elif s.won >= 1.0:
		hud.reel(pid, -1.0)
		s.big += 1
		_catch(pid, s.t < TURBO_SEC)
	elif s.t > FIGHT_SEC:
		_lose(pid, Locale.t("Entwischt!"), Locale.t("Schneller kurbeln"))


## It got away and swims on: the next one in the row may have it.
func _lose(pid: String, a: String, b: String) -> void:
	var s: Dictionary = st[pid]
	var sp := _spot(pid)
	var f := stream.add(stream.lane_of(sp.pos), s.kind, [-1.0, 1.0].pick_random(), sp.pos.x)
	f.vis = 1.0
	hud.reel(pid, -1.0)
	hud.shout(pid, a, b, false, 1.8)
	if players.size() > 1:
		hud.news(Locale.t("Der %s von %s ist wieder frei. Wer holt ihn?") % [Locale.t(Pond.CATCH[s.kind].name), Room.name_of(pid)] if s.kind == "hecht" else Locale.t("%s hat die Beute verloren. Wer holt sie?") % Room.name_of(pid), 1)
	snd.play("aww", -10.0)
	pond.splash(sp, 0.7)
	show(pid, {"kind": "wait", "text": a, "sub": b, "emoji": "💥"})
	_busy(pid, 2.0)


func on_motion(pid: String, data: Dictionary) -> void:
	if st.has(pid) and data.has("sweep"):
		var r = data.sweep
		if (r is float or r is int) and is_finite(float(r)):
			st[pid].rub = clampf(float(r), 0.0, 1.0)
			st[pid].at = _clock


func _catch(pid: String, turbo := false) -> void:
	var s: Dictionary = st[pid]
	var sp := _spot(pid)
	var info: Dictionary = Pond.CATCH[s.kind]
	s.s = REEL
	s.t = 0.0
	s.n += 1
	var junk: bool = info.has("junk")
	var kg := 0.0
	var gain: int = info.pts
	var why: String = s.miss
	if junk:
		s.junk += 1
		if s.junk % 3 == 0:
			gain = MARKET * factor
			why = Locale.t("%s Flohmarkt +%d") % [why, gain]
	else:                    # the better the pull, the heavier the fish
		kg = lerpf(info.kg[0], info.kg[1], clampf((0.55 if s.genau else 0.15) + (0.25 if turbo else 0.0) + randf() * 0.2, 0.0, 1.0))
		if kg > s.best:
			s.best = kg
			s.best_kind = info.name
		why = ""
		if s.genau:
			gain += 2 if info.has("big") else 1
			why = Locale.t("Genau!") + " "
		if turbo:
			gain += TURBO
			why += Locale.t("Turbo!") + " "
		gain *= factor
		why += "+%d" % gain
	s.pts += gain
	Room.send_standing(_points(), players)
	hud.hush(pid)
	pond.splash(sp, 1.0 if info.pts >= 6 else 0.6)
	snd.play("splash_big" if info.pts >= 6 else "splash1", -5.0, randf_range(0.95, 1.1))
	snd.play("reel", -14.0, 1.25)
	Room.fx(pid, "vibrate", {"ms": 160})
	var item_name := Locale.t(info.name)
	var sub: String
	if junk and gain > 0:
		sub = Locale.t("Drei Fundstücke: Flohmarkt!")
	elif info.has("joke"):
		sub = Locale.t(info.joke)
	elif s.genau:
		sub = Locale.t("Genau im richtigen Moment!")
	elif info.has("big"):
		sub = Locale.t("Stark gekurbelt!")
	else:
		sub = Locale.t("Genau in der Mitte gäbe es mehr")
	show(pid, {"kind": "result", "text": "%s %s" % [s.miss, item_name] if junk else "%s %s kg" % [item_name, _kg(kg)], "sub": sub,
		"points": gain, "emoji": info.emoji if junk else ("🐑" if s.kind == "schaf" else ("🏆" if info.pts >= 8 else "🐟"))})
	_land(pid, s.kind, kg, gain, why)


static func _kg(v: float) -> String:
	var weight := "%.1f" % v
	return weight if Locale.code == "en" else weight.replace(".", ",")


func _land(pid: String, kind: String, kg: float, gain: int, why: String) -> void:
	var s: Dictionary = st[pid]
	var sp := _spot(pid)
	var info: Dictionary = Pond.CATCH[kind]
	var junk: bool = info.has("junk")
	var item := pond.make(kind)
	sp.prize = item
	sp.dunk = 0.0
	var t := 0.0
	var told := false
	var from := sp.pos + Vector3(0, -0.25 - info.size * 0.6, 0)
	var spin := randf_range(-1.0, 1.0)
	while t < 1.75:
		t += await tick
		var u := clampf(t / 0.55, 0.0, 1.0)
		var e := 1.0 + 2.2 * pow(u - 1.0, 3.0) + 1.2 * pow(u - 1.0, 2.0)          # overshoots, then settles
		sp.lift = lerpf(sp.lift, 1.0 if t < 0.5 else 0.55, 0.2)
		var hang := pond.rod_point(sp, 1.0) + Vector3(0, -0.42, 0)
		sp.hook = from.lerp(hang + Vector3(0.10 * sin(t * 5.0) * exp(-t), 0, 0.25), e)
		item.position = sp.hook + Vector3(0, -0.05, 0)
		item.rotation = Vector3(0.10 * sin(t * 8.0), (1.0 - exp(-t * 2.0)) * spin * 1.2 + 0.35, 0.22 * sin(t * 9.0) * exp(-t * 0.9))
		if t > 0.40 and not told:
			told = true
			if pid in players:
				hud.shout(pid, Locale.t(info.name) if junk or kind == "schaf" else "%s  %s kg" % [Locale.t(info.name), _kg(kg)], why, false, 1.7)
				hud.points(pid, s.pts)
				_crown()
			if info.has("joke"):
				hud.news(Locale.t("%s fischt: %s! «%s»") % [Room.name_of(pid), Locale.t(info.name), Locale.t(info.joke)], 1 if kind == "schaf" else 0)
			if info.pts >= 6:
				snd.play("wow", -8.0)
				snd.play("chime4", -8.0)
				_punch = 1.0
				for q in players:          # everybody jumps for the big ones
					pond.lake.hop(_spot(q).man, 0.3 if q == pid else 0.1, 3 if q == pid else 1)
			elif junk:
				snd.play("aww", -13.0, 1.15)
				snd.play("chime1", -12.0, 0.8)
			else:
				snd.play("chime%d" % clampi(info.pts, 1, 4), -9.0)
				pond.lake.hop(sp.man, 0.16, 2)
	sp.prize = null
	pond.lay_down(sp, item, kind, gain)
	snd.play("snow", -14.0, 1.3)
	if s.s == REEL:
		_busy(pid, 0.6)


func _leader() -> String:
	var best := ""
	for pid in players:
		if st[pid].pts > 0 and (best == "" or st[pid].pts > st[best].pts):
			best = pid
	return best


func _crown() -> void:
	hud.lead(_leader())


# --- guests -------------------------------------------------------------------------------------

func _send_gold() -> void:
	for k in stream.lanes.size():      # one per row, so nobody watches from the wrong bench
		stream.add(k, "gold", [-1.0, 1.0].pick_random())
	hud.news(Locale.t("✨ Goldforelle: %d Punkte, aber schnell!") % (Pond.CATCH.gold.pts * factor), 2)
	snd.play("bell", -9.0, 1.2)
	for pid in players:
		Room.fx(pid, "flash", {"color": "#f6bd4b"})


## Robbi sets off to whoever leads now.
func _send_seal() -> void:
	var who := ""
	for pid in players:
		if Room.p(pid).get("online", false) and st[pid].pts > 0 and (who == "" or st[pid].pts > st[who].pts):
			who = pid
	if who == "":
		return
	var hole := _spot(who).pos
	var lane := stream.lane_of(hole)
	var dir: float = 1.0 if hole.x > 0.0 else -1.0        # the long way, so that everybody sees him
	var l: Array = stream.lanes[lane]
	_seal = {"s": "come", "pid": who, "lane": lane, "dir": dir, "t": 0.0, "x": l[0].x - Stream.EDGE if dir > 0.0 else l[-1].x + Stream.EDGE, "bot": randf()}
	hud.news(Locale.t("🦭 Robbi will zu %s: Wer führt, wird beklaut!") % Room.name_of(who), 2, 4.0)
	snd.play("ooh", -8.0, 0.8)


func _step_seal(d: float) -> void:
	if _seal.is_empty():
		return
	var pid: String = _seal.pid
	_seal.t += d
	if not st.has(pid) or pid not in players or not Room.p(pid).get("online", false):
		if _seal.s != "go":
			_seal_off()
	var hole: Vector3 = pond.spots[st[pid].i].pos
	match _seal.s:
		"come":
			_seal.x += _seal.dir * SEAL_V * d
			if (_seal.x - hole.x) * _seal.dir >= 0.0:
				_seal.x = hole.x
				_seal.s = "wait"
				_seal.t = 0.0
		"wait":                       # he only comes up when the line is free
			if st[pid].s == READY:
				_seal.s = "up"
				_seal.t = 0.0
				pond.seal.position = hole + Vector3(0, -1.3, 0.05)
				pond.seal.show()
				pond.splash(_spot(pid), 1.0)
				snd.play("splash_big", -5.0, 0.9)
				hud.shout(pid, Locale.t("ROBBI! ZIEH!"), "", true, 1.6, true)
				_ask(pid)
				Room.fx(pid, "vibrate", {"ms": 400})
				Room.fx(pid, "flash", {"color": "#e8553f"})
			elif _seal.t > 9.0:
				_seal_off()
		"up":
			var y := lerpf(-1.3, 0.0, 1.0 - pow(1.0 - clampf(_seal.t / 0.35, 0.0, 1.0), 3.0))
			pond.seal.position = hole + Vector3(0.02 * sin(_clock * 7.0), y + 0.03 * sin(_clock * 5.0), 0.05)
			pond.seal.rotation = Vector3(0, 0.55 * sin(_seal.t * 3.2), 0.08 * sin(_seal.t * 6.0))
			if Bots.is_bot(pid) and _seal.t > 1.2 and _seal.bot < 0.35 + 0.5 * maxf(st[pid].skill, 0.0):
				_pull(pid, 0.0)
			elif _seal.t > SEAL_UP + LAG:
				_rob(pid)
		"go":
			_seal.x += _seal.dir * SEAL_V * 1.6 * d
			if pond.seal.visible:
				pond.seal.position.y -= d * 4.0
				if pond.seal.position.y < -1.4:
					pond.seal.hide()
			if _seal.t > 5.0:
				_seal = {}


func _seal_off() -> void:
	_seal.s = "go"
	_seal.t = 0.0


func _chase(pid: String) -> void:
	var s: Dictionary = st[pid]
	var gain := SEAL_PRIZE * factor
	_seal_off()
	s.chased += 1
	s.pts += gain
	pond.splash(_spot(pid), 1.0)
	hud.shout(pid, Locale.t("Husch, Robbi!"), "+%d" % gain, false, 1.8)
	hud.points(pid, s.pts)
	hud.news(Locale.t("%s verjagt Robbi! Er lässt vor Schreck %d Punkte fallen.") % [Room.name_of(pid), gain], 2)
	snd.play("cheer", -8.0)
	pond.lake.hop(_spot(pid).man, 0.25, 3)
	Room.send_standing(_points(), players)
	show(pid, {"kind": "result", "text": Locale.t("Husch, Robbi!"), "sub": Locale.t("Deine Fische sind sicher"), "points": gain, "emoji": "🦭"})
	_busy(pid, 1.6)


## He takes the best fish he can carry and gives it to whoever is last.
func _rob(pid: String) -> void:
	var s: Dictionary = st[pid]
	var sp := _spot(pid)
	_seal_off()
	var best := {}
	for l: Dictionary in sp.loot:
		if not Pond.CATCH[l.kind].has("junk") and l.gain > 0 and l.gain <= SEAL_MOST and (best.is_empty() or l.gain > best.gain):
			best = l
	pond.splash(sp, 0.8)
	if best.is_empty():
		hud.shout(pid, Locale.t("Nichts zu holen!"), "", false, 1.5)
		_ready_again(pid)
		return
	sp.loot.erase(best)
	var gain: int = mini(best.gain, s.pts)
	var fish: String = Locale.t(Pond.CATCH[best.kind].name)
	s.pts -= gain
	s.robbed += 1
	var to := ""
	for q in players:
		if q != pid and Room.p(q).get("online", false) and (to == "" or st[q].pts < st[to].pts):
			to = q
	if to != "":
		st[to].pts += gain
		pond.lay_down(_spot(to), best.item, best.kind, gain)
		hud.shout(to, Locale.t("Geschenk von Robbi!"), "%s +%d" % [fish, gain], false, 2.2)
		hud.points(to, st[to].pts)
		Room.fx(to, "sound", {"name": "correct"})
		Room.fx(to, "vibrate", {"ms": 200})
		pond.lake.hop(_spot(to).man, 0.25, 3)
		hud.news(Locale.t("🦭 Robbi klaut bei %s und beschenkt %s: %s +%d") % [Room.name_of(pid), Room.name_of(to), fish, gain], 2, 4.0)
	else:
		best.item.queue_free()
		hud.news(Locale.t("🦭 Robbi hat den Znacht gefunden: %s −%d") % [fish, gain], 2, 4.0)
	hud.shout(pid, Locale.t("Geklaut!"), "%s −%d" % [fish, gain], false, 2.2)
	hud.points(pid, s.pts)
	_crown()
	snd.play("wow", -7.0)
	Room.send_standing(_points(), players)
	show(pid, {"kind": "wait", "text": Locale.t("Robbi hat geklaut!"), "sub": Locale.t("Nächstes Mal schnell hochreissen"), "emoji": "🦭"})
	_busy(pid, 1.6)


## Everything dark under the ice, and the numbers that swim along.
func _shadows() -> void:
	var out := []
	var tags := []
	var cam := pond.lake.cam
	if not _seal.is_empty() and _seal.s in ["come", "wait"]:
		var z := stream.z_at(_seal.lane, _seal.x)
		var turn: float = 0.0 if _seal.dir > 0.0 else PI
		if _seal.s == "wait":          # circles below the hole
			turn = _clock * 2.0
		out.append({"x": _seal.x + (0.9 * sin(turn) if _seal.s == "wait" else 0.0), "z": z - (0.7 * cos(turn) if _seal.s == "wait" else 0.0), "turn": turn, "vis": 1.0, "kind": "robbe", "phase": 0.0})
	for f: Dictionary in stream.fish:
		out.append(f)
		tags.append({"id": f.id, "pts": Pond.CATCH[f.kind].pts, "show": Pond.CATCH[f.kind].pts * factor, "vis": f.vis,
			"at": cam.unproject_position(Vector3(f.x, 0.0, f.z + 0.12))})
	for pid in players:
		if st[pid].s == FIGHT:         # it runs round and round on the line
			var a: float = st[pid].t * 4.2
			var p := _spot(pid).pos
			out.append({"x": p.x + 0.75 * sin(a), "z": p.z - 0.6 * cos(a), "turn": a, "vis": 0.9, "kind": st[pid].kind, "phase": 0.0})
	pond.shadows = out
	hud.tags(tags)


# --- bots ---------------------------------------------------------------------------------------

func _bot(pid: String, d: float) -> void:
	var s: Dictionary = st[pid]
	var hole := _spot(pid).pos
	if _seal.get("s", "") == "up" and _seal.pid == pid:
		return
	if s.skill < 0.0:                  # looks nowhere, just yanks
		s.blind -= d
		if s.blind <= 0.0:
			_pull(pid, 0.0)
		return
	for f: Dictionary in stream.fish:
		var o: float = stream.off(f, hole)
		var r := Stream.reach(f.kind)
		if o == INF or o < -r - 0.7 or o > r:
			continue
		if not s.plan.has(f.id):
			var take := true
			for g: Dictionary in stream.fish:      # something much better right behind?
				var eta: float = -stream.off(g, hole) / g.v
				if g.lane == f.lane and Pond.CATCH[g.kind].pts >= Pond.CATCH[f.kind].pts * 2 and eta > 0.0 and eta < 3.4 and randf() < s.skill:
					take = false
			s.plan[f.id] = randfn(0.0, lerpf(0.85, 0.25, s.skill)) * r if take else INF
		if o >= s.plan[f.id]:
			_pull(pid, 0.0)
			return


# --- the end ----------------------------------------------------------------------------------

func _finale() -> void:
	wait_all(Locale.t("Feierabend auf dem Eis"), "🎣")
	await sleep(1.9)       # let the last catch land
	hud.clear_play()
	var rows := _rows()
	if rows.is_empty():
		_finish()
		return
	_winner = st[rows[0].pid].i
	_set_cam(2)
	hud.podium(rows)
	for r in rows:
		show(r.pid, {"kind": "result", "text": Locale.t("Gewonnen!") if r.rank == 1 and r.points > 0 else Locale.t("Platz %d") % r.rank, "points": r.points, "rank": r.rank, "sub": r.note,
			"party": r.rank == 1 and r.points > 0, "emoji": "🏆" if r.rank == 1 and r.points > 0 else "🎣"})
	snd.play("win")
	snd.play("party", -4.0)
	for i in 5:
		await sleep(0.45 if i == 0 else 0.95)
		pond.lake.firework(Vector3([4, 16, -9, 24, -2][i], [33, 37, 40, 32, 36][i], -90), Room.color_of(rows[i % mini(rows.size(), 3)].pid))
		snd.play("iceboom", -8.0, randf_range(1.1, 1.4))
		pond.lake.hop(pond.spots[_winner].man, 0.3, 3)
	await sleep(2.6)
	_finish()


func _finish() -> void:
	if not _over:
		_over = true
		finished.emit(_points(), _lines())


func _points() -> Dictionary:
	var out := {}
	for pid in players:
		out[pid] = st[pid].pts
	return out


func _lines() -> Array:
	var out := []
	var taken := []
	for q: Array in [
		["best", "🎣", "Dicker Fisch", "%s fing: %s mit %s kg", 0.1],
		["junk", "🥾", "Fundbüro", "%s zog %d-mal Gerümpel aus dem See", 3],
		["chased", "🦭", "Robbenschreck", "%s verjagte Robbi %d-mal", 1],
		["exact", "🎯", "Auf den Punkt", "%s zog %d-mal genau im richtigen Moment", 4],
		["robbed", "🐟", "Robbis Liebling", "%s wurde %d-mal beklaut", 1],
		["tore", "💥", "Schnurzerreisser", "%s riss %d-mal die Schnur", 2],
	]:
		var who := ""
		for pid in players:
			if pid not in taken and st[pid][q[0]] >= q[4] and (who == "" or st[pid][q[0]] > st[who][q[0]]):
				who = pid
		if who != "":
			taken.append(who)
			var values := [Room.name_of(who), st[who][q[0]]]
			if q[0] == "best":
				values = [Room.name_of(who), Locale.t(st[who].best_kind), _kg(st[who].best)]
			out.append(title_for(who, q[1], q[2], Locale.t(q[3]) % values))
	return out


func abort() -> void:
	playing = false
	_finish()


func on_player_joined(pid: String) -> void:
	if players.has(pid):
		return
	if _last_round or st.size() >= 10:
		show(pid, {"kind": "wait", "text": Locale.t("Schön, bist du da!"), "sub": Locale.t("Beim nächsten Spiel bist du dabei."), "emoji": "👋"})
	else:
		if pid not in _new:
			_new.append(pid)
		show(pid, {"kind": "wait", "text": Locale.t("Schön, bist du da!"), "sub": Locale.t("In der nächsten Runde bist du dabei."), "emoji": "👋"})


func on_player_left(pid: String) -> void:
	if Room.p(pid).is_empty():        # removed for good; the snowman stays and watches
		_new.erase(pid)
		players.erase(pid)
		if st.has(pid):
			hud.drop_plate(pid)


# --- frame ------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if pond == null:
		return
	var d := minf(delta, 0.1) * _speed
	_clock += d
	tick.emit(d)
	if not is_inside_tree():
		return
	_camera(d, false)
	pond.animate(d)
	if hud and not hud.plates.is_empty():
		var cam := pond.lake.cam
		for pid in players:
			var sp := _spot(pid)
			hud.place(pid, cam.unproject_position(sp.pos + Vector3(0, 0, 0.62)), cam.unproject_position(sp.man.position + Vector3(0.1, 1.95, 0)), pond.spots.size() > 4 and sp.pos.z < 0.0)


func sleep(sec: float) -> void:
	var t := 0.0
	while t < sec:
		t += await tick


func _set_cam(c: int) -> void:
	_cam = c
	_cam_t = 0.0


func _camera(d: float, snap: bool) -> void:
	_cam_t += d
	var n := pond.spots.size()
	var wide := (n - 1) / 7.0  # 1 = eight people, a little more for ten
	var p: Vector3
	var l: Vector3
	var fov := 36.0
	var rate := 2.4
	var focus := 10.0
	match _cam:
		0:
			var u := smoothstep(0.0, 1.0, clampf(_cam_t / 5.6, 0.0, 1.0))
			p = Vector3(9.0, 4.6, 7.0).lerp(Vector3(0, 3.4 + 1.5 * wide, 7.4 + 4.4 * wide), u)
			l = Vector3(-6.0, 5.6, -30.0).lerp(Vector3(0, 0.9, -1.0), u)
			fov = 44.0
			rate = 60.0
		1:
			p = Vector3(-0.3 + sin(_clock * 0.11) * 0.35, lerpf(3.3, 5.1, wide), lerpf(7.0, 11.0, wide))
			l = Vector3(-0.3 + sin(_clock * 0.11) * 0.12, lerpf(1.05, 1.8, wide), -0.6)
			fov = lerpf(39.0, 42.0, minf(wide, 1.0)) - 2.0 * _punch
			focus = p.z + 0.3
		2:
			var s := pond.spots[_winner]
			p = s.pos + Vector3(-2.6 + 0.06 * _cam_t, 1.25, 4.9)
			l = s.pos + Vector3(-2.55, 1.75, -1.0)
			fov = 44.0
			focus = 5.4
			if n > 4 and s.pos.z < 0.0:        # back row: stand between the two in front
				p = s.man.position + Vector3(0.25 + 0.03 * _cam_t, 1.35, 3.7)
				l = p + Vector3(-1.25, 0.22, -3.7)
				focus = 3.7
			rate = 1.8
	_punch = move_toward(_punch, 0.0, d * 0.7)
	var k := 1.0 if snap else 1.0 - exp(-d * rate)
	_pos = _pos.lerp(p, k)
	_look = _look.lerp(l, k)
	_fov = lerpf(_fov, fov, k)
	var cam := pond.lake.cam
	cam.position = _pos
	cam.look_at(_look)
	cam.fov = _fov
	pond.lake.focus(focus, 1.4)
