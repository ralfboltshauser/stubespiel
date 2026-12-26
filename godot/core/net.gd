extends Node
## Transport: the TV app is the host. Phones reach it over a direct WebRTC data
## channel; the public PeerJS server only relays the handshake (OFFER, ANSWER,
## CANDIDATE). The server drops any socket whose message does not look like
## the official PeerJS client's (full payload fields and a real SDP), so every
## message carries type "data" and a connectionId. It also blocks an address
## after many connections, so a second route runs alongside: a small mailbox on
## the controller's own site (controller/api/signal.ts), polled over https.
## Both channels are pre-negotiated, so neither side waits for a
## data_channel_received event:
##   id 1 "game": reliable, ordered JSON text (commands, views)
##   id 2 "fast": unordered, no retransmits (motion samples)
##
## Net knows nothing about players. It reports links by their signaling id
## ("link"); Room maps links to seats.

signal link_opened(link: String)
signal link_closed(link: String)
signal received(link: String, msg: Dictionary)
signal status_changed(text: String)

const SERVER := "wss://0.peerjs.com:443/peerjs?key=peerjs"
const ICE := {"iceServers": [{"urls": ["stun:stun.l.google.com:19302", "stun:stun1.l.google.com:19302"]}]}
const CODE_ALPHABET := "ABCDEFGHJKLMNPRSTUVWXYZ"
const HEARTBEAT_SEC := 5.0
const POLL_SEC := 2.0
const GATHER_MSEC := 900  # time to collect our addresses for the mailbox answer

var code := ""
var status := "Starte …"
var online := false

var _ws := WebSocketPeer.new()
var _token := ""
var _links := {}  # link -> {pc, game, fast, open, born}
var _beat := 0.0
var _retry := -1.0
var _fails := 0
var _box: HTTPRequest
var _box_ok := false
var _box_busy := false
var _box_wait := 0.0
var _box_seen := {}
var _ws_ok := false
var _ws_state := WebSocketPeer.STATE_CLOSED


func _ready() -> void:
	if "--check-webrtc" in OS.get_cmdline_user_args():
		var peer := WebRTCPeerConnection.new()
		if peer.initialize({}) != OK or not peer.create_data_channel("game", {"negotiated": true, "id": 1}):
			push_error("Native WebRTC unavailable")
			get_tree().quit(1)
			return
		peer.close()
		print("[package] WebRTC OK ", OS.get_name(), " ", ProjectSettings.get_setting("application/config/version"))
	if "--no-net" in OS.get_cmdline_user_args():
		set_process(false)
		return
	_box = HTTPRequest.new()
	_box.timeout = 8.0
	_box.request_completed.connect(_on_box)
	add_child(_box)
	start()


func start(fixed_code := "") -> void:
	code = fixed_code if fixed_code != "" else _new_code()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--code="):
			code = a.substr(7).to_upper()
	_token = str(randi()) + str(randi())
	if "--backup-only" in OS.get_cmdline_user_args():
		_retry = INF  # test flag: only the mailbox route
	else:
		_connect_ws()


func host_id() -> String:
	return "stubespiel-" + code.to_lower()


func join_url() -> String:
	return _site() + "/?r=" + code + "&lang=" + Locale.code


func _site() -> String:
	var base := "https://stubespiel.vercel.app"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--controller="):
			base = a.substr(13)
	return base


func send(link: String, msg: Dictionary) -> void:
	var l: Dictionary = _links.get(link, {})
	if l.is_empty() or not l.open:
		return
	var ch: WebRTCDataChannel = l.game
	if ch.get_ready_state() == WebRTCDataChannel.STATE_OPEN:
		ch.put_packet(JSON.stringify(msg).to_utf8_buffer())


func drop(link: String) -> void:
	_close_link(link)


func _new_code() -> String:
	var s := ""
	for i in 4:
		s += CODE_ALPHABET[randi() % CODE_ALPHABET.length()]
	return s


func _set_status(t: String) -> void:
	if t == status:
		return
	status = t
	status_changed.emit(t)


func _connect_ws() -> void:
	_ws = WebSocketPeer.new()
	_ws.inbound_buffer_size = 1 << 20
	var url := "%s&id=%s&token=%s&version=1.5.5" % [SERVER, host_id(), _token]
	var err := _ws.connect_to_url(url)
	if not online:
		_set_status("Verbinde mit Server …")
	if err != OK:
		_schedule_retry()


func _schedule_retry() -> void:
	# The public server blocks an address for an hour after too many attempts,
	# and the whole living room shares one: back off 2, 4, 8 … 60 s.
	_ws_ok = false
	_retry = minf(60.0, 2.0 * pow(2.0, _fails))
	_fails += 1
	_update_online()


func _update_online() -> void:
	online = _ws_ok or _box_ok
	_set_status("Bereit" if online else "Server nicht erreichbar, versuche erneut …")


func _poll_box(delta: float) -> void:
	_box_wait -= delta
	if _box_busy or _box_wait > 0.0:
		return
	_box_wait = POLL_SEC
	_box_busy = _box.request("%s/api/signal?box=%s" % [_site(), host_id()]) == OK


func _on_box(result: int, http: int, _h: PackedStringArray, body: PackedByteArray) -> void:
	_box_busy = false
	# A captive portal or a local dev server may return HTML or JS with HTTP 200.
	var json := JSON.new()
	var m = json.data if result == OK and http == 200 and json.parse(body.get_string_from_utf8()) == OK else null
	var ok: bool = m is Dictionary and m.get("messages") is Array
	if ok != _box_ok:
		_box_ok = ok
		_update_online()
	if not ok:
		_box_wait = 10.0
		return
	for o in m.messages:
		if o is Dictionary and not _box_seen.has(o.get("id")):
			_box_seen[o.get("id")] = true
			var src := str(o.get("src", ""))
			if not _links.has(src):
				_open_link(src, str(o.get("sdp", "")), "dc_stube")
			if _links.has(src) and not _links[src].open:
				_answer_box(src)


func _answer_box(src: String) -> void:
	await get_tree().create_timer(GATHER_MSEC / 1000.0).timeout
	var l: Dictionary = _links.get(src, {})
	if l.is_empty() or l.answer == "":
		return
	var req := HTTPRequest.new()
	req.timeout = 8.0
	req.request_completed.connect(func(_r, _c, _h, _b): req.queue_free())
	add_child(req)
	req.request(_site() + "/api/signal", ["Content-Type: application/json"], HTTPClient.METHOD_POST,
		JSON.stringify({"box": src, "id": str(randi()), "sdp": l.answer, "candidates": l.cands}))


func _process(delta: float) -> void:
	_poll_box(delta)
	_poll_links()  # phones already connected do not need the handshake server
	if _retry >= 0.0:
		_retry -= delta
		if _retry < 0.0:
			_connect_ws()
		return
	_ws.poll()
	var st := _ws.get_ready_state()
	if st == WebSocketPeer.STATE_OPEN:
		while _ws.get_available_packet_count() > 0:
			var raw := _ws.get_packet().get_string_from_utf8()
			var m = JSON.parse_string(raw)
			if m is Dictionary:
				_on_signal(m)
		_beat -= delta
		if _beat <= 0.0:
			_beat = HEARTBEAT_SEC
			_ws_send({"type": "HEARTBEAT"})
	elif st == WebSocketPeer.STATE_CLOSED and _ws_state != WebSocketPeer.STATE_CLOSED:
		_schedule_retry()
	elif st == WebSocketPeer.STATE_CLOSED and _ws_state == WebSocketPeer.STATE_CLOSED and _retry < 0.0 and not _ws_ok:
		# connect_to_url failed before ever opening
		_schedule_retry()
	_ws_state = st


func _ws_send(m: Dictionary) -> void:
	if _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_ws.send_text(JSON.stringify(m))


func _on_signal(m: Dictionary) -> void:
	if OS.is_debug_build() and "--net-debug" in OS.get_cmdline_user_args():
		print("[sig] ", m.get("type"), " from ", m.get("src", ""))
	var type: String = m.get("type", "")
	var src: String = str(m.get("src", ""))
	var payload = m.get("payload", {})
	match type:
		"OPEN":
			_ws_ok = true
			_fails = 0
			_update_online()
		"ID-TAKEN":
			code = _new_code()
			_ws.close()
		"ERROR":
			push_warning("signal error: %s" % [payload])
		"OFFER":
			if payload is Dictionary and payload.get("sdp") is Dictionary:
				_open_link(src, payload.sdp.get("sdp", ""), str(payload.get("connectionId", "dc_stube")))
		"CANDIDATE":
			var l: Dictionary = _links.get(src, {})
			if not l.is_empty() and payload is Dictionary and payload.get("candidate") is Dictionary:
				var c: Dictionary = payload.candidate
				var pc: WebRTCPeerConnection = l.pc
				pc.add_ice_candidate(str(c.get("sdpMid", "0")), int(c.get("sdpMLineIndex", 0)), str(c.get("candidate", "")))
		"LEAVE", "EXPIRE":
			# an open link does not need the handshake server any more
			if _links.has(src) and not _links[src].open:
				_close_link(src)


func _open_link(src: String, sdp: String, cid: String) -> void:
	if _links.has(src):
		_close_link(src)
	var pc := WebRTCPeerConnection.new()
	if pc.initialize(ICE) != OK:
		push_error("WebRTC unavailable (is the webrtc_native extension loaded?)")
		return
	pc.session_description_created.connect(func(type: String, s: String) -> void:
		pc.set_local_description(type, s)
		if _links.has(src):
			_links[src].answer = s
		_ws_send({"type": "ANSWER", "dst": src, "payload": {"sdp": {"type": type, "sdp": s}, "type": "data", "connectionId": cid, "browser": "godot"}}))
	pc.ice_candidate_created.connect(func(mid: String, index: int, cand: String) -> void:
		if _links.has(src):
			_links[src].cands.append({"candidate": cand, "sdpMid": mid, "sdpMLineIndex": index})
		_ws_send({"type": "CANDIDATE", "dst": src, "payload": {"candidate": {"candidate": cand, "sdpMid": mid, "sdpMLineIndex": index}, "type": "data", "connectionId": cid}}))
	var game := pc.create_data_channel("game", {"negotiated": true, "id": 1})
	var fast := pc.create_data_channel("fast", {"negotiated": true, "id": 2, "ordered": false, "maxRetransmits": 0})
	game.write_mode = WebRTCDataChannel.WRITE_MODE_TEXT
	fast.write_mode = WebRTCDataChannel.WRITE_MODE_TEXT
	_links[src] = {"pc": pc, "game": game, "fast": fast, "open": false, "answer": "", "cands": [], "born": Time.get_ticks_msec()}
	var err := pc.set_remote_description("offer", sdp)
	if err != OK:
		push_warning("set_remote_description failed: %d" % err)


func _close_link(link: String) -> void:
	var l: Dictionary = _links.get(link, {})
	if l.is_empty():
		return
	_links.erase(link)
	(l.pc as WebRTCPeerConnection).close()
	if l.open:
		link_closed.emit(link)


func _poll_links() -> void:
	var dead: Array[String] = []
	for link in _links.keys():
		var l: Dictionary = _links[link]
		var pc: WebRTCPeerConnection = l.pc
		pc.poll()
		var game: WebRTCDataChannel = l.game
		var fast: WebRTCDataChannel = l.fast
		var gs := game.get_ready_state()
		if not l.open and gs == WebRTCDataChannel.STATE_OPEN:
			l.open = true
			link_opened.emit(link)
		for ch in [game, fast]:
			while ch.get_available_packet_count() > 0:
				var m = JSON.parse_string(ch.get_packet().get_string_from_utf8())
				if m is Dictionary:
					received.emit(link, m)
		var ps := pc.get_connection_state()
		var failed := ps == WebRTCPeerConnection.STATE_FAILED or ps == WebRTCPeerConnection.STATE_CLOSED
		if failed or (l.open and gs == WebRTCDataChannel.STATE_CLOSED):
			dead.append(link)
		elif not l.open and Time.get_ticks_msec() - l.born > 20000:
			dead.append(link)
	for link in dead:
		_close_link(link)
