extends Node
## Seats at the table. A seat belongs to a phone's stable player id (kept in the
## phone's localStorage), not to a connection, so a phone that locks, reloads or
## drops keeps its seat, name and score and gets its current screen back.
##
## The host decides everything. Each seat has one current "view" (what the phone
## shows); games call show() and listen to `input`. A view carries a fresh id and
## the phone echoes it, so taps on an old screen are ignored.
##
## Phone -> host:  {t:"hello", pid, name, avatar}   {t:"input", v, value}
##                 {t:"motion", ...}  (fast channel, no view id)   {t:"clip", v, i, n, d}
## Host -> phone:  {t:"welcome", pid, seat, color, code, lang}  {t:"view", v, view}
##                 {t:"fx", kind, ...}  (one-shot: vibrate, sound)

signal player_joined(pid: String)
signal player_left(pid: String)
signal player_changed(pid: String)
signal input(pid: String, value: Variant, view: Dictionary)
signal reaction(pid: String, emoji: String)
signal motion(pid: String, data: Dictionary)

const COLORS: Array[Color] = [
	Color("#e8553f"), Color("#3f8de8"), Color("#f2b632"), Color("#46b37a"),
	Color("#a259d9"), Color("#ef7fb0"), Color("#2bb6c4"), Color("#8a6a4f"),
	Color("#b4d43a"), Color("#8492b0"),
]
const MAX_SEATS := 10
## What the phones may send as a cheer; the same list as in controller/src/views/Cheer.tsx.
const CHEERS := ["😂", "👏", "😱", "🔥", "❤️", "🧀"]
const CHEER_MS := 140
const CLIP_PARTS := 64

var players := {}  # pid -> Dictionary {pid, name, avatar, color, seat, score, link, online}
var order: Array[String] = []  # pids in seat order
var _by_link := {}  # link -> pid
var _view_seq := 0
var extra_time := false  # chosen by the host for prompt games


func _ready() -> void:
	Net.link_opened.connect(_on_link_opened)
	Net.link_closed.connect(_on_link_closed)
	Net.received.connect(_on_received)
	Locale.changed.connect(_language_changed)
	Sfx.levels_changed.connect(func(): for pid in order: _send_sound(pid))


func _language_changed(lang: String) -> void:
	for pid in order:
		for badge in players[pid].badges:
			badge.title = Locale.t(badge.key)
		_send(pid, {"t": "language", "lang": lang})


func online() -> Array[String]:
	var out: Array[String] = []
	for pid in order:
		if players[pid].online:
			out.append(pid)
	return out


func count_online() -> int:
	return online().size()


func p(pid: String) -> Dictionary:
	return players.get(pid, {})


func name_of(pid: String) -> String:
	return players.get(pid, {}).get("name", "?")


func color_of(pid: String) -> Color:
	return players.get(pid, {}).get("color", Color.WHITE)


## Show a screen on one phone. Returns the view id.
func show(pid: String, view: Dictionary) -> int:
	_view_seq += 1
	var v := view.duplicate(true)
	v["v"] = _view_seq
	if players.has(pid):
		players[pid]["view"] = v
		if players[pid].bot:
			Bots.shown(pid, v)
		else:
			_send(pid, {"t": "view", "view": v})
	return _view_seq


func show_all(view: Dictionary, pids: Array = []) -> void:
	var targets: Array = pids if not pids.is_empty() else order
	for pid in targets:
		show(pid, view)


func fx(pid: String, kind: String, extra := {}) -> void:
	var m := {"t": "fx", "kind": kind}
	m.merge(extra)
	_send(pid, m)


func add_score(pid: String, points: int) -> void:
	if players.has(pid):
		players[pid].score += points
		player_changed.emit(pid)


## Where everybody stands, shown small at the top of each phone.
func send_standing(points: Dictionary, pids: Array) -> void:
	for pid in pids:
		if not players.has(pid):
			continue
		var mine := int(points.get(pid, 0))
		var place := 1
		for q in pids:
			if int(points.get(q, 0)) > mine:
				place += 1
		var m := {"t": "score", "points": mine, "place": place if mine > 0 else 0}
		if players[pid].get("standing", {}) != m:
			players[pid]["standing"] = m
			_send(pid, m)


## A title won in a game, e.g. ⚡ Blitzfinger. Kept for the evening.
func award(pid: String, emoji: String, title: String) -> void:
	if players.has(pid):
		players[pid].badges.append({"emoji": emoji, "title": Locale.t(title), "key": title})
		player_changed.emit(pid)


func cheer(pid: String, emoji: String) -> void:
	if emoji not in CHEERS or not players.has(pid):
		return
	if players[pid].get("view", {}).get("secret", false):  # a cheer would give the author away
		return
	var now := Time.get_ticks_msec()
	if now - int(players[pid].get("cheered", -1000)) < CHEER_MS:
		return
	players[pid]["cheered"] = now
	players[pid].cheers += 1
	reaction.emit(pid, emoji)


func reset_scores() -> void:
	for pid in order:
		players[pid].score = 0
		players[pid].badges = []
		players[pid].cheers = 0
		player_changed.emit(pid)


func kick(pid: String) -> void:
	if not players.has(pid):
		return
	var link: String = players[pid].link
	_send(pid, {"t": "kicked"})
	players.erase(pid)
	order.erase(pid)
	if link != "":
		_by_link.erase(link)
		Net.drop(link)
	player_left.emit(pid)


## For local testing without phones.
func add_bot(bot_name: String) -> String:
	var pid := "bot-" + str(randi())
	_seat(pid, bot_name, "🤖", "")
	return pid


func _send(pid: String, m: Dictionary) -> void:
	var link: String = players.get(pid, {}).get("link", "")
	if link != "":
		Net.send(link, m)


func _on_link_opened(_link: String) -> void:
	pass  # wait for hello


func _on_link_closed(link: String) -> void:
	var pid: String = _by_link.get(link, "")
	_by_link.erase(link)
	if pid != "" and players.has(pid) and players[pid].link == link:
		players[pid].link = ""
		players[pid].online = false
		player_left.emit(pid)
		player_changed.emit(pid)


func _on_received(link: String, m: Dictionary) -> void:
	var t: String = m.get("t", "")
	if t == "hello":
		_hello(link, m)
		return
	var pid: String = _by_link.get(link, "")
	if pid == "" or not players.has(pid):
		return
	match t:
		"input":
			var cur: Dictionary = players[pid].get("view", {})
			# After a dropped link the phone repeats its last answer with the same n.
			var n := str(m.get("n", ""))
			if n != "" and n == players[pid].get("last_n", ""):
				return
			players[pid]["last_n"] = n
			if int(m.get("v", -1)) == int(cur.get("v", -2)):
				input.emit(pid, m.get("value"), cur)
		"motion":
			motion.emit(pid, m)
		"clip":
			_clip(pid, m)
		"rename":
			players[pid].name = _clean_name(str(m.get("name", "")))
			players[pid].avatar = str(m.get("avatar", players[pid].avatar)).left(16)
			player_changed.emit(pid)
		"react":
			cheer(pid, str(m.get("e", "")))
		"sound":
			for k in ["music", "fx"]:
				if m.get(k) is float or m.get(k) is int:
					Sfx.set_level(k, int(m[k]))
		"ping":
			Net.send(link, {"t": "pong", "at": m.get("at", 0)})


## A recording arrives in pieces and is handed on as one answer {pcm: bytes}.
func _clip(pid: String, m: Dictionary) -> void:
	var cur: Dictionary = players[pid].get("view", {})
	var n := int(m.get("n", 0))
	var i := int(m.get("i", -1))
	if cur.get("kind", "") != "record" or int(m.get("v", -1)) != int(cur.v) or n < 1 or n > CLIP_PARTS:
		return
	if i == 0:
		players[pid]["clip"] = []
	var parts: Array = players[pid].get("clip", [])
	if i != parts.size():  # a piece from an attempt that broke off
		return
	parts.append(Marshalls.base64_to_raw(str(m.get("d", ""))))
	if parts.size() < n:
		return
	players[pid].erase("clip")
	var all := PackedByteArray()
	for part in parts:
		all.append_array(part)
	if all.size() % 2 == 1:
		all.resize(all.size() - 1)
	input.emit(pid, {"pcm": all}, cur)


func _hello(link: String, m: Dictionary) -> void:
	var pid := str(m.get("pid", ""))
	if pid.length() < 8 or pid.length() > 64:
		Net.drop(link)
		return
	var nm := _clean_name(str(m.get("name", "")))
	var avatar := str(m.get("avatar", "🙂")).left(16)
	if players.has(pid):
		var pl: Dictionary = players[pid]
		var old: String = pl.link
		if old != "" and old != link:
			_by_link.erase(old)
			Net.drop(old)
		pl.link = link
		pl.online = true
		if nm != "":
			pl.name = nm
		pl.avatar = avatar
		_by_link[link] = pid
		_welcome(pid)
		if pl.has("view"):
			Net.send(link, {"t": "view", "view": pl.view})
		player_joined.emit(pid)
		player_changed.emit(pid)
		return
	if order.size() >= MAX_SEATS:
		Net.send(link, {"t": "full"})
		return
	_by_link[link] = pid
	_seat(pid, nm if nm != "" else Locale.t("Spieler %d") % (order.size() + 1), avatar, link)


func _seat(pid: String, nm: String, avatar: String, link: String) -> void:
	var used := {}
	for q in order:
		used[players[q].seat] = true
	var seat := 0
	while used.has(seat):
		seat += 1
	players[pid] = {
		"pid": pid, "name": nm, "avatar": avatar, "color": COLORS[seat % COLORS.size()],
		"seat": seat, "score": 0, "link": link, "online": true, "bot": link == "", "badges": [], "cheers": 0,
	}
	order.append(pid)
	if link != "":
		_welcome(pid)
	player_joined.emit(pid)
	player_changed.emit(pid)


func _welcome(pid: String) -> void:
	var pl: Dictionary = players[pid]
	_send(pid, {"t": "welcome", "pid": pid, "seat": pl.seat, "color": "#" + (pl.color as Color).to_html(false), "name": pl.name, "code": Net.code, "lang": Locale.code})
	_send_sound(pid)
	if pl.has("standing"):
		_send(pid, pl.standing)


func _send_sound(pid: String) -> void:
	_send(pid, {"t": "sound", "music": Sfx.levels.music, "fx": Sfx.levels.fx})


func _clean_name(s: String) -> String:
	s = s.strip_edges().replace("\n", " ")
	return s.left(16)
