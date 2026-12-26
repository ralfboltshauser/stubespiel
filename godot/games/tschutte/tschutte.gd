extends "res://scenes/kit/arcade.gd"

const Rink := preload("res://games/tschutte/rink.gd")
const SIZE := Vector2(9, 5.8)
const MOUTH := 2.35
const BALL := .76
const TINT := [Color("#fc4434"), Color("#179aff")]
const HALF := 58.0

var rink: Rink
var ball: Node3D
var halo: MeshInstance3D
var pos := Vector2.ZERO
var speed := Vector2.ZERO
var lift := 0.0
var up := 0.0
var team_names := [Locale.t("Rot"), Locale.t("Blau")]
var team := {}
var squad := [[], []]
var score := [0, 0]
var pause := 0.0
var impact := 0.0
var last_touch := ""
var kickoff := 0
var last_goal := -1


func _init() -> void:
	title = Locale.t("Schneetschutte")
	slogan = Locale.t("Zwei Teams, eine riesige Schneekugel")
	emoji = "⚽"
	steps = [
		[Locale.t("Ab zum Ball!"), Locale.t("Zieh den Daumen. Dein Schneemann schiesst von selbst."), "👣"],
		[Locale.t("Ins andere Tor!"), Locale.t("Tippe kurz vor dem Ball für einen kräftigen Schuss."), "⚽"]]
	rounds = [
		[Locale.t("Anpfiff"), Locale.t("Jedes Tor zählt für das ganze Team.")],
		[Locale.t("Zweite Hälfte"), Locale.t("Weiter geht’s auf derselben Seite!")]]
	round_sec = HALF
	last_double = false
	phone = {"kind":"motion", "mode":"stick", "button":{"label":Locale.t("Schuss"), "emoji":"⚽", "wait":1.65}}


func build() -> void:
	rink = Rink.new(lake, SIZE, MOUTH, TINT)
	ball = rink.snowball(BALL)
	halo = rink.ring(lake, rink.glow(Color("#ffb527"),1.3),BALL+.13)
	hud.paint.draw.connect(_scoreboard)
	var order := players.duplicate()
	order.shuffle()
	for i in order.size():
		team[order[i]] = i%2


func phone_for(pid: String) -> Dictionary:
	var v := super(pid)
	var t: int = team[pid]
	v.prompt = Locale.t("🔴 Rot spielt nach rechts →") if t == 0 else Locale.t("🔵 Blau spielt nach links ←")
	v.hint = Locale.t("Zum Ball laufen reicht!")
	v.accent = "#" + TINT[t].to_html(false)
	return v


func line_up(_i: int) -> void:
	for side in squad:
		for m in side:
			if m.bag.cpu:
				m.queue_free()
		side.clear()
	for pid in men:
		if team.has(pid):
			squad[team[pid]].append(men[pid])
	for pid in men:
		if not team.has(pid):
			team[pid] = 0 if squad[0].size() < squad[1].size() else 1
			squad[team[pid]].append(men[pid])
	for t in 2:
		for m in squad[t]:
			_dress(m,t,false)
		# One snowman fills each open place, with exactly the same physics
		# and decision making as a seated bot. No hidden team stat changes.
		while squad[t].size() < squad[1-t].size():
			_substitute(t)
	pause = 0
	_reset()


func _dress(m: Man, t: int, cpu: bool) -> void:
	m.bag = {"side":t, "cpu":cpu, "ready":0.0, "kick":0.0, "contact":0.0, "phase":randf()*TAU}
	var model: MeshInstance3D = m.body.get_node("Body")
	for i in model.mesh.get_surface_count():
		var surface := (model.mesh as ArrayMesh).surface_get_name(i).get_slice(".",0)
		if surface in ["hat", "scarf"]:
			model.set_surface_override_material(i, lake.shader_mat("knit",{"color":TINT[t], "stripes":1.0 if cpu else 0.0}))
	rink.ring(m,rink.colours[t],.64)


func _substitute(t: int) -> Man:
	var m := Man.new()
	lake.add_child(m)
	m.setup(lake, "", TINT[t])
	_dress(m,t,true)
	squad[t].append(m)
	return m


func gone(pid: String) -> void:
	var t: int = team[pid]
	squad[t].erase(men[pid])
	_substitute(t).position = men[pid].position


func _reset() -> void:
	frame(Vector3(0, .68, .25), 6.55, 36, 32)
	last_touch = ""
	last_goal = -1
	kickoff += 1
	pos = Vector2.ZERO
	speed = Vector2(0, 2.8 if kickoff%2 else -2.8)
	up = 0
	lift = 0
	for t in 2:
		var side: Array = squad[t]
		for k in side.size():
			var m: Man = side[(k+kickoff)%side.size()]
			var z: float = 0.0 if k == 0 else (2.2 if k%2 else -2.2) * (1 if k < 3 else 1.75)
			m.position = Vector3((3.2 if k == 0 else 5.8 if k < 3 else 3.8)*(2*t-1),0,z)
			m.face = (1-2*t)*1.1
			m.vel = Vector3.ZERO
			m.vy = 0.0
			m.bag.kick = 0.0


func _ground(m: Man) -> Vector2:
	return Vector2(m.position.x,m.position.z)


func _chase(m: Man) -> Vector2:
	var here_ := _ground(m)
	var dist := here_.distance_to(pos)
	var t: int = m.bag.side
	var rank := 0
	for other in squad[t]:
		if _ground(other).distance_to(pos) < dist:
			rank += 1
	var dir := 1.0-2.0*t
	var phase: float = clock*2.1 + m.bag.phase
	var target := pos + speed*.12
	if rank == 0 or dist < 2.8:
		target.x -= .45*dir
		target.y += .48*sin(phase)
		if dist < 2.4 and sin(phase) > .28:
			_charge(m)
	elif rank == 1:
		target = Vector2(pos.x*.58 - dir*3.7, pos.y*.46+sin(phase)*1.5)
	else:
		target = Vector2(pos.x*.65 + dir*1.65, (1 if rank%2 else -1)*3 + sin(phase))
	return ((target-here_)*1.35).limit_length(.91)


func pilot(pid: String, _d: float) -> Vector2:
	return _chase(men[pid])


func pressed(pid: String) -> void:
	if pause <= 0.0:
		_charge(men[pid])


func _charge(m: Man) -> void:
	if m.bag.ready > clock:
		return
	m.bag.ready = clock + 1.6
	m.bag.kick = clock + .50
	m.vel += Vector3(pos.x-m.position.x,0,pos.y-m.position.z).normalized()*6.5
	m.squash(.3)
	puff(m.position, 9, .6)


func step(d: float) -> void:
	hud.board = false
	var all: Array = squad[0] + squad[1]
	if pause > 0:
		pause -= d
		for m in all:
			m.vel *= exp(-d*8)
			m.animate(d)
		if pause <= 0:
			hud.big("")
			_reset()
		return
	for m: Man in all:
		var want := _chase(m) if m.bag.cpu else stick(m.pid,d)
		m.move(want,6.8,6.5,d)
	Man.bump_all(all,.28)
	for m: Man in all:
		m.position.x = clampf(m.position.x,-SIZE.x+.45,SIZE.x-.45)
		m.position.z = clampf(m.position.z,-SIZE.y+.45,SIZE.y-.45)
	# Short substeps keep the ball inside the boards at low frame rates.
	var n := ceili(d/.016)
	for k in n:
		_ball_step(d/n,all)
		if pause > 0:
			return


func _ball_step(d: float, all: Array) -> void:
	speed *= exp(-.53*d)
	pos += speed*d
	up -= d*19
	lift += up*d
	if lift < 0:
		lift = 0
		up = -up*.4 if up < -1.8 else 0.0
	if speed.length_squared() > .01:
		ball.rotate(Vector3(speed.y,0,-speed.x).normalized(),speed.length()*d/BALL)
	if absf(pos.y) > SIZE.y-BALL:
		pos.y = signf(pos.y)*(SIZE.y-BALL)
		speed.y = -signf(pos.y)*absf(speed.y)*.78
		_knock()
	if absf(pos.y) < MOUTH-.32:
		if absf(pos.x) >= SIZE.x:
			_goal(0 if pos.x > 0 else 1)
			return
	elif absf(pos.x) > SIZE.x-BALL:
		pos.x = signf(pos.x)*(SIZE.x-BALL)
		speed.x = -signf(pos.x)*absf(speed.x)*.78
		_knock()
	# Choose deepest contact, not the first seat or team in the array.
	var closest: Man
	var best := 0.0
	for m: Man in all:
		if m.bag.contact > clock:
			continue
		var depth := BALL + (.79 if m.bag.kick > clock else .51) - pos.distance_to(_ground(m))
		if depth > best:
			closest = m
			best = depth
	if closest != null:
		_shoot(closest,best)


func _knock() -> void:
	if impact < clock and speed.length() > 4:
		snd.play("clack2",-9,1.2)
		impact = clock+.1


func _shoot(m: Man, depth: float) -> void:
	var normal := _ground(m).direction_to(pos)
	var hard: bool = m.bag.kick > clock
	var run := Vector2(m.vel.x,m.vel.z)
	pos += normal * minf(depth,.15)
	if not hard and speed.dot(normal) > run.dot(normal):
		return
	var t: int = m.bag.side
	var sign_x := 1.0-2*t
	# Blend the contact angle with the far goal. A head-on run goes straight,
	# a glancing blow banks off the boards, a defender can still block a shot.
	var target := Vector2(SIZE.x*sign_x,clampf(run.y*.24,-1.4,1.4))
	var aim := pos.direction_to(target)
	var assist := .69 if hard else .46
	var direction := normal.lerp(aim,assist).normalized()
	if direction.dot(normal) < .12:
		direction = normal.rotated(.94 if normal.cross(aim)>0 else -.94)
	var power := 17.5 if hard else clampf(5.8+run.dot(normal)*.85+speed.length()*.21,5,13)
	speed = direction * power
	up = 4.4 if hard else 1.9
	last_touch = m.pid
	m.bag.contact = clock + .29
	m.bag.kick = 0.0
	m.vel -= Vector3(normal.x,0,normal.y)*2
	m.squash(.22)
	if impact < clock or hard:
		impact = clock+.13
		snd.play("thud" if hard else "plop",-4 if hard else -8,randf_range(.94,1.18))
		puff(Vector3(pos.x,.45,pos.y),18 if hard else 7,.6)
		count(m.pid,"touch")
		if not m.bag.cpu:
			Room.fx(m.pid,"vibrate",{"ms":70 if hard else 28})
		if hard:
			shake(.17)


func _goal(t: int) -> void:
	pause = 2.55
	last_goal = t
	score[t] += 1
	for m in squad[t]:
		lake.hop(m.body,.58,3)
		if not m.bag.cpu:
			gain[m.pid] += 1
			Room.fx(m.pid,"vibrate",{"ms":240})
	var scorer := ""
	if last_touch in men and team[last_touch] == t:
		count(last_touch,"goals")
		scorer = "  ·  " + Room.name_of(last_touch)
	hud.big(Locale.t("Tooor!"), Locale.t("Team %s") % team_names[t] + scorer)
	puff(Vector3(pos.x, .55, pos.y), 65, 1.35, TINT[t])
	lake.firework(Vector3(pos.x,7,-8), TINT[t])
	frame(Vector3(pos.x*.68,.4,pos.y),4.5,29,34)
	snd.play("cheer",-3)
	shake(.45)


func draw(_d: float) -> void:
	hud.board = false
	ball.position = Vector3(pos.x,BALL+lift,pos.y)
	halo.position = Vector3(pos.x,.055,pos.y)
	halo.scale = Vector3.ONE*(1.0+lift*.28+.04*sin(clock*6))


func _scoreboard() -> void:
	if hud.step >= 0 or not hud.rows.is_empty() or not going:
		return
	var ci := hud.paint
	for t in 2:
		var center := ci.size.x*.5 + (t*2-1)*275
		var rect := Rect2(center-180,38,360,92)
		var c: Color = TINT[t]
		var pulse := maxf(0,pause-2.0) if last_goal == t else 0.0
		ci.draw_style_box(UI.box(c.darkened(.35).lightened(pulse),34,0,false),rect)
		var msg := "%s   %d   →" % [team_names[t], score[t]] if t == 0 else "←   %d   %s" % [score[t], team_names[t]]
		ci.draw_string(UI.font(),Vector2(center-180,102),msg,HORIZONTAL_ALIGNMENT_CENTER,360,52,UI.SNOW)


func _result(i: int) -> void:
	# The full-time table ranks the match, not just goals after halftime.
	if i == rounds.size() - 1:
		for pid in men:
			gain[pid] = score[team[pid]]
			total[pid] = 0
	await super(i)


func row_text(pid: String) -> String:
	var t: int = team[pid]
	return "%s   %d : %d" % [team_names[t],score[t],score[1-t]]


func honours() -> Array:
	return [["goals","⚽","Torjäger",Locale.t("%s trifft %d Mal!"),1],
			["touch","🧲","Ballmagnet",Locale.t("%s war %d Mal am Ball!"),3]]


func paint_step(h: Hud, ci: Control, i: int, t: float) -> void:
	var k := fmod(t,2.0)*.5
	var run := smoothstep(0,.5,k)
	var shot := smoothstep(.46,.96 if i == 0 else .72,k)
	h.draw_stick_phone(ci,Vector2(315,350),Vector2.RIGHT*run,"⚽",i == 1 and k>.38 and k<.63)
	ci.draw_style_box(UI.box(TINT[1],20,0,false),Rect2(1240,245,118,270))
	ci.draw_rect(Rect2(1239,268,97,226),Color("#223f68"))
	h.draw_man(ci,Vector2(635+run*167,490),TINT[0],1.18,.12*run)
	UI.draw_emoji(ci,"⚽",Vector2(925+shot*363,425-105*sin(PI*shot)),143)
	if shot > .92:
		UI.draw_emoji(ci,"🎉",Vector2(1290,204),132)
