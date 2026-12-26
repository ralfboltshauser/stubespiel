extends "res://scenes/kit/prompt_game.gd"
## Herdentrieb: everybody types an answer and wants to be in the largest group.
## Every player is a sheep; the sheep walk together answer by answer, smallest
## group first, so the big herd is the finale.
##
## Points: 1 for being in the largest group (at least two; equal groups all
## score), 2 when the whole family stands together.

const PROMPTS := "res://games/herdentrieb/prompts.json"
const Sheep := preload("res://games/herdentrieb/sheep.gd")
const ROUNDS := 8
const WRITE_SEC := 45.0

var _in_herd := {}
var _alone := {}
var _sheep := {}  # pid -> Sheep
var _pasture: Control
var _said := {}


func start(p_players: Array[String]) -> void:
	tint = Color("#1a2f63")
	super(p_players)
	_pasture = Pasture.new() if world == null else Control.new()
	_pasture.size = UI.SIZE
	_pasture.modulate.a = 0.0
	stage.add_child(_pasture)
	stage.move_child(_pasture, 0)
	await intro("🐑", Games.info(id_()).title, Locale.t("Schreib nicht, was dir gefällt,\nsondern was die meisten schreiben!"))
	var prompts := Deck.draw(PROMPTS, ROUNDS)
	var empty := 0
	for i in prompts.size():
		header.text = Locale.t("Runde %d von %d") % [i + 1, prompts.size()]
		if i == prompts.size() - 1 and i > 0:
			create_tween().tween_property(_pasture, "modulate:a", 0.0, 0.3)
			await finale()
		empty = 0 if await _round(prompts[i]) else empty + 1
		if empty >= 2:
			break
	finished.emit(points, end_lines())


func _round(prompt: Dictionary) -> bool:
	var seated := players.duplicate()
	new_page()
	Sfx.music("music_think")
	Sfx.play("whoosh")
	create_tween().tween_property(_pasture, "modulate:a", 1.0, 0.4)
	create_tween().tween_property(_pasture, "position:y", 0.0, 0.6).set_trans(Tween.TRANS_SINE)
	var c := UI.board(48)
	c.size = Vector2(1560, 260)
	c.add_child(UI.fit_label(prompt.q, Vector2(1440, 220), 92, UI.INK, 56))
	put(c, Vector2(180, 124), 0.15)
	put(UI.fit_label(Locale.t("Was schreiben wohl die meisten?"), Vector2(1600, 64), 48), Vector2(160, 402), 0.5)
	_line_up(seated)
	_said = (await collect(seated, func(_pid): return {
		"kind": "text", "title": header.text, "prompt": prompt.q, "placeholder": Locale.t("Was sagen die anderen?"), "max": 60, "button": Locale.t("Abschicken")}, WRITE_SEC)).duplicate()
	await pause(0.9)
	Sfx.stop_music()
	if _said.is_empty():
		await _all_asleep(seated)
		return false
	await _gather(prompt, seated)
	return true


## Zigzag, so eight long names fit side by side.
func _line_up(seated: Array) -> void:
	_sheep = {}
	var n := seated.size()
	var step := minf(500.0, 1740.0 / n)
	for i in n:
		var s := Sheep.new()
		s.setup(seated[i], world)
		var home := Vector2(960.0 + (i - (n - 1) / 2.0) * step, 0)
		home.y = (720.0 if i % 2 == 0 else 960.0) if n > 4 else 880.0
		s.scale = Vector2.ONE * (1.1 if n > 4 else 1.6)
		s.position = Vector2(-140.0 if home.x < 960 else 2060.0, home.y)
		page.add_child(s)
		var pts: int = points.get(seated[i], 0)
		s.add_tag(Room.name_of(seated[i]) + ("  %d" % pts if pts > 0 else ""), 1.9 * step / s.scale.x if n > 4 else step / s.scale.x)
		s.thinking = Room.p(seated[i]).get("online", false)
		s.walk_to(home, 1.0 + randf() * 0.4, s.scale.x)
		_sheep[seated[i]] = s
	on_roster_changed()


func on_answer(pid: String, value: Variant) -> void:
	Sfx.play("submit", -4.0, randf_range(0.96, 1.06))
	_sheep[pid].ready_mark = true
	_sheep[pid].hop()
	show(pid, {"kind": "wait", "title": Locale.t("Abgeschickt"), "text": str(value), "sub": Locale.t("Mal sehen, wer das auch hat."), "emoji": "🐑"})


func on_roster_changed() -> void:
	if not _collecting:
		return
	for pid in _sheep:
		if is_instance_valid(_sheep[pid]) and not _got.has(pid):
			var here: bool = Room.p(pid).get("online", false)
			_sheep[pid].asleep = not here
			_sheep[pid].thinking = here


func _all_asleep(seated: Array) -> void:
	for pid in seated:
		_sheep[pid].asleep = true
	put(UI.fit_label(Locale.t("Die ganze Herde schläft …"), Vector2(1600, 90), 72, UI.HONEY), Vector2(160, 470), 0.0)
	show_all({"kind": "wait", "text": Locale.t("Weiter geht es mit der nächsten Frage"), "emoji": "😴"})
	await pause(3.2)


func _gather(prompt: Dictionary, seated: Array) -> void:
	var groups := Answers.group(_said, prompt.get("same", []))
	var most: int = groups[0].pids.size()
	var herd := groups.filter(func(g): return most >= 2 and g.pids.size() == most)
	var together: bool = groups.size() == 1 and most >= 3 and most == seated.size()
	var silent := seated.filter(func(p): return not _said.has(p))
	if not silent.is_empty():
		groups.append({"text": "", "pids": silent})

	# The card makes room: prompt as a line on top.
	var sheep_page := page
	for node in sheep_page.get_children():
		if node not in _sheep.values():
			UI.pop_out(node)
	put(UI.fit_label(prompt.q, Vector2(1700, 70), 52, UI.SNOW), Vector2(110, 96), 0.1)
	var line := UI.fit_label(Locale.t("Wer gehört zusammen?"), Vector2(1700, 84), 60, UI.HONEY)
	put(line, Vector2(110, 164), 0.2)
	var slots := _slots(groups)
	# Everybody crowds together where the biggest group will stand; the smaller
	# groups then leave the crowd one after the other.
	var tall: bool = slots[0].size.y > 500
	var gather_at := Vector2(slots[0].get_center().x, maxf(550.0, _ground(slots[0]) - 60.0))  # in front of the fence
	var spread := minf(slots[0].size.x - 120.0, 900.0)
	create_tween().tween_property(_pasture, "position:y", 0.0 if tall else -190.0, 0.9).set_trans(Tween.TRANS_SINE)
	for k in seated.size():
		var pid: String = seated[k]
		_sheep[pid].drop_tag()
		_sheep[pid].thinking = false
		_sheep[pid].ready_mark = false
		_sheep[pid].asleep = pid in silent
		var to := gather_at + Vector2(((k / 2) / maxf(1.0, (seated.size() - 1) / 2) - 0.5) * spread + (k % 2) * 40.0, (k % 2) * 70.0)
		_sheep[pid].walk_to(to, 0.95, 1.05 if tall else 0.8)
	show_all({"kind": "wait", "text": Locale.t("Schau auf den Fernseher"), "sub": Locale.t("Die Herde sammelt sich."), "emoji": "🐑"})
	await pause(1.2)

	var signs := {}
	for i in range(groups.size() - 1, -1, -1):  # largest last
		var g: Dictionary = groups[i]
		var big: bool = g in herd
		if big and g == herd[-1] and groups.size() > 1:
			Sfx.play("drumroll")
			await pause(1.5)
		_send_to(g, slots[i])
		await pause(0.75)
		signs[i] = _sign(g, slots[i])
		Sfx.play("reveal" if big else "pop", -2.0)
		await pause(0.75 if big else 0.55)

	var verdict := Locale.t("Alle zusammen! Doppelte Punkte!") if together else ""
	if herd.is_empty():
		verdict = Locale.t("Keine Herde: Jeder grast für sich")
	elif verdict == "" and herd.size() == 1:
		verdict = Locale.t("Die grösste Herde: %d Schafe") % most
	elif verdict == "":
		verdict = Locale.t("Gleich grosse Herden: Alle davon punkten")
	UI.set_fit(line, verdict, 64)
	UI.bump(line, 1.06)
	Sfx.play("wrong" if herd.is_empty() else ("fanfare" if together else "correct"))
	if together:
		UI.confetti(stage)

	var winners := []
	for i in groups.size():
		if groups[i] in herd:
			winners.append_array(groups[i].pids)
			signs[i].win()
		elif not herd.is_empty():
			create_tween().tween_property(signs[i], "modulate", Color(0.62, 0.65, 0.78), 0.4)
	var gain := (2 if together else 1) * factor
	for pid in seated:
		if pid in winners:
			points[pid] = points.get(pid, 0) + gain
			_in_herd[pid] = _in_herd.get(pid, 0) + 1
			_sheep[pid].hop(60)
			UI.fly_points(page, _sheep[pid].position + Vector2(0, -150), "+%d" % gain, 60)
			show(pid, {"kind": "result", "text": Locale.t("Du bist in der Herde!"), "points": gain, "emoji": "🐑"})
			Room.fx(pid, "sound", {"name": "correct"})
		elif _said.has(pid):
			var mates := 0
			for g in groups:
				if pid in g.pids:
					mates = g.pids.size()
			if mates == 1:
				_alone[pid] = _alone.get(pid, 0) + 1
			show(pid, {"kind": "result", "text": Locale.t("Ganz allein auf der Weide") if mates == 1 else Locale.t("Knapp, die andere Herde war grösser"), "points": 0, "emoji": "🌲"})
		else:
			show(pid, {"kind": "result", "text": Locale.t("Dein Schaf hat geschlafen"), "points": 0, "emoji": "😴"})
	await pause(4.6)


## One Rect2 per group: a single row up to four groups, else two rows.
func _slots(groups: Array) -> Array:
	var n := groups.size()
	var rows := [range(n)] if n <= 4 else [range((n + 1) / 2), range((n + 1) / 2, n)]
	var h := 760.0 if rows.size() == 1 else 384.0
	var out := []
	for r in rows.size():
		var total := 0.0
		for i in rows[r]:
			total += groups[i].pids.size() - 1
		var least := minf(400.0, 1840.0 / rows[r].size())
		var spare: float = 1840.0 - least * rows[r].size()
		var x := 40.0
		for i in rows[r]:
			var w: float = least + (spare * (groups[i].pids.size() - 1) / total if total > 0 else spare / rows[r].size())
			out.append(Rect2(x, 280.0 + r * h, w, h))
			x += w
	return out


func _ground(slot: Rect2) -> float:
	return slot.position.y + (570.0 if slot.size.y > 500 else 274.0)


func _send_to(g: Dictionary, slot: Rect2) -> void:
	var tall := slot.size.y > 500
	var n: int = g.pids.size()
	var rows := 2 if tall and n > 3 else 1
	var cols := ceili(n / float(rows))
	var few := tall and _sheep.size() <= 4
	var step := minf(250.0 if few else (190.0 if tall else 170.0), (slot.size.x - 40.0) / cols)
	var s := (1.5 if few else (1.15 if tall else 0.82)) * clampf(step / 150.0, 0.7, 1.0)
	for k in n:
		var row := k / cols
		var in_row := mini(cols, n - row * cols)
		var at := Vector2(slot.get_center().x + ((k % cols) - (in_row - 1) / 2.0) * step + (24.0 if row == 1 else 0.0), 0)
		at.y = _ground(slot) - (rows - 1 - row) * 120.0
		_sheep[g.pids[k]].walk_to(at, 0.75, s)


func _sign(g: Dictionary, slot: Rect2) -> Control:
	var tall := slot.size.y > 500
	var b := Sign.new()
	b.setup(g, Vector2(minf(slot.size.x - 24.0, 1100.0), 196.0 if tall else (148.0 if str(g.text).length() > 30 else 122.0)), Vector2(slot.size.x - 24.0, 124.0 if tall else 84.0), 600.0 if tall else 287.0)
	put(b, Vector2(slot.get_center().x, slot.position.y))
	b.z_index = 210
	UI.pop_in(b)
	return b


func end_lines() -> Array:
	var out := []
	var leader := champion(_in_herd, 2)
	if leader != "":
		out.append(title_for(leader, "🐏", "Leittier", Locale.t("%s war %d-mal in der Herde") % [Room.name_of(leader), _in_herd[leader]]))
	var solo := champion(_alone, 2)
	if solo != "":
		out.append(title_for(solo, "🐺", "Einsamer Wolf", Locale.t("%s stand %d-mal ganz allein") % [Room.name_of(solo), _alone[solo]]))
	return out


## Answer above a group and the names below it. Origin: top centre of the slot.
class Sign extends Control:
	var _board: PanelContainer
	var _style: StyleBoxFlat

	func setup(g: Dictionary, board: Vector2, names: Vector2, names_y: float) -> void:
		mouse_filter = MOUSE_FILTER_IGNORE
		var silent: bool = g.text == ""
		_board = UI.card(UI.NIGHT.lightened(0.1) if silent else UI.SNOW, 26, 0)
		if not silent:
			UI.framed(_board, 26)
		_style = _board.get_theme_stylebox("panel")
		var text := Locale.t("Nichts geschrieben") if silent else str(g.text)
		var ink := UI.SNOW if silent else UI.INK
		var l := UI.fit_label(text, board - Vector2(28, 14), 72 if board.y > 150 else 46, ink, 32)
		# hug short answers
		var fs := l.get_theme_font_size("font_size")
		var w := maxf(260.0, UI.font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 80.0)
		if w < board.x:
			board.x = w
			l.free()
			l = UI.fit_label(text, board - Vector2(28, 14), fs, ink, 32)
		_board.add_child(l)
		_board.size = board
		_board.position = Vector2(-board.x / 2.0, 0)
		add_child(_board)
		var who := UI.fit_label(", ".join(g.pids.map(func(p): return Room.name_of(p))), names, 38, UI.SNOW, 32)
		who.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		who.add_theme_constant_override("outline_size", 10)
		who.add_theme_color_override("font_outline_color", UI.NIGHT)
		who.position = Vector2(-names.x / 2.0, names_y)
		add_child(who)

	func win() -> void:
		_style.bg_color = UI.HONEY
		_style.shadow_color = Color(1.0, 0.75, 0.4, 0.55)
		_style.shadow_offset = Vector2.ZERO
		_style.shadow_size = 34
		UI.bump(_board, 1.1)


## Snowy pasture with a fence, over the lower part of the backdrop.
class Pasture extends Control:
	func _draw() -> void:
		var hill := PackedVector2Array()
		for i in 61:
			var x := -400.0 + i * 2720.0 / 60.0
			hill.append(Vector2(x, _top(x)))
		var far := hill.duplicate()
		far.append(Vector2(2320, 1400))
		far.append(Vector2(-400, 1400))
		var cols := PackedColorArray()
		for i in hill.size():
			cols.append(Color("#5b77a3"))
		cols.append(Color("#2b4168"))
		cols.append(Color("#2b4168"))
		draw_polygon(far, cols)
		draw_polyline(hill, Color("#8ea8d0"), 7.0, true)
		for y_off in [-52.0, -26.0]:
			var rail := PackedVector2Array()
			for p in hill:
				rail.append(p + Vector2(0, y_off))
			draw_polyline(rail, Color("#6b4636"), 9.0, true)
		for i in range(0, 61, 3):
			var p := hill[i]
			draw_line(p + Vector2(0, -70), p + Vector2(0, 8), Color("#5a392c"), 15.0, true)
			draw_line(p + Vector2(-8, -71), p + Vector2(8, -71), Color("#dfe8f5"), 8.0, true)

	func _top(x: float) -> float:
		return 566.0 + 26.0 * sin(x / 420.0) + 12.0 * sin(x / 170.0)
