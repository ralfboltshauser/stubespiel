extends SceneTree
## Phones come and go all through a game: every 6 s somebody drops, returns, joins or leaves for good.
var _main: Node
var _t := 0.0
var _n := 0
var _done := false
func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
func _process(d: float) -> bool:
	_t += d
	_main = current_scene
	if _main == null: return false
	var room = root.get_node("Room")
	if _n == 0 and _t > 1.0:
		_n = 1
		var id := ""
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--game="): id = a.substr(7)
		_main.start_game(id)
		_main.game.finished.connect(func(p, _l): print("DROP finished after %.0f s, %d changes, %d with points" % [_t, _n, p.size()]); _done = true)
	if _n > 0 and not _done and _t > _n * 6.0:
		_n += 1
		var off = room.order.filter(func(p): return not room.players[p].online)
		var on = room.online()
		match _n % 5:
			0, 1, 3:
				if not on.is_empty():
					var pid = on.pick_random()
					room.players[pid].online = false
					room.player_left.emit(pid); room.player_changed.emit(pid)
			2:
				for pid in off:
					room.players[pid].online = true
					room.player_joined.emit(pid); room.player_changed.emit(pid)
			4:
				room.add_bot("Neu %d" % _n)
				if room.order.size() > 5: room.kick(room.order.pick_random())
	if _done and _main.game == null:
		quit()
	return _t > 1500.0
