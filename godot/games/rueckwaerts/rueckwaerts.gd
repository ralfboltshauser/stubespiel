extends "res://scenes/kit/prompt_game.gd"
## Rückwärts-Jodler.  One after the other: the TV plays a line of an old song
## backwards, the singer copies the strange sounds into the phone, the TV turns
## the recording round, and everybody guesses the song, the singer too.
## At the end they vote for the finest singer.
##
## Points: 2 for the right song. Singer: 1 for each right guess of the others, at
## most 3. Finest singer: 3. Whoever would rather not sing passes; then all guess
## from the backwards line alone.

const Wave := preload("res://games/rueckwaerts/wave.gd")
const Syllables := preload("res://games/rueckwaerts/syllables.gd")
const SONGS := "res://games/rueckwaerts/songs.json"
const RATE := 16000
const SING_SEC := 60.0
const GUESS_SEC := 25.0
const VOTE_SEC := 25.0
const BUDGET_SEC := 780.0
const LONGEST := RATE * 2 * 12  # bytes of a recording that are played

var _phase := ""
var _singer := ""
var _song := {}
var _wave: Control
var _text: Control
var _who: Control
var _player: AudioStreamPlayer
var _turn_no := 0
var _takes := {}   # pid -> {pcm, env}: what they sang, already turned round
var _ears := {}    # pid -> songs recognised
var _clear := {}   # pid -> right guesses of the others


func start(p_players: Array[String]) -> void:
	tint = Color("#54203f")
	super(p_players)
	_player = AudioStreamPlayer.new()
	_player.bus = "Effects"
	add_child(_player)
	await intro("📯", Games.info(id_()).title, Locale.t("Du hörst ein Lied rückwärts und singst es nach. Wir drehen deine Stimme um. Welches Lied ist es?"), 8.0)
	var turns: Array = players.duplicate()
	turns.shuffle()
	if turns.size() == 3:
		turns += turns
	var songs := Deck.draw(SONGS, turns.size())
	for i in turns.size():
		if Room.count_online() == 0 or clock > BUDGET_SEC:
			break
		if not Room.p(turns[i]).get("online", false):
			continue
		var began := clock
		_turn_no += 1
		header.text = Locale.t("Lied %d von %d") % [i + 1, turns.size()]
		await _turn(turns[i], songs[i])
		print("[rueckwaerts] turn %d took %.0f s" % [_turn_no, clock - began])
	header.text = ""
	if _takes.size() > 1:
		await _finest()
	finished.emit(points, end_lines())


func _exit_tree() -> void:
	super()
	if world and is_instance_valid(world):
		world.spot(null)


# --- a turn -------------------------------------------------------------------

func _turn(pid: String, song: Dictionary) -> void:
	_singer = pid
	_song = song
	_phase = "listen"
	Sfx.stop_music()
	Sfx.play("whoosh")
	_sheet(Locale.t("%s ist dran!") % Room.name_of(pid), Locale.t("Hört gut zu: ein Lied, aber rückwärts"))
	for p in players:
		show(p, {"kind": "wait", "text": Locale.t("Du bist dran!") if p == pid else Locale.t("%s ist dran") % Room.name_of(p if p == pid else pid), "sub": Locale.t("Hör gut zu. Danach singst du es nach.") if p == pid else Locale.t("Hör gut zu."), "emoji": "📯" if p == pid else "👂"})
	Room.fx(pid, "vibrate", {"ms": 200})
	await pause(2.6)
	for k in 2:
		_play(load("res://games/rueckwaerts/songs/%s_r.ogg" % song.q))
		await pause(float(song.sec) + 0.5)

	_phase = "sing"
	_sheet(Locale.t("%s singt") % Room.name_of(pid), Locale.t("Sing es genau so nach, laut und mit Gefühl!"))
	for p in players:
		if p != pid:
			show(p, {"kind": "wait", "text": Locale.t("Pssst!"), "sub": Locale.t("%s singt gleich.") % Room.name_of(pid), "emoji": "🤫", "secret": true})
	var got: Dictionary = await collect([pid], func(_p): return {"kind": "record", "title": Locale.t("Du bist dran"), "prompt": Locale.t("Sing es nach!"), "say": " ".join(song.say),
		"seconds": ceili(float(song.sec) + 4.0)}, SING_SEC)
	_player.stop()
	var take = got.get(pid)
	var sang: bool = take is Dictionary
	if sang:
		_takes[pid] = {"pcm": take.pcm, "env": Wave.bars(take.pcm), "sec": take.pcm.size() / 2.0 / RATE}
	await pause(0.3)
	await _guess(pid, song, sang)
	_singer = ""


## Headline, the text as chips, the sound below it and the singer in the light.
func _sheet(big: String, small: String) -> void:
	new_page()
	put(UI.fit_label(big, Vector2(1700, 130), 108), Vector2(110, 96), 0.05)
	put(UI.fit_label(small, Vector2(1700, 70), 52, UI.HONEY), Vector2(110, 226), 0.25)
	_text = Syllables.new()
	_text.setup(_song.say, _song.len, Vector2(1760, 180))
	put(_text, Vector2(80, 306), 0.4)
	_wave = Wave.new()
	_wave.setup(_song.env, _song.sec, Vector2(1100, 110))
	put(_wave, Vector2(410, 510), 0.5)
	_line_up()


func _line_up() -> void:
	_who = crowd(players, 660)
	if world:
		var i: int = _who.pids.find(_singer)
		if i >= 0:
			world.spot.call_deferred(_who.get_global_transform() * _who.at(i), 34.0)
			world.cheer(_singer)


func _play(stream: AudioStream) -> void:
	_player.stop()
	_player.stream = stream
	_player.play()
	if is_instance_valid(_wave):
		_wave.run()
	if is_instance_valid(_text):
		_text.run()


func on_input(pid: String, value: Variant, view: Dictionary) -> void:
	if view.get("kind", "") != "record":
		super(pid, value, view)
		return
	if _phase != "sing" or not _collecting or pid != _singer or _got.has(pid) or view.get("v") != _views.get(pid):
		return
	if value is String and value == "again":
		_play(load("res://games/rueckwaerts/songs/%s_r.ogg" % _song.q))
		return
	if value is String and value == "skip":
		_got[pid] = "skip"
	elif value is Dictionary and value.get("pcm") is PackedByteArray and value.pcm.size() > RATE / 2:
		_got[pid] = {"pcm": value.pcm.slice(0, LONGEST)}
	else:
		_views[pid] = show(pid, view)
		return
	_missed[pid] = 0
	_check()


## Nobody waits a minute for a singer whose phone is gone.
func on_player_left(pid: String) -> void:
	super(pid)
	if _phase == "sing" and _collecting and pid == _singer:
		_collected.emit()


func on_roster_changed() -> void:
	if is_instance_valid(_who) and _phase in ["guess", "vote"]:
		_who.refresh()


# --- guess ----------------------------------------------------------------------

func _guess(pid: String, song: Dictionary, sang: bool) -> void:
	_phase = "turn"
	new_page()
	var name_ := Room.name_of(pid)
	put(UI.fit_label(Locale.t("Und jetzt umgedreht!") if sang else Locale.t("Dann raten wir gleich!"), Vector2(1700, 170), 140), Vector2(110, 130), 0.05)
	put(UI.fit_label(Locale.t("So klingt %s vorwärts") % name_ if sang else Locale.t("Welches Lied läuft hier rückwärts?"), Vector2(1700, 80), 58, UI.HONEY), Vector2(110, 310), 0.3)
	_text = null
	_wave = Wave.new()
	var sec: float = _takes[pid].sec if sang else float(song.sec)
	_wave.setup(_takes[pid].env if sang else song.env, sec, Vector2(1400, 170))
	put(_wave, Vector2(260, 430), 0.3)
	_line_up()
	wait_all(Locale.t("Hör gut zu!"), "👂")
	Sfx.play("reveal", -5.0)
	var sound: AudioStream = _stream(_takes[pid].pcm) if sang else load("res://games/rueckwaerts/songs/%s_r.ogg" % song.q)
	await pause(1.6)
	_play(sound)
	await pause(sec + 0.5)

	_phase = "guess"
	var others: Array = (load(SONGS) as JSON).data.filter(func(s): return s.q != song.q)
	others.shuffle()
	var options := [song] + others.slice(0, 3)
	options.shuffle()
	new_page()
	put(UI.fit_label(Locale.t("Welches Lied war das?"), Vector2(1700, 150), 124), Vector2(110, 96), 0.05)
	for i in 4:
		var c := UI.board(30)
		c.size = Vector2(820, 128)
		c.add_child(UI.fit_label(options[i].title, Vector2(770, 116), 56, UI.INK, 36))
		put(c, Vector2(110 + (i % 2) * 880, 270 + (i / 2) * 168), 0.15 + i * 0.08)
	_who = crowd(players, 660)
	if world:
		world.spot(null)
	_play_again(sound)
	var asked := players.duplicate()
	var votes: Dictionary = (await collect(asked, func(_p): return {"kind": "choice", "prompt": Locale.t("Welches Lied war das?"), "style": "list",
		"options": options.map(func(o): return {"id": o.q, "label": o.title})}, GUESS_SEC)).duplicate()
	_player.stop()
	await pause(0.6)
	await _solve(pid, song, sang, votes)


## Once more while everybody is thinking.
func _play_again(sound: AudioStream) -> void:
	await pause(1.4)
	if _phase == "guess" and _collecting:
		_play(sound)


func on_answer(pid: String, value: Variant) -> void:
	Sfx.play("submit", -4.0, randf_range(0.96, 1.06))
	_who.set_done(pid)
	if _phase == "vote":
		show(pid, {"kind": "wait", "title": Locale.t("Gewählt"), "text": Room.name_of(str(value)), "emoji": Room.p(str(value)).get("avatar", "👀")})
		return
	for s in (load(SONGS) as JSON).data:
		if s.q == str(value):
			show(pid, {"kind": "wait", "title": Locale.t("Getippt"), "text": s.title, "sub": Locale.t("Mal hören, ob das stimmt."), "emoji": "🎵"})


func _stream(pcm: PackedByteArray) -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = pcm
	return w


func _solve(pid: String, song: Dictionary, sang: bool, votes: Dictionary) -> void:
	_phase = "reveal"
	new_page()
	put(UI.fit_label(Locale.t("Es war"), Vector2(1700, 70), 52, UI.HONEY), Vector2(110, 104))
	var c := UI.board(48)
	c.size = Vector2(1560, 250)
	c.add_child(UI.fit_label(song.title, Vector2(1440, 210), 124, UI.INK, 56))
	put(c, Vector2(180, 186), 0.1)
	var right := votes.keys().filter(func(p): return votes[p] == song.q)
	var line := Locale.t("Niemand hat es erkannt!") if right.is_empty() else (Locale.t("Alle haben es erkannt!") if right.size() == votes.size() and votes.size() > 1 else
		(Locale.t("Nur %s hat es erkannt") % Room.name_of(right[0]) if right.size() == 1 else Locale.t("%d von %d haben es erkannt") % [right.size(), votes.size()]))
	put(UI.fit_label(line, Vector2(1700, 90), 64), Vector2(110, 484), 0.5)
	_text = null
	_wave = null
	_who = crowd(players, 640)
	Sfx.play("correct")
	var helped := mini(3, right.filter(func(p): return p != pid).size()) if sang else 0
	for p in right:
		_who.set_done(p)
		_ears[p] = _ears.get(p, 0) + 1
		_score(p, 2 + (helped if p == pid else 0))
	if helped > 0:
		_clear[pid] = _clear.get(pid, 0) + helped
		if pid not in right:
			_score(pid, helped)
	for p in players:
		var n := (2 if p in right else 0) + (helped if p == pid else 0)
		if p == pid and sang:
			var sub := Locale.t("1 hat dich erkannt.") if helped == 1 else Locale.t("%d haben dich erkannt.") % helped
			show(p, {"kind": "result", "text": Locale.t("Bravo!") if helped > 0 else Locale.t("Mutig gesungen!"), "sub": sub if helped > 0 else "", "points": n, "emoji": "👏"})
		elif votes.has(p):
			show(p, {"kind": "result", "text": Locale.t("Richtig!") if p in right else Locale.t("Leider nein"), "sub": "" if p in right else song.title, "points": n, "emoji": "🎯" if p in right else "🙈"})
			Room.fx(p, "sound", {"name": "correct" if p in right else "wrong"})
		else:
			show(p, {"kind": "result", "text": song.title, "emoji": "🎵"})
	await pause(0.9)
	_play(load("res://games/rueckwaerts/songs/%s.ogg" % song.q))
	await pause(float(song.sec) + 1.2)


func _score(pid: String, n: int) -> void:
	points[pid] = points.get(pid, 0) + n
	if is_instance_valid(_who) and world:
		var i: int = _who.pids.find(pid)
		if i >= 0:
			UI.fly_points(page, _who.at(i) + Vector2(0, -230), "+%d" % n, 72)


# --- the finest ------------------------------------------------------------------

func _finest() -> void:
	_phase = "vote"
	new_page()
	Sfx.music("music_think")
	Sfx.play("reveal")
	put(UI.fit_label(Locale.t("Wer hat am schönsten gesungen?"), Vector2(1700, 170), 120), Vector2(110, 180), 0.1)
	put(UI.fit_label(Locale.t("Oder am lustigsten. Die Siegerin oder der Sieger bekommt 3 Punkte"), Vector2(1700, 90), 54, UI.HONEY), Vector2(110, 370), 0.4)
	_who = crowd(players, 600)
	var asked := players.filter(func(p): return _takes.keys().any(func(q): return q != p and not Room.p(q).is_empty()))
	var votes: Dictionary = (await collect(asked, func(p): return {"kind": "choice", "prompt": Locale.t("Wer hat am schönsten gesungen?"), "style": "list" if _takes.size() > 5 else "big",
		"options": _takes.keys().filter(func(q): return q != p and not Room.p(q).is_empty()).map(func(q): return {"id": q, "label": Room.name_of(q), "emoji": Room.p(q).avatar, "color": "#" + Room.color_of(q).to_html(false)})}, VOTE_SEC)).duplicate()
	Sfx.stop_music()
	var count := {}
	for v in votes.values():
		count[v] = count.get(v, 0) + 1
	if count.is_empty():
		return
	var most: int = count.values().max()
	var best := count.keys().filter(func(p): return count[p] == most)
	_phase = "reveal"
	_singer = best[0]
	new_page()
	wait_all(Locale.t("Und gewonnen hat …"), "🥁")
	var line := UI.fit_label(Locale.t("Und gewonnen hat …"), Vector2(1700, 200), 130)
	put(line, Vector2(110, 150), 0.1)
	_text = null
	_wave = Wave.new()
	_wave.setup(_takes[_singer].env, _takes[_singer].sec, Vector2(1400, 150))
	put(_wave, Vector2(260, 430), 0.3)
	Sfx.play("drumroll")
	await pause(2.0)
	_line_up()
	UI.set_fit(line, Locale.t(" und ").join(best.map(func(p): return Room.name_of(p))), 130)
	line.add_theme_color_override("font_color", UI.HONEY)
	UI.bump(line, 1.1)
	UI.confetti(stage)
	Sfx.play("fanfare")
	for p in best:
		_score(p, 3)
	for p in players:
		show(p, {"kind": "result", "text": Locale.t("Du hast am schönsten gesungen!") if p in best else Locale.t(" und ").join(best.map(func(q): return Room.name_of(q))), "points": 3 if p in best else 0, "emoji": "🏆" if p in best else "👏"})
	await pause(1.8)
	_play(_stream(_takes[_singer].pcm))
	await pause(_takes[_singer].sec + 1.5)


func end_lines() -> Array:
	var out := []
	var ear := champion(_ears, 2)
	if ear != "":
		out.append(title_for(ear, "👂", "Luchsohr", Locale.t("%s erkannte %d Lieder") % [Room.name_of(ear), _ears[ear]]))
	var star := champion(_clear, 2)
	if star != "" and star != ear:
		out.append(title_for(star, "📯", "Alphornkehle", Locale.t("%s wurde am besten erkannt") % Room.name_of(star)))
	return out
