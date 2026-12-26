extends Node
## The console: lobby (join QR, players, game list) and the loop
## lobby -> game -> scoreboard -> lobby.
##
## Who picks the game: the "Chef" (first online phone in seat order) from their
## phone, or the TV keyboard (1-9). Esc ends a running game or the scoreboard.
## E holds the award ceremony (also on the chef's phone, after two games).
## S opens the sound settings, M mutes the music.
##
## Test flags (after `--`): --bots=N, --autostart=<game id>, --quit-after-game,
## --code=ABCD, --controller=<base url>, --no-net.

const LobbyUI := preload("res://scenes/lobby_ui.gd")
const Scoreboard := preload("res://scenes/scoreboard.gd")
const Ceremony := preload("res://scenes/ceremony.gd")
const Reactions := preload("res://scenes/reactions.gd")
const SoundPanel := preload("res://scenes/sound_panel.gd")

var game: Game = null
var game_id := ""
var lobby: Control
var board: Control = null  # the scoreboard or the ceremony while it is on screen
var played := {}  # game id -> pids who won it last, this evening
var _wins := {}  # pid -> games won
var _rounds := 0
var _spinning := false
var _fresh := false  # the chef asked for a new evening
var _continue_view := {}
var _continue_pid := ""
var _personal_view := {}
var _curtain: ColorRect
var _autostart := ""
var _quit_after := false


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--autostart="):
			_autostart = a.substr(12)
		if a == "--quit-after-game":
			_quit_after = true
	get_window().theme = UI.theme()
	if "--no-net" in OS.get_cmdline_user_args():
		Net.set_process(false)  # its retry loop would keep dialling the public server
	_build_curtain()
	var sound := SoundPanel.new()
	add_child(sound)
	add_child(Reactions.new())
	lobby = LobbyUI.new()
	add_child(lobby)
	lobby.pick.connect(start_game)
	lobby.language_requested.connect(_language)
	lobby.sound_pressed.connect(sound.open)
	Room.player_joined.connect(_on_joined)
	Room.player_left.connect(_on_left)
	Room.input.connect(_on_input)
	Room.motion.connect(func(pid, d): if game: game.on_motion(pid, d))
	_refresh_phones()
	Sfx.music("music_lobby")
	if _autostart != "":
		await get_tree().create_timer(0.5).timeout
		start_game(_autostart)


func chef() -> String:
	var on := Room.online()
	return on[0] if not on.is_empty() else ""


func start_game(id: String) -> void:
	if game or board or _spinning:
		return
	var path := Games.scene_path(id)
	if not ResourceLoader.exists(path):
		push_warning("no scene for game %s" % id)
		return
	var info := Games.info(id)
	if Room.count_online() < int(info.get("min", 1)):
		lobby.toast(Locale.t("%s braucht mindestens %d Spieler") % [info.title, info.min])
		return
	game_id = id
	game = (load(path) as PackedScene).instantiate()
	lobby.visible = false
	game.world = lobby.world
	Sfx.stop_music()
	Sfx.play("whoosh")
	_lift_curtain()
	add_child(game)
	game.finished.connect(_on_finished, CONNECT_ONE_SHOT)
	print("[main] start ", id, " with ", Room.online().size(), " players")
	Room.send_standing({}, Room.order)
	game.start(Room.online())


func _on_finished(raw: Dictionary, lines: Array) -> void:
	print("[main] finished ", game_id, " frames=", Engine.get_process_frames(), " points=", raw, " lines=", lines)
	var points := _evening_points(raw)
	var before := {}
	for pid in Room.order:
		before[pid] = Room.p(pid).score
	for pid in points:
		Room.add_score(pid, int(points[pid]))
	for l in lines:
		Room.award(l.pid, l.emoji, l.title_key)
	if not points.is_empty():
		var best: int = points.values().max()
		var won := points.keys().filter(func(p): return best > 0 and points[p] == best)
		played[game_id] = won
		_rounds += 1
		for pid in won:
			_wins[pid] = _wins.get(pid, 0) + 1
	var title: String = Games.info(game_id).get("title", "")
	game.queue_free()
	game = null
	game_id = ""
	Sfx.stop_music()
	if _quit_after:
		await get_tree().create_timer(0.2).timeout
		get_tree().quit()
		return
	_lift_curtain()
	if not points.is_empty():  # an aborted game without points goes straight back
		await _show_board(title, points, lines, before)
	_to_lobby()


func _to_lobby() -> void:
	lobby.visible = true
	lobby.set_played(played)
	Sfx.music("music_lobby")
	_refresh_phones()


## Games count in different sizes (5 in one, 40 in another). For the evening the
## best player of each game gets 10 and the others their share, so all games weigh
## the same.
func _evening_points(raw: Dictionary) -> Dictionary:
	var best := 0
	for pid in raw:
		best = maxi(best, int(raw[pid]))
	var out := {}
	for pid in raw:
		var r := int(raw[pid])
		# Only a genuine tie earns a shared win, even at 249 vs 250 metres.
		if r <= 0:
			out[pid] = 0
		else:
			out[pid] = 10 if r == best else clampi(roundi(10.0 * r / best), 1, 9)
	return out


## Scoreboard on the TV, own result on every phone; the chef can move on.
func _show_board(title: String, points: Dictionary, lines: Array, before: Dictionary) -> void:
	for pid in Room.order:
		var mine := int(points.get(pid, 0))
		var rank := 1
		for q in Room.order:
			if int(points.get(q, 0)) > mine:
				rank += 1
		var won := rank == 1 and mine > 0
		Room.show(pid, {"kind": "result", "title": title, "text": Locale.t("Gewonnen!") if won else Locale.t("Platz %d") % rank,
			"points": mine, "rank": rank, "emoji": "🏆" if won else "🎉", "party": won, "sub": _title_line(pid, lines)})
	_stage(true)
	board = Scoreboard.new()
	board.world = lobby.world
	board.settled.connect(_offer_continue)
	add_child(board)
	board.run(title, points, lines, before)
	await board.closed
	board.queue_free()
	board = null
	_stage(false)
	_lift_curtain()


## The scoreboard and the ceremony play on the lake of the menu.
func _stage(on: bool) -> void:
	if not on:
		_continue_view = {}
		_continue_pid = ""
		_personal_view = {}
	lobby.stage(on)
	lobby.visible = on


func _title_line(pid: String, lines: Array) -> String:
	for l in lines:
		if l.pid == pid:
			return Locale.t("Dein Titel: %s %s") % [l.emoji, l.title]
	return ""


## The end of the evening: podium and a title for everybody.
func hold_ceremony() -> void:
	if game or board or _spinning or Room.order.is_empty() or _rounds == 0:
		return
	_fresh = false
	lobby.visible = false
	Sfx.stop_music()
	for pid in Room.order:
		Room.show(pid, {"kind": "wait", "text": Locale.t("Siegerehrung"), "sub": Locale.t("Schau auf den Fernseher!"), "emoji": "🥁"})
	_stage(true)
	board = Ceremony.new()
	board.world = lobby.world
	var ceremony := board
	board.settled.connect(func():
		Sfx.music("music_lobby")
		await get_tree().create_timer(4.0).timeout  # give everyone time to see their own title
		if is_instance_valid(ceremony) and board == ceremony:
			_offer_continue())
	add_child(board)
	_lift_curtain()
	board.run(_wins)
	await board.closed
	board.queue_free()
	board = null
	_stage(false)
	if _fresh:
		played = {}
		_wins = {}
		_rounds = 0
		Room.reset_scores()
	_lift_curtain()
	_to_lobby()


## A spin over the cards, landing on a game that has not been played yet.
func surprise() -> void:
	if game or board or _spinning:
		return
	var can := Games.available().filter(func(g): return Room.count_online() >= int(g.min))
	var fresh := can.filter(func(g): return not played.has(g.id))
	if can.is_empty():
		return
	var id: String = (fresh if not fresh.is_empty() else can).pick_random().id
	_spinning = true
	for pid in Room.order:
		Room.show(pid, {"kind": "wait", "text": Locale.t("Das Los entscheidet …"), "sub": Locale.t("Schau auf den Fernseher!"), "emoji": "🎲"})
	await lobby.spin(id)
	_spinning = false
	start_game(id)
	if not game:
		_refresh_phones()


func _offer_continue() -> void:
	if board is Ceremony:
		_continue_view = {"kind": "choice", "title": Locale.t("Siegerehrung"), "prompt": Locale.t("Wie geht es weiter?"), "style": "big",
			"options": [{"id": "weiter", "label": Locale.t("Weiterspielen"), "emoji": "👉"}, {"id": "neu", "label": Locale.t("Neuer Abend, alles auf null"), "emoji": "🌙"}]}
	else:
		_continue_view = {"kind": "choice", "title": Locale.t("Punktetafel"), "prompt": Locale.t("Alle fertig geschaut?"),
			"options": [{"id": "weiter", "label": Locale.t("Weiter zur Spielauswahl"), "emoji": "👉"}], "style": "big"}
	_refresh_continue()


## Keep exactly one Continue button, including when the first phone wakes up again.
func _refresh_continue() -> void:
	if _continue_view.is_empty():
		return
	var next := chef()
	if next == _continue_pid:
		return
	if not _personal_view.is_empty() and Room.players.has(_continue_pid):
		Room.show(_continue_pid, _personal_view)
	_continue_pid = next
	if board is Scoreboard:
		board.set_chef(next)
	if next != "":
		_personal_view = Room.p(next).view
		Room.show(next, _continue_view)


## A short fade over every change of scene, 3D games included.
func _build_curtain() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	_curtain = ColorRect.new()
	_curtain.color = UI.NIGHT.darkened(0.4)
	_curtain.set_anchors_preset(Control.PRESET_FULL_RECT)
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_curtain)
	_lift_curtain()


func _lift_curtain() -> void:
	_curtain.modulate.a = 1.0
	_curtain.create_tween().tween_property(_curtain, "modulate:a", 0.0, 0.45)


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode == KEY_ESCAPE and game:
			game.abort()
		elif board:
			if e.keycode in [KEY_ESCAPE, KEY_ENTER, KEY_SPACE]:
				board.close()
		elif e.keycode == KEY_F2:
			Room.add_bot(Bots.NAMES.pick_random())
		elif e.keycode == KEY_E and not game:
			hold_ceremony()
		elif e.keycode == KEY_0 and not game:
			surprise()
		elif not game and e.keycode >= KEY_1 and e.keycode <= KEY_9:
			var games := Games.available()
			var i: int = e.keycode - KEY_1
			if i < games.size():
				start_game(games[i].id)


func _on_joined(pid: String) -> void:
	if game:
		game.on_player_joined(pid)
	elif board:
		if not Room.p(pid).has("view"):
			Room.show(pid, {"kind": "wait", "text": Locale.t("Willkommen!"), "sub": Locale.t("Gleich geht es weiter."), "emoji": "👋"})
		_refresh_continue()
	else:
		_refresh_phones()


func _on_left(pid: String) -> void:
	if game:
		game.on_player_left(pid)
	elif board:
		_refresh_continue()
	else:
		_refresh_phones()


func _on_input(pid: String, value: Variant, view: Dictionary) -> void:
	if game:
		game.on_input(pid, value, view)
		return
	if board:
		if view.get("kind") == "choice" and pid == _continue_pid:
			_fresh = str(value) == "neu"
			board.close()
		return
	if view.get("kind") != "lobby" or not value is Dictionary or pid != chef():
		return
	if value.has("language"):
		_language(str(value.language))
	elif value.has("peek"):
		lobby.peek(str(value.peek) if Games.info(str(value.peek)) else "")
	elif value.has("ceremony"):
		hold_ceremony()
	elif value.has("start"):
		if value.get("extraTime") is bool and not _spinning:
			Room.extra_time = value.extraTime
		if str(value.start) == "?":
			surprise()
		else:
			start_game(str(value.start))


func _language(lang: String) -> void:
	if game or board or _spinning or lang not in Locale.LANGUAGES or lang == Locale.code:
		return
	Locale.select(lang)
	lobby.refresh_language()
	_refresh_phones()


## Lobby screens on every phone; the chef also gets the game list.
func _refresh_phones() -> void:
	if game or board or _spinning:
		return
	var scores := {}
	for pid in Room.order:
		scores[pid] = Room.p(pid).score
	Room.send_standing(scores, Room.order)
	var games := []
	for g in Games.available():
		games.append({"id": g.id, "title": g.title, "emoji": g.emoji, "desc": g.desc, "min": g.min,
			"new": g.get("new", false), "kind": g.kind,
			"won": " & ".join(played.get(g.id, []).map(func(p): return Room.name_of(p))), "played": played.has(g.id)})
	var c := chef()
	var here := Room.count_online()
	for pid in Room.order:
		var is_chef := pid == c
		var cur: Dictionary = Room.p(pid).get("view", {})
		var view := {"kind": "lobby", "chef": is_chef, "lang": Locale.code, "here": here, "ceremony": _rounds >= 2,
			"titles": Room.p(pid).badges.map(func(b): return {"emoji": b.emoji, "title": b.title})}
		if is_chef:
			view["games"] = games
			view["extraTime"] = Room.extra_time
		var same := cur.duplicate()
		same.erase("v")
		if same != view:
			Room.show(pid, view)
