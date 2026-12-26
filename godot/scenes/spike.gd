extends Node
## Headless connection test: prints every event, answers "input" with a new view.

func _ready() -> void:
	Net.status_changed.connect(func(t): print("[net] ", t, " code=", Net.code))
	Room.player_joined.connect(func(pid):
		print("[room] joined ", pid, " ", Room.name_of(pid))
		Room.show(pid, {"kind": "text", "prompt": "Hallo %s! Schreib etwas." % Room.name_of(pid)}))
	Room.player_left.connect(func(pid): print("[room] left ", pid))
	Room.input.connect(func(pid, value, view):
		print("[room] input from ", Room.name_of(pid), ": ", value)
		Room.show(pid, {"kind": "wait", "title": "Danke!", "text": "Du hast geschrieben: %s" % value}))
	Room.motion.connect(func(pid, d): print("[room] motion ", d))
