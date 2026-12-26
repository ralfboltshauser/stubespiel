extends SceneTree
## godot --headless --fixed-fps 30 --path godot -s ../tests/skating.gd -- --no-net --bots=3 --quit-after-game
## Simulate two different phones and a spectator who never sends anything.
var started := false
var done := false
var practice := -1.0
var checked := false
var returned := false
var seen_run := false
var rides := {}
var t := 0.0


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")


func check(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		quit(1)


func _process(d: float) -> bool:
	t += d
	if current_scene == null or done:
		return false
	var room := root.get_node("Room")
	if not started:
		if t < 0.5:
			return false
		if room.order.size() < 3:
			push_error("Needs --bots=3")
			quit(1)
			return false
		for pid in room.order:
			room.p(pid).bot = false
		current_scene.start_game("gratwanderung")
		current_scene.game.finished.connect(_finished)
		started = true
		return false
	if t > 180.0:
		push_error("Timed out waiting for a silent phone")
		quit(1)
		return false
	var game = current_scene.game
	var pid: String = room.order[0]
	var finger: String = room.order[1]
	var view: Dictionary = room.p(pid).view
	if view.get("skate") == "practice":
		if practice < 0:
			practice = t
		check(not game.going and game.live()[pid] == 0, "Practice must never score")
		if not checked:
			checked = true
			room.motion.emit(pid, {"v": view.v, "stamp": 99, "x": -0.3})
			check(is_equal_approx(game._said[pid].x, -0.5), "18 degree scale")
			room.motion.emit(pid, {"v": view.v, "stamp": 98, "x": 1})
			room.motion.emit(pid, {"v": view.v - 1, "stamp": 100, "x": 1})
			room.motion.emit(pid, {"v": view.v, "stamp": 101, "x": NAN})
			check(game._needs_practice(pid) and game._said[pid].x < 0, "Reject stale or invalid sample")
			room.motion.emit(finger, {"v": room.p(finger).view.v, "stamp": 100, "x": 0.4, "touch": 1})
			check(game._said[finger].x == 0.4, "Thumb reach should not be amplified")
		if not returned and t - practice > 0.4:
			returned = true
			check(not game._fresh(pid), "Silent phone should stop steering")
			room.p(pid).online = false
			room.player_left.emit(pid)
			room.p(pid).online = true
			room.player_joined.emit(pid)
			room.motion.emit(pid, {"v": view.v, "stamp": 1, "x": 0.3})
			check(game._fresh(pid) and not game._needs_practice(pid), "Remember both sides through reload")
	elif view.get("mode") == "run":
		if not seen_run:
			seen_run = true
			check(returned and t - practice >= 15.9 and t - practice < 16.5, "Practice timeout and demo")
			check(game._said.is_empty(), "Practice input must not leak into the run")
		room.motion.emit(pid, {"v": view.v, "e": 0.55})
	elif view.get("skate") == "ride":
		rides[game.round_no] = true
		room.motion.emit(pid, {"v": view.v, "stamp": int(t * 1000), "x": 0.0})
		check(game._said[pid].e == 0.0, "No residual shake after the bell")
	return false


func _finished(points: Dictionary, _lines: Array) -> void:
	done = true
	check(rides.size() == 3 and points.size() == 3 and points.values().min() > 0, "Complete all courses")
	print("OK practice, tilt, touch, stale input, reconnect and three scored rides")
	quit()
