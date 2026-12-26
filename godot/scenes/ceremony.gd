extends Control
## The end of an evening: third, second, first step onto the podium, and every
## player gets a title. Same signals as scoreboard.gd: `settled` when the show is
## over, `closed` when it is time for the lobby.

signal settled
signal closed

const Board := preload("res://scenes/scoreboard.gd")

var world: Board.World = null  # null when headless
var _tags := {}
var _open := true


func run(wins: Dictionary) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Board.shades(self)
	var stage := UI.stage(self)
	var pids: Array = Room.order.duplicate()
	var score := func(p): return int(Room.p(p).score)
	pids.sort_custom(func(a, b): return score.call(a) > score.call(b))
	var head := UI.fit_label(Locale.t("Die Siegerehrung"), Vector2(1780, 110), 92, UI.SNOW)
	head.position = Vector2(70, 40)
	Board.shadow(head)
	stage.add_child(head)
	UI.pop_in(head)
	Sfx.play("lead")
	await _pause(1.6)

	var top := pids.slice(0, 3)
	var place := func(p): return 1 + pids.filter(func(q): return score.call(q) > score.call(p)).size()
	var stand: Array = [top[1], top[0]] if top.size() > 1 else top.duplicate()  # the best in the middle
	if top.size() > 2:
		stand.append(top[2])
	if world:
		world.podium(stand, true)
	_tags = Board.add_tags(self, stand)
	for t in _tags.values():
		t.room_ = 300.0
	for i in range(top.size() - 1, -1, -1):
		var pid: String = top[i]
		var n: int = place.call(pid)
		if i == 0:
			Sfx.play("drumroll")
			await _pause(1.8)
		if world:
			world.raise(pid, [0.0, 1.3, 0.8, 0.4][n], 0.8)
		_tags[pid].count(0, score.call(pid), "%d", 0.8)
		Sfx.play("submit" if i > 0 else "fanfare", 2.0 if i > 0 else 0.0)
		await _pause(1.3 if i > 0 else 0.8)
		_tags[pid].crown = n == 1
	if world:
		world.cheer_for(pids.filter(func(p): return place.call(p) == 1))
	if not top.is_empty():
		UI.confetti(stage, 200)
		var first := pids.filter(func(p): return place.call(p) == 1)
		var names := Locale.t(" und ").join(first.map(func(p): return Room.name_of(p)))
		var headline := Locale.t("%s gewinnt den Abend!") if first.size() == 1 else Locale.t("%s gewinnen den Abend!")
		UI.set_fit(head, headline % names, 92)
		UI.bump(head, 1.06)
	await _pause(2.2)

	# a title for everybody, so nobody goes home empty-handed
	var titles := _titles(pids, wins)
	var pitch := minf(118.0, 850.0 / maxi(pids.size(), 1))
	for i in pids.size():
		var c := Title.new()
		c.pid = pids[i]
		c.emoji = titles[pids[i]][0]
		c.text = titles[pids[i]][1]
		c.size = Vector2(840, pitch - 12.0)
		c.position = Vector2(1020, 180 + i * pitch)
		stage.add_child(c)
		UI.pop_in(c)
		Room.show(pids[i], {"kind": "result", "title": Locale.t("Siegerehrung"), "text": c.text, "emoji": c.emoji, "rank": place.call(pids[i]), "points": score.call(pids[i]), "party": true})
		Sfx.play("tick", 2.0, 1.0 + i * 0.06)
		await _pause(0.45)
	settled.emit()
	await _pause(90.0)
	close()


func _process(_d: float) -> void:
	Board.follow(world, _tags)


func close() -> void:
	if _open:
		_open = false
		closed.emit()


func _pause(sec: float) -> Signal:
	var t := create_tween()
	t.tween_interval(sec)
	return t.finished


## pid -> [emoji, title]. Earned ones first, then something kind.
func _titles(pids: Array, wins: Dictionary) -> Dictionary:
	var out := {}
	var most_wins := _most(pids, func(p): return wins.get(p, 0))
	if most_wins != "" and wins.get(most_wins, 0) >= 2:
		out[most_wins] = ["🏆", Locale.t("%d Spiele gewonnen") % wins[most_wins]]
	var cheers := func(p): return Room.p(p).get("cheers", 0)
	var loud := _most(pids.filter(func(p): return not out.has(p)), cheers)
	if loud != "" and cheers.call(loud) >= 5:
		out[loud] = ["🎉", Locale.t("Stimmungskanone")]
	var spare := [
		["🧣", Locale.t("Gute Seele der Stube")],
		["🍪", Locale.t("Guetzli-Champion")],
		["🫖", Locale.t("Ruhepol des Abends")],
		["🌟", Locale.t("Geheimer Star")],
		["🧦", Locale.t("Gemütlichste Socken")],
		["🕯️", Locale.t("Licht der Stube")],
		["🍫", Locale.t("Süsseste Verstärkung")],
		["🎄", Locale.t("Seele der Weihnacht")],
		["☃️", Locale.t("Coolste Socke am Tisch")],
		["🔔", Locale.t("Stimmungskanone")],
		["🧀", Locale.t("Raclette-Legende")],
	]
	spare.shuffle()
	for p in pids:
		if out.has(p):
			continue
		var b: Array = Room.p(p).get("badges", [])
		out[p] = [b[-1].emoji, b[-1].title] if not b.is_empty() else spare.pop_back()
	return out


func _most(pids: Array, value: Callable) -> String:
	var best := ""
	for p in pids:
		if best == "" or value.call(p) > value.call(best):
			best = p
	return best


class Title extends Control:
	var pid := ""
	var emoji := ""
	var text := ""

	func _ready() -> void:
		pivot_offset = size / 2.0
		var d := size.y - 18.0
		var a := UI.avatar(pid, d)
		a.position = Vector2(14, 9)
		add_child(a)
		var n := UI.fit_label(Room.name_of(pid), Vector2(230, size.y), 36, UI.SNOW, 26)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		n.position = Vector2(d + 34, 0)
		add_child(n)
		var l := UI.fit_label(text, Vector2(size.x - d - 370, size.y), 38, UI.HONEY, 28)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		l.position = Vector2(d + 350, 0)
		add_child(l)

	func _draw() -> void:
		draw_style_box(UI.box(Color(UI.NIGHT.lerp(Room.color_of(pid), 0.34), 0.94), int(size.y / 2.0)), Rect2(Vector2.ZERO, size))
		UI.draw_emoji(self, emoji, Vector2(size.y + 280, size.y / 2.0), 54)
