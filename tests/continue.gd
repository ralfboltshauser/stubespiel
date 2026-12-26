extends SceneTree
## godot --headless --path godot --fixed-fps 30 -s ../tests/continue.gd -- --no-net --bots=3
var room: Node
var main: Node
var failed := false


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	run()


func check(ok: bool, reason: String) -> void:
	if not ok:
		push_error(reason)
		failed = true


func connect_phone(pid: String, online: bool) -> void:
	room.p(pid).online = online
	if online:
		room.player_joined.emit(pid)
	else:
		room.player_left.emit(pid)


func handoff() -> void:
	var a: String = room.order[0]
	var b: String = room.order[1]
	var result: String = room.p(b).view.text
	check(room.p(a).view.kind == "choice", "Missing Continue button")
	connect_phone(a, false)
	check(room.p(b).view.kind == "choice", "Second phone did not take over")
	if main.board.has_method("set_chef"):
		var expected: String = root.get_node("Locale").t("Weiter am Handy von %s") % room.name_of(b)
		check(main.board._foot.text == expected, "Wrong phone named on TV")
	connect_phone(a, true)
	check(room.p(b).view.kind == "result" and room.p(b).view.text == result, "Lost personal result")
	check(room.p(a).view.kind == "choice", "First phone did not regain control")
	for pid in room.order:
		connect_phone(pid, false)
	connect_phone(b, true)
	check(room.p(b).view.kind == "choice", "No Continue button after all phones slept")
	room.input.emit(b, "weiter", room.p(b).view)
	check(main.board == null, "Could not close board")
	for pid in room.order:
		connect_phone(pid, true)


func run() -> void:
	await create_timer(0.5).timeout
	main = current_scene
	room = root.get_node("Room")
	var points := {}
	for pid in room.order:
		room.p(pid).bot = false
		points[pid] = 5
	main._show_board("Test", points, [], {})
	await main.board.settled
	handoff()
	main._rounds = 2
	main.hold_ceremony()
	await main.board.settled
	check(room.p(room.order[0]).view.kind == "result", "Title disappeared too early")
	await create_timer(4.2).timeout
	handoff()
	if not failed:
		print("OK scoreboard and ceremony handoffs")
	quit(1 if failed else 0)
