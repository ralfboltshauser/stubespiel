extends "res://scenes/kit/prompt_game.gd"
## Everyone builds a secret deal by picking one catch. The author sits out
## that vote, so an odd number of voters can still earn the full six points.

const SeeSaw := preload("res://games/spaltpilz/seesaw.gd")
const DEALS := "res://games/spaltpilz/deals.json"
var _choosing := false
var _roster: Control
var _status: Label
var _perfect := {}


func start(p_players: Array[String]) -> void:
	tint = Color("#243456")
	super(p_players)
	await intro("🍄", Games.info(id_()).title, Locale.t("Wähle den Haken zu deinem Angebot. Die anderen stimmen ab. Je näher an halb Ja, halb Nein, desto mehr Punkte für dich!"))
	var rounds := 2 if players.size() <= 5 else 1
	for i in rounds:
		if players.size() < 3 or Room.count_online() < 2:
			break
		var deals := await _prepare(players.duplicate(), i)
		if deals.is_empty():
			break
		deals.shuffle()
		for j in deals.size():
			if Room.count_online() < 2:
				break
			var deal: Dictionary = deals[j]
			if deal.pid in players:
				header.text = Locale.t("Angebot %d / %d") % [j + 1, deals.size()]
				await _vote(deal)
	finished.emit(points, end_lines())


func _prepare(seated: Array, i: int) -> Array:
	_choosing = true
	new_page()
	header.text = Locale.t("Runde %d") % (i + 1)
	Sfx.music("music_think")
	Sfx.play("whoosh")
	var board := UI.board(44)
	board.size = Vector2(1500, 286)
	board.add_child(UI.fit_label(Locale.t("Welcher Haken spaltet die Runde?"), Vector2(1360, 230), 92, UI.INK))
	put(board, Vector2(210, 162), 0.1)
	_instruction(Locale.t("Wähle auf deinem Handy eine der drei Bedingungen."), 1400)
	_roster = crowd(seated, 610)
	var cards := {}
	var deck := Deck.draw(DEALS, seated.size())
	for pid in seated:
		cards[pid] = deck.pop_back()
	var selected := await collect(seated, func(pid):
		var opts := []
		for j in 3:
			opts.append({"id": str(j), "label": cards[pid].but[j]})
		opts.shuffle()
		return {"kind": "choice", "title": Locale.t("Was spaltet die Runde?"), "prompt": Locale.t("%s Aber …") % cards[pid].q, "options": opts}
	, 40.0)
	_choosing = false
	var deals := []
	for pid in selected:
		deals.append({"pid": pid, "q": cards[pid].q, "catch": cards[pid].but[int(selected[pid])]})
	await pause(0.9)
	return deals


func _instruction(text: String, width: float) -> Control:
	# The string lights run right through this line of text.
	var line := UI.card(Color(UI.NIGHT, 0.91), 40, 0)
	line.add_child(UI.fit_label(text, Vector2(width, 80), 50))
	return put(line, Vector2(960 - width / 2, 504), 0.25)


func on_roster_changed() -> void:
	if _choosing and is_instance_valid(_roster):
		_roster.refresh()


func on_answer(pid: String, _value: Variant) -> void:
	Sfx.play("submit", -4, randf_range(0.95, 1.07))
	if _choosing:
		_roster.set_done(pid)
		show(pid, {"kind": "wait", "text": Locale.t("Angebot bereit!"), "sub": Locale.t("Verrate es noch nicht."), "emoji": "🤫"})
	else:
		var remaining := _asked.filter(func(p): return p not in _got and Room.p(p).get("online", false))
		_status.text = Locale.t("%d von %d Stimmen") % [_got.size(), _got.size() + remaining.size()]
		show(pid, {"kind": "wait", "text": Locale.t("Stimme zählt!"), "sub": Locale.t("Schau auf den Fernseher."), "emoji": "🤫", "secret": true})


func _vote(deal: Dictionary) -> void:
	new_page()
	Sfx.music("music_think")
	Sfx.play("reveal", -3)
	var board := UI.board(46)
	board.size = Vector2(1590, 318)
	var body := Control.new()
	board.add_child(body)
	var q := UI.fit_label(deal.q, Vector2(1490, 134), 68, UI.INK)
	q.position = Vector2(50, 16)
	body.add_child(q)
	var condition_text := Locale.t("Aber … %s") % deal.catch
	var condition := UI.fit_label(condition_text, Vector2(1490, 140), 58, SeeSaw.NO)
	condition.position = Vector2(50, 150)
	body.add_child(condition)
	put(board, Vector2(165, 148), 0.1)
	var beam := SeeSaw.new()
	put(beam, Vector2(960, 790), 0.15)
	var ask := _instruction(Locale.t("Nimmst du das Angebot an?"), 870)
	_status = UI.fit_label(Locale.t("Stimme auf dem Handy ab"), Vector2(1600, 92), 48, UI.HONEY)
	put(_status, Vector2(160, 940), 0.4)
	show(deal.pid, {"kind": "wait", "text": Locale.t("Dein Angebot!"), "emoji": "🤫", "sub": Locale.t("Die anderen stimmen ab. Lass dir nichts anmerken."), "secret": true})
	var voters := players.filter(func(p): return p != deal.pid)
	var votes := await collect(voters, func(_pid): return {
		"kind": "choice", "title": Locale.t("Nimmst du an?"), "prompt": deal.q + " " + condition_text, "style": "big",
		"options": [{"id": "yes", "label": Locale.t("Ja"), "color": "#" + SeeSaw.YES.to_html(false)},
			{"id": "no", "label": Locale.t("Nein"), "color": "#" + SeeSaw.NO.to_html(false)}]}
	, 24.0)
	Sfx.stop_music()
	ask.hide()
	_status.text = Locale.t("Wie habt ihr gestimmt?")
	show_all({"kind": "wait", "text": Locale.t("Schau auf den Fernseher"), "emoji": "🥁"})
	var order := votes.keys()
	order.shuffle()
	if not order.is_empty():
		Sfx.play("drumroll", -5)
	await pause(0.75)
	for i in order.size():
		var pid: String = order[i]
		beam.land(pid, 0 if votes[pid] == "yes" else 1)
		Sfx.play("pop", -2, 0.91 + i * 0.055)
		await pause(0.39 if order.size() < 6 else 0.29)
	await pause(0.45)
	_result(deal.pid, beam.counts, votes)
	await pause(5.0)


func _result(author: String, counts: Array, votes: Dictionary) -> void:
	# Normalize to the closest achievable split, including 2–1 and 3–2.
	var best := floori(votes.size() / 2.0)
	var minority := mini(counts[0], counts[1])
	var bonus := roundi(6.0 * minority / best) if best > 0 else 0
	var verdict := Locale.t("Alle einig!")
	if best == 0:
		verdict = Locale.t("Zu wenige Stimmen")
	elif bonus == 6:
		verdict = Locale.t("Perfekt geteilt!")
		_perfect[author] = _perfect.get(author, 0) + 1
		UI.confetti(page, 75)
	elif bonus > 0:
		verdict = Locale.t("Fast halb und halb!") if minority == best - 1 else Locale.t("Zwei Lager!")
	if author in players:
		points[author] += bonus
		var award := Locale.t("%s bekommt einen Punkt") % Room.name_of(author) if bonus == 1 else \
			Locale.t("%s bekommt %d Punkte") % [Room.name_of(author), bonus]
		UI.set_fit(_status, verdict + "    " + award, 53)
	else:
		_status.text = verdict
	UI.bump(_status)
	Sfx.play("correct" if bonus > 0 else "whoosh")
	for pid in players:
		var mine := pid == author
		if pid in votes:
			points[pid] += 1
		show(pid, {"kind": "result", "title": Locale.t("Dein Angebot") if mine else Locale.t("Die Abstimmung"), "text": Locale.t("%d Ja, %d Nein") % counts,
			"sub": verdict if mine or pid not in votes else Locale.t("Ein Punkt fürs Abstimmen."),
			"points": bonus if mine else int(pid in votes), "emoji": "🍄", "party": mine and bonus == 6})


func end_lines() -> Array:
	var pid := champion(_perfect)
	if pid == "" or pid not in players:
		return []
	var line := Locale.t("%s hat die Runde einmal perfekt geteilt.") % Room.name_of(pid) if _perfect[pid] == 1 else \
		Locale.t("%s hat die Runde %d-mal perfekt geteilt.") % [Room.name_of(pid), _perfect[pid]]
	return [title_for(pid, "🍄", "Spaltpilz", line)]
