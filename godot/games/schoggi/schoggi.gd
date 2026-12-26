extends "res://scenes/kit/prompt_game.gd"
## Heissi Schoggi.  The phone is a cup filled to the brim. Slow music: do what the
## TV says and spill nothing. Fast music: the cup forgives more, so make the
## others wobble, gently. Nobody drops out; most left in the cup wins.
## Whoever stays on the sofa gets a version for sitting.
##
## The phone (motion mode "cup") streams j = how high the chocolate sloshes
## (1 = far over the rim), a = how much the phone moves, x/y = its lean.
##
## Points per round: one for every 20 % left, 2 more for the fullest cup.

const Bar := preload("res://games/schoggi/bar.gd")
const MOVES := "res://games/schoggi/moves.json"
const ROUNDS := 3
const SEG_SEC := 9.5
const SLOW := 0.34          # slosh that is still safe
const FAST := 0.80
const LOSS := 0.34          # share of the cup lost per second and unit above that
const MOST := 0.22          # and never more than this per second
const STILL := 0.009        # less than any hand: the phone lies on the table
const MOVED := 0.10         # doing what the TV says takes at least this

var state := {}
var seats := {}   # pid -> true when sitting
var _row: Control
var _live := false
var _limit := SLOW
var _goal := SLOW
var _full := {}   # pid -> rounds with the fullest cup
var _lost := {}   # pid -> spilled over the whole game
var _asking := false


func start(p_players: Array[String]) -> void:
	tint = Color("#4a2a1c")
	super(p_players)
	for pid in players:
		_seat(pid)
	await intro("☕", Games.info(id_()).title, Locale.t("Dein Handy ist eine volle Tasse. Halte es flach und verschütte nichts!"), 7.0)
	await _ask_seats()
	await _practice()
	var deck := Deck.draw(MOVES, ROUNDS * 3)
	for i in ROUNDS:
		if i > 0 and Room.count_online() == 0:
			break
		var began := clock
		header.text = Locale.t("Runde %d") % (i + 1)
		if i == ROUNDS - 1:
			await finale()
		await _round(deck.slice(i * 3, i * 3 + 3), i == 0)
		print("[schoggi] round %d took %.0f s" % [i + 1, clock - began])
	finished.emit(points, end_lines())


func _seat(pid: String) -> void:
	state[pid] = {"level": 1.0, "x": 0.0, "y": 0.0, "j": 0.0, "a": 0.0, "most": 0.0, "still": 0.0, "spill": false, "seen": -99.0, "hurt": -9.0, "touch": false}


func on_player_joined(pid: String) -> void:
	super(pid)
	if not state.has(pid):
		_seat(pid)
		state[pid].level = 0.0


# --- before the first round -------------------------------------------------

func _ask_seats() -> void:
	_asking = true
	new_page()
	Sfx.music("music_think")
	put(UI.fit_label(Locale.t("Stehst du oder sitzt du?"), Vector2(1700, 170), 130), Vector2(110, 150), 0.1)
	put(UI.fit_label(Locale.t("Beides geht! Auf dem Sofa bekommst du andere Aufgaben"), Vector2(1700, 80), 56, UI.HONEY), Vector2(110, 340), 0.4)
	_row = crowd(players, 560)
	var got: Dictionary = await collect(players, func(_pid): return {"kind": "choice", "prompt": Locale.t("Wie spielst du?"), "style": "big",
		"options": [{"id": "stand", "label": Locale.t("Ich stehe"), "emoji": "🧍", "color": "#2c7a52"}, {"id": "sit", "label": Locale.t("Ich bleibe sitzen"), "emoji": "🛋️", "color": "#3f7fc4"}]}, 20.0)
	for pid in players:
		seats[pid] = got.get(pid, "sit") == "sit"
	_asking = false
	await pause(0.6)


func on_answer(pid: String, value: Variant) -> void:
	Sfx.play("submit", -4.0, randf_range(0.96, 1.06))
	_row.set_done(pid)
	show(pid, {"kind": "wait", "text": Locale.t("Alles klar!"), "sub": Locale.t("Mach dir ein wenig Platz.") if value == "stand" else Locale.t("Bleib gemütlich."), "emoji": "👍"})


func on_roster_changed() -> void:
	if _asking and is_instance_valid(_row):
		_row.refresh()


func _cups() -> void:
	for pid in players:
		show(pid, {"kind": "motion", "mode": "cup", "prompt": Locale.t("Halte das Handy flach"), "hint": Locale.t("Grün ist sicher. Bei Rot schwappt es über!")})


## The cups fill up as the phones begin to send.
func _practice() -> void:
	new_page()
	put(UI.fit_label(Locale.t("Haltet euer Handy flach wie eine Tasse"), Vector2(1700, 150), 104), Vector2(110, 140), 0.1)
	put(UI.fit_label(Locale.t("Probiert aus: Ab wann schwappt es über?"), Vector2(1700, 80), 58, UI.HONEY), Vector2(110, 310), 0.5)
	for pid in players:
		state[pid].level = 0.0
	_row = Bar.new()
	_row.setup(world, players, state)
	put(_row, Vector2.ZERO)
	_cups()
	var began := clock
	while clock - began < 16.0:
		await pause(0.25)
		var ready := true
		for pid in players:
			var s: Dictionary = state[pid]
			if clock - s.seen < 1.0:
				if s.level == 0.0:
					Sfx.play("join", -5.0)
				s.level = 1.0
				s.spill = s.j > SLOW
			elif Room.p(pid).get("online", false):
				ready = false
		if ready and clock - began > 8.0:
			break
	for pid in players:
		state[pid].spill = false


# --- a round ------------------------------------------------------------------

func _round(moves: Array, first: bool) -> void:
	new_page()
	for pid in players:
		if not state.has(pid):
			_seat(pid)
		state[pid].level = 1.0
		state[pid].spill = false
	_row = Bar.new()
	_row.setup(world, players, state)
	put(_row, Vector2.ZERO)
	_cups()
	var board := UI.board(44)
	board.size = Vector2(1560, 230)
	var main := UI.fit_label(Locale.t("Volle Tassen!"), Vector2(1460, 190), 104, UI.INK, 48)
	board.add_child(main)
	put(board, Vector2(180, 118), 0.1)
	var sub := UI.fit_label(Locale.t("Macht euch Platz. Gleich geht die Musik los"), Vector2(1720, 84), 54, UI.HONEY)
	put(sub, Vector2(100, 372), 0.3)
	await pause(3.2)
	for s in ["3", "2", "1"]:
		UI.set_fit(main, s, 170)
		UI.bump(main, 1.2)
		Sfx.play("count")
		await pause(0.8)
	Sfx.music("music_schoggi")
	_goal = SLOW
	_limit = FAST
	_live = true
	var k := 0
	for seg in 5:
		if seg in [2, 4]:
			await _fast(main, sub, first and seg == 2)
		else:
			await _slow(main, sub, moves[k % moves.size()])
			k += 1
		if Room.count_online() == 0:
			break
	_live = false
	Sfx.stop_music()
	for pid in players:
		state[pid].spill = false
	await _score_round(main, sub)


func _slow(main: Label, sub: Label, move: Dictionary) -> void:
	Sfx.tempo(0.82)
	_goal = SLOW
	var sofa := players.filter(func(p): return seats.get(p, true) and Room.p(p).get("online", false))
	var up := players.filter(func(p): return not seats.get(p, true) and Room.p(p).get("online", false))
	_say(main, sub, move.sit if up.is_empty() else move.q, UI.INK,
		Locale.t("Auf dem Sofa: %s") % move.sit if not up.is_empty() and not sofa.is_empty() and move.sit != move.q else Locale.t("Langsame Musik: Verschüttet nichts!"))
	Sfx.play("reveal", -6.0)
	for pid in players:
		state[pid].most = 0.0
	bar.start(SEG_SEC)
	await pause(SEG_SEC)
	bar.stop()
	if move.move:
		for pid in players:
			var s: Dictionary = state[pid]
			if s.most < MOVED and clock - s.seen < 1.0 and not s.touch:
				s.level = maxf(0.0, s.level - 0.08)
				_row.say(pid, Locale.t("Mitmachen!"))
				Room.fx(pid, "vibrate", {"ms": 200})


func _fast(main: Label, sub: Label, first: bool) -> void:
	Sfx.play("lead", -4.0)
	Sfx.tempo(1.42, 0.4)
	_goal = FAST
	_say(main, sub, Locale.t("Schnelle Musik! Bringt die anderen zum Wackeln"), Color("#b5321a"),
		Locale.t("Ganz sanft: stupsen, kitzeln, zum Lachen bringen") if first else Locale.t("Jetzt hält die Tasse mehr aus. Bleibt sanft!"))
	bar.start(SEG_SEC)
	await pause(SEG_SEC)
	bar.stop()


func _say(main: Label, sub: Label, big: String, ink: Color, small: String) -> void:
	main.add_theme_color_override("font_color", ink)
	UI.set_fit(main, big, 104, 48)
	UI.bump(main, 1.07)
	UI.set_fit(sub, small, 54)


func on_motion(pid: String, d: Dictionary) -> void:
	if not state.has(pid) or not d.has("j"):
		return
	var s: Dictionary = state[pid]
	s.j = clampf(float(d.get("j", 0.0)), 0.0, 3.0)
	s.a = clampf(float(d.get("a", 0.0)), 0.0, 5.0)
	s.x = clampf(float(d.get("x", 0.0)), -1.0, 1.0)
	s.y = clampf(float(d.get("y", 0.0)), -1.0, 1.0)
	s.touch = float(d.get("touch", 0.0)) > 0.5
	s.most = maxf(s.most, s.a)
	s.seen = clock


func _process(dt: float) -> void:
	super(dt)
	for pid in players:
		if Bots.is_bot(pid) and state.has(pid):
			var h := absf(hash(pid) % 100) / 100.0
			var w := absf(sin(clock * (0.7 + h) + h * 9.0)) * (0.32 + 0.22 * h) + (0.35 if _goal == FAST else 0.0) * absf(sin(clock * 2.3 + h * 5.0))
			on_motion(pid, {"j": w, "a": 0.4, "x": sin(clock * 2.0 + h * 7.0) * w, "y": cos(clock * 1.7 + h * 3.0) * w})
	if not _live:
		return
	# Coming from the fast music, everybody gets a moment to settle.
	_limit = move_toward(_limit, _goal, dt * (0.35 if _goal < _limit else 3.0))
	var top := 0.0
	for pid in players:
		if not state.has(pid):
			continue
		var s: Dictionary = state[pid]
		var fresh: bool = clock - s.seen < 1.0
		var over: float = s.j - _limit if fresh else 0.0
		s.spill = over > 0.0 and s.level > 0.0
		if s.spill:
			var lose := minf(over * LOSS, MOST) * dt
			s.level = maxf(0.0, s.level - lose)
			_lost[pid] = _lost.get(pid, 0.0) + lose
			if clock - s.hurt > 0.7:
				s.hurt = clock
				Room.fx(pid, "vibrate", {"ms": 90})
				Sfx.play("pop", -9.0, randf_range(0.5, 0.65))
		s.still = s.still + dt if fresh and s.a < STILL and not s.touch else 0.0
		if s.still > 4.0:
			s.level = maxf(0.0, s.level - 0.04 * dt)
			_row.say(pid, Locale.t("In die Hand nehmen!"), 1.0)
		top = maxf(top, s.level)
	_row.best = players.filter(func(p): return state.has(p) and top > 0.0 and state[p].level > top - 0.005)


func _score_round(main: Label, sub: Label) -> void:
	Sfx.play("drumroll")
	_say(main, sub, Locale.t("Halt! Wer hat noch am meisten?"), UI.INK, "")
	await pause(1.9)
	var top := 0.0
	for pid in players:
		top = maxf(top, state[pid].level)
	var best := players.filter(func(p): return top > 0.0 and state[p].level > top - 0.005 and clock - state[p].seen < 4.0)
	_row.best = best
	for pid in players:
		var s: Dictionary = state[pid]
		var took_part: bool = clock - s.seen < 20.0
		var n := (roundi(s.level * 5.0) + (2 if pid in best else 0)) * factor if took_part else 0
		points[pid] = points.get(pid, 0) + n
		if n > 0:
			UI.fly_points(page, _row.at(_row.pids.find(pid)) + Vector2(0, -250), "+%d" % n, 72)
		if pid in best:
			_full[pid] = _full.get(pid, 0) + 1
			if world:
				world.cheer(pid)
		show(pid, {"kind": "result", "text": Locale.t("Vollste Tasse!") if pid in best else Locale.t("Noch %d %% in der Tasse") % ceili(s.level * 100.0), "points": n, "emoji": "🏆" if pid in best else "☕"})
	var names := Locale.t(" und ").join(best.map(func(p): return Room.name_of(p))) if best.size() < 3 else Locale.t("%d Leute") % best.size()
	_say(main, sub, Locale.t("Alle Tassen leer!") if best.is_empty() else Locale.t("%s: %d %% übrig") % [names, ceili(top * 100.0)], UI.INK,
		"" if best.is_empty() else Locale.t("Die vollste Tasse gewinnt 2 Punkte extra"))
	Sfx.play("correct")
	await pause(5.0)


func end_lines() -> Array:
	var out := []
	var calm := champion(_full, 2)
	if calm != "":
		out.append(title_for(calm, "☕", "Ruhige Hand", Locale.t("%s hatte %d-mal die vollste Tasse") % [Room.name_of(calm), _full[calm]]))
	var wild := ""
	for pid in _lost:
		if pid in players and (wild == "" or _lost[pid] > _lost[wild]):
			wild = pid
	if wild != "" and wild != calm and _lost[wild] > 0.6:
		out.append(title_for(wild, "🌊", "Wellengang", Locale.t("%s verschüttete am meisten") % Room.name_of(wild)))
	return out
