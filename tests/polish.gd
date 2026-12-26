extends SceneTree
## Headless regression checks for ten seats, timer fairness and sound bursts.
var failed := false


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	run()


func check(ok: bool, reason: String) -> void:
	if not ok:
		push_error(reason)
		failed = true


func run() -> void:
	await create_timer(0.5).timeout
	var room := root.get_node("Room")
	var host: String = room.order[0]
	var guest: String = room.order[1]
	var total := 0
	for pid in room.order:
		room.p(pid).bot = false
		var view: Dictionary = room.p(pid).view
		total += JSON.stringify({"t": "view", "view": view}).to_utf8_buffer().size()
		check(view.has("games") == (pid == host), "Catalogue went to wrong phone")
	check(total < 6000, "Ten-seat lobby views grew to %d bytes" % total)
	room.p(host).online = false
	room.player_left.emit(host)
	check(room.p(guest).view.games.size() == 21, "New host needs catalogue")
	room.p(host).online = true
	room.player_joined.emit(host)
	check(not room.p(guest).view.has("games"), "Guest retained host controls")
	var net := root.get_node("Net")
	net._on_box(OK, 200, [], "Service offline".to_utf8_buffer())
	check(not net._box_ok, "Invalid mailbox response accepted")
	net._on_box(OK, 200, [], '{"messages":[]}'.to_utf8_buffer())
	check(net._box_ok, "Mailbox failed to recover")
	var fx := root.get_node("Sfx")
	fx.levels.fx = 8
	for i in 30:
		fx.play("pop")
	check(fx._voices.filter(func(v): return v.stream.resource_path.ends_with("/pop.ogg")).size() == 3, "Excessive simultaneous reactions")
	for i in 30:
		fx.play("count")
	check(fx._voices.size() == 12, "Sound pool did not reach and respect its cap")
	var prompt = load("res://scenes/kit/prompt_game.gd").new()
	root.add_child(prompt)
	prompt.start(room.online())
	for extra in [false, true]:
		room.extra_time = extra
		prompt.collect([host], func(_p): return {"kind": "draw", "seconds": 80}, 84.0, 4.0)
		check(prompt.bar.total == (124 if extra else 84), "Incorrect TV timer")
		check(room.p(host).view.seconds == prompt.bar.total - 4, "Incorrect drawing time")
		prompt._collected.emit()
		prompt.collect([host], func(_p): return {"kind": "choice", "options": [{"id": "ok"}]}, 20)
		check(prompt.bar.total == (30 if extra else 20), "Incorrect answer time")
		prompt.clock += 3 if extra else 2
		prompt.on_input(host, "ok", room.p(host).view)
		check(not prompt._collecting and prompt._took[host] == 2, "Timing bonus or early finish changed")
	prompt.queue_free()
	var pond = load("res://games/eisfischen/pond.gd").new()
	pond._build_strip()
	var strip: PackedInt32Array = pond._strip
	var actual := []
	var expected := []
	for i in strip.size() - 2:
		var a := strip[i + i % 2]
		var b := strip[i + 1 - i % 2]
		var c := strip[i + 2]
		if a != b and b != c and a != c:
			actual.append(Vector3i(a, b, c))
	for i in pond.SEGMENTS:
		for k in pond.SIDES:
			var a: int = i * pond.SIDES + k
			var b: int = i * pond.SIDES + (k + 1) % pond.SIDES
			expected.append(Vector3i(a, a + pond.SIDES, b + pond.SIDES))
			expected.append(Vector3i(a, b + pond.SIDES, b))
	check(actual == expected, "Changed rod triangle or winding")
	pond.free()
	await process_frame
	if not failed:
		print("OK %d lobby bytes, host handoff, mailbox, sound limits, timers and %d rod triangles" % [total, actual.size()])
	quit(1 if failed else 0)
