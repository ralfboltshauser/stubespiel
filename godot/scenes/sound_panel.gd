extends CanvasLayer
## Sound settings over everything, in the lobby and in games.
## Keys: S opens and closes, arrows choose and change, M mutes the music.

const ROWS := [["music", "Musik", "🎄"], ["fx", "Effekte", "🔔"]]

var _shade: ColorRect
var _title: Label
var _hint: Label
var _bars: Array[LevelBar] = []
var _row := 0


func _ready() -> void:
	layer = 90
	_shade = ColorRect.new()
	_shade.color = Color(0.03, 0.05, 0.11, 0.6)
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shade.gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed: close())
	_shade.visible = false
	add_child(_shade)
	var stage := UI.stage(_shade)
	var card := UI.card(UI.SNOW, 40, 0)
	card.position = Vector2(430, 260)
	card.size = Vector2(1060, 540)
	stage.add_child(card)
	_title = UI.fit_label("", Vector2(960, 90), 68, UI.INK)
	_put(stage, _title, Vector2(480, 290))
	for i in ROWS.size():
		var bar := LevelBar.new()
		bar.kind = ROWS[i][0]
		bar.emoji = ROWS[i][2]
		bar.size = Vector2(980, 120)
		bar.touched.connect(func(): _select(i))
		_put(stage, bar, Vector2(470, 400 + i * 136))
		_bars.append(bar)
	_hint = UI.fit_label("", Vector2(1000, 50), 32, Color("#4a5670"), 32, false)
	_put(stage, _hint, Vector2(460, 706))
	Sfx.levels_changed.connect(func(): for b in _bars: b.queue_redraw())
	Locale.changed.connect(_localize)
	_localize(Locale.code)
	_select(0)


func _localize(_code: String) -> void:
	UI.set_fit(_title, Locale.t("Ton"), 68)
	UI.set_fit(_hint, Locale.t("Pfeiltasten: wählen und ändern   ·   M: Musik aus   ·   S: schliessen"), 32)
	for i in _bars.size():
		_bars[i].title = Locale.t(ROWS[i][1])
		_bars[i].queue_redraw()


func open() -> void:
	_shade.visible = true
	UI.pop_in(_shade.get_child(0))


func close() -> void:
	_shade.visible = false


func _put(parent: Node, c: Control, at: Vector2) -> void:
	c.position = at
	parent.add_child(c)


func _select(i: int) -> void:
	_row = posmod(i, _bars.size())
	for j in _bars.size():
		_bars[j].chosen = j == _row
		_bars[j].queue_redraw()


func _input(e: InputEvent) -> void:
	if not (e is InputEventKey and e.pressed):
		return
	if e.keycode == KEY_M and not e.echo:
		Sfx.toggle_music()
	elif e.keycode == KEY_S and not e.echo:
		if _shade.visible: close()
		else: open()
	elif not _shade.visible:
		return
	elif e.keycode in [KEY_UP, KEY_DOWN]:
		_select(_row + (1 if e.keycode == KEY_DOWN else -1))
	elif e.keycode in [KEY_LEFT, KEY_RIGHT]:
		_bars[_row].change(Sfx.levels[_bars[_row].kind] + (1 if e.keycode == KEY_RIGHT else -1))
	elif e.keycode in [KEY_ESCAPE, KEY_ENTER, KEY_SPACE]:
		close()
	get_viewport().set_input_as_handled()  # nothing behind the panel reacts


class LevelBar extends Control:
	signal touched
	var kind := ""
	var title := ""
	var emoji := ""
	var chosen := false
	const X := 330.0
	const STEP := 52.0

	func change(v: int) -> void:
		Sfx.set_level(kind, v)
		if kind == "fx":
			Sfx.play("pop")

	func _gui_input(e: InputEvent) -> void:
		var down: bool = e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT
		var drag: bool = e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT
		if down or drag:
			touched.emit()
			if e.position.x < X - 30.0:  # the name: only choose the row
				return
			var v := clampi(ceili((e.position.x - X) / STEP), 0, 10)
			if v != Sfx.levels[kind]:
				change(v)
			accept_event()

	func _draw() -> void:
		if chosen:
			draw_style_box(UI.box(Color("#fbe3b0"), 28, 0, false), Rect2(Vector2.ZERO, size))
		var v: int = Sfx.levels[kind]
		var f := UI.font()
		UI.draw_emoji(self, emoji if v > 0 else "🔇", Vector2(62, size.y / 2.0), 54)
		draw_string(f, Vector2(116, size.y / 2.0 + 15), title, HORIZONTAL_ALIGNMENT_LEFT, 210, 42, UI.INK)
		for i in 10:
			var h := 26.0 + i * 5.0
			draw_style_box(UI.box(Color("#c8431f") if i < v else Color("#d5d9e2"), 10, 0, false), Rect2(X + i * STEP + 6, size.y / 2.0 + 36 - h, STEP - 14, h))
		draw_string(f, Vector2(X + 10 * STEP + 6, size.y / 2.0 + 15), Locale.t("aus") if v == 0 else str(v), HORIZONTAL_ALIGNMENT_CENTER, 116, 42, UI.INK)
