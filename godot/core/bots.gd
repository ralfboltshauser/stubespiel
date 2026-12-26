extends Node
## Fake players for testing without phones: `-- --bots=3` seats three bots.
## A bot answers every view it is shown after a short random delay, through the
## same Room.input path as a phone, so games cannot tell the difference.

const NAMES := ["Mami", "Papi", "Grosi", "Onkel Ruedi", "Tante Vreni", "Lea", "Nico", "Gotti Silvia", "Beat", "Anna"]
const AVATARS := ["kuh", "pirat", "grosi", "bergfuehrer", "taucher", "koenigin", "punk", "raclette", "skifahrer", "schoggi"]
const WORDS := ["Raclette", "Titanic", "Schlittschuh", "Lebkuchen", "Zürich", "Katze", "Sofa", "Kerzen", "Fondue", "Hund", "Pizza", "Skifahren"]

var speed := 1.0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--bots="):
			var n := int(a.substr(7))
			for i in n:
				var pid := Room.add_bot(NAMES[i % NAMES.size()])
				Room.players[pid].avatar = AVATARS[i % AVATARS.size()]
		if a.begins_with("--bot-speed="):
			speed = float(a.substr(12))


func is_bot(pid: String) -> bool:
	return Room.p(pid).get("bot", false)


## Room calls this whenever a bot gets a new view.
func shown(pid: String, view: Dictionary) -> void:
	if view.kind in ["wait", "result"] and not view.get("secret", false) and randf() < 0.3:
		get_tree().create_timer(randf_range(0.5, 2.0)).timeout.connect(func(): Room.cheer(pid, Room.CHEERS.pick_random()))
	var value = _answer(view)
	if value == null:
		return
	var delay := randf_range(0.4, 2.5) / speed
	if view.kind == "draw":
		delay = randf_range(2.0, 4.0) / speed
	await get_tree().create_timer(delay).timeout
	var cur: Dictionary = Room.p(pid).get("view", {})
	if cur.get("v", -1) == view.v and Room.p(pid).online:
		Room.input.emit(pid, value, cur)


func _answer(view: Dictionary) -> Variant:
	match view.get("kind", ""):
		"text":
			return WORDS.pick_random() + (" " + WORDS.pick_random() if randf() < 0.3 else "")
		"choice":
			var opts: Array = view.get("options", [])
			return opts.pick_random().id if not opts.is_empty() else null
		"number":
			var lo := float(view.get("min", 0))
			var hi := float(view.get("max", 1000))
			return snappedf(randf_range(lo, hi), float(view.get("step", 1)))
		"draw":
			var strokes := []
			for s in randi_range(2, 6):
				var pts := []
				var x := randf_range(150, 850)
				var y := randf_range(150, 850)
				for k in randi_range(6, 20):
					x = clampf(x + randf_range(-60, 60), 20, 980)
					y = clampf(y + randf_range(-60, 60), 20, 980)
					pts.append_array([roundi(x), roundi(y)])
				strokes.append({"c": ["#222222", "#e8553f", "#3f8de8", "#46b37a"].pick_random(), "w": 14, "p": pts})
			return {"strokes": strokes}
		"record":
			if randf() < 0.2:
				return "skip"
			var pcm := PackedByteArray()
			pcm.resize(32000)
			for i in 16000:
				pcm.encode_s16(i * 2, int(9000.0 * sin(i * (0.09 + 0.04 * sin(i / 2600.0))) * absf(sin(i / 1700.0))))
			return {"pcm": pcm}
		"motion":
			match view.get("mode", ""):
				"swing":
					return {"power": randf_range(0.35, 0.8), "angle": randf_range(-0.3, 0.3), "spin": randf_range(-0.5, 0.5)}
				"yank":
					return {"strength": randf_range(0.5, 1.0)}
	return null
