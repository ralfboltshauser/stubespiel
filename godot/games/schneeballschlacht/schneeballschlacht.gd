extends "res://scenes/kit/arcade.gd"
## Two teams on either side of a frozen brook throw snowballs. Whoever is hit is a big
## snowball with eyes for two seconds. New teams every round; a smaller team refills faster
## and throws bigger balls.

const Field := preload("res://games/schneeballschlacht/field.gd")
const REFILL := 1.45
const STUN := 2.0
const BALL_R := 0.2
const GIFTS_AT := [40.0, 28.0, 16.0]     # seconds left

var field: Field
var team_names := [Locale.t("Rot"), Locale.t("Blau")]
var balls: Array = []          # see throw()
var hits := [0, 0]
var _sizes: Array[int] = [0, 0]
var gifts: Array = []          # {node, team, kind, down, age}, one per side
var small_ := {}               # pid -> how often in the smaller team
var assist := {}               # pid -> extra reach of its balls, the last get more
var winner := -1
var _next_gift := 0
var _ring_mesh: Array = []
var _eye_white: Material
var _slow := 0.0
var _slowed := false
var _spot := Vector3.ZERO
var _pulse := [-9.0, -9.0]


func _init() -> void:
	title = Locale.t("Schneeballschlacht")
	slogan = Locale.t("Zwei Teams, zwei Schneeburgen, viel Schnee")
	emoji = "❄️"
	steps = [[Locale.t("Rot gegen Blau"), Locale.t("Weiche aus! Jeder Treffer zählt fürs ganze Team."), "🏃"],
		[Locale.t("Wurf!"), Locale.t("Tippe zum Werfen. Dein Schneemann zielt für dich!"), "❄️"],
		[Locale.t("Mauern und Geschenke"), Locale.t("Mauern schützen dich, Geschenke geben Superbälle"), "🎁"]]
	rounds = [
		[Locale.t("Runde %d") % 1, Locale.t("Rot gegen Blau")],
		[Locale.t("Runde %d") % 2, Locale.t("Neue Teams!")],
		[Locale.t("Runde %d") % 3, ""]]
	round_sec = 47.0
	phone = {"kind": "motion", "mode": "stick", "prompt": Locale.t("Triff das andere Team!"),
		"button": {"label": Locale.t("Wurf"), "emoji": "❄️", "wait": 0.8}}


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func build() -> void:
	field = Field.new()
	lake.add_child(field)
	field.setup(lake)
	for t in 2:
		gifts.append({"node": field.make_gift(), "team": t, "kind": 0, "down": false, "age": -1.0})
		_ring_mesh.append(_make_ring(Field.TEAM[t]))
	_eye_white = lake.plain(Color(0.98, 0.98, 0.98), 0.25)
	hud.paint.draw.connect(_paint_teams)


# --- teams --------------------------------------------------------------------------------------

func _teams(i: int) -> Dictionary:
	var ids: Array = men.keys()
	ids.shuffle()
	if i > 0:
		ids.sort_custom(func(a, b): return total.get(a, 0) > total.get(b, 0))
	var a := []
	var n := ids.size()
	if n % 2 == 1:         # everybody is in the smaller team about equally often
		var least := ids.duplicate()
		while a.size() < n / 2:
			var low: int = 99
			for p in least:
				low = mini(low, small_.get(p, 0))
			var c: Array = least.filter(func(p): return small_.get(p, 0) == low)
			var p: String = c[0] if a.size() % 2 == 0 else c[-1]
			a.append(p)
			least.erase(p)
		for p in a:
			small_[p] = small_.get(p, 0) + 1
	else:                  # best with worst
		for k in n / 2:
			var last := k == n / 2 - 1 and (n / 2) % 2 == 1
			if last:
				a.append(ids[k] if a.size() % 4 != 0 or a.is_empty() else ids[n - 1 - k])
			elif k % 2 == 0:
				a.append_array([ids[k], ids[n - 1 - k]])
	var red := randi() % 2
	var out := {}
	for p in ids:
		out[p] = red if p in a else 1 - red
	return out


func team(pid: String) -> int:
	return int(men[pid].bag.team)


func size_of(t: int) -> int:
	return _sizes[t]


func gone(pid: String) -> void:
	_sizes[team(pid)] -= 1


## How many times bigger the other team is, at least 1.
func odds(t: int) -> float:
	return maxf(1.0, float(size_of(1 - t)) / maxf(1.0, size_of(t)))


func refill(t: int) -> float:
	# More targets also means fewer wasted shots at protected opponents.
	# Compensating the full gap in player count would reward small teams twice.
	# In 1 v 2 both opponents aim at the same temporarily safe target.
	# Their overlapping throws already cost them enough.
	if size_of(t) == 1 and size_of(1 - t) == 2:
		return REFILL / 1.1
	return REFILL / pow(odds(t), 0.28)


func line_up(i: int) -> void:
	Engine.time_scale = 1.0
	_slow = 0.0
	_slowed = false
	_next_gift = 0
	winner = -1
	hits = [0, 0]
	balls.clear()
	for g in gifts:
		g.age = -1.0
		g.node.position.y = -9.0
	var te := _teams(i)
	var scores := total.values()
	var spread: float = 0.0 if scores.is_empty() else scores.max() - scores.min()
	_sizes = [0, 0]
	for pid in men:
		var t: int = te[pid]
		assist[pid] = 0.16 if spread == 0.0 else lerpf(0.06, 0.28, float(scores.max() - total[pid]) / spread)
		_dress(men[pid], t)
		_sizes[t] += 1
	var at := [0, 0]
	for pid in men:
		var t := team(pid)
		var n: int = _sizes[t]
		var z: float = (at[t] - (n - 1) / 2.0) * minf(2.0, 7.0 / n)
		at[t] += 1
		men[pid].position = Vector3(Field.side(t) * (5.2 + (0.9 if at[t] % 2 == 0 else 0.0)), Field.G, z)
	field.raise_walls(2 if men.size() >= 7 else 1)
	_wide()


func _wide() -> void:
	frame(Vector3(0, 0.75, -0.55), 5.75, 27.0)


## Scarf in the team's colour, a ring with an arrow at the feet, a ball in the hand.
func _dress(m: Man, t: int) -> void:
	var b := m.bag
	b.merge({"team": t, "aim": Vector2(-Field.side(t), 0), "load": 0.6, "queued": 0.0, "ball": 0.0, "fat": 0.0,
		"extra": "", "uses": 0, "wish": Vector2.ZERO, "think": 0.0, "wait": randf_range(0.3, 1.0), "skill": randf_range(0.35, 0.75), "tag_up": 0.0}, true)
	m.floor_y = Field.G
	m.turn_to_go = false
	m.face = atan2(-Field.side(t), 0.35)
	var body: MeshInstance3D = m.body.get_node("Body")
	var me := body.mesh as ArrayMesh
	for i in me.get_surface_count():
		if me.surface_get_name(i).get_slice(".", 0) == "scarf":
			body.set_surface_override_material(i, lake.shader_mat("knit", {"color": Field.TEAM[t].darkened(0.08)}))
	var ring := lake.place(_ring_mesh[t], Transform3D(Basis.IDENTITY, Vector3(0, 0.045, 0)), m)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.ring = ring
	var hold := Node3D.new()
	m.tilt.add_child(hold)
	b.hold = hold
	b.hand = []
	for i in 3:
		b.hand.append(lake.place(field.ball_shape(), Transform3D(), hold))
	# the big snowball with eyes
	var ball := Node3D.new()
	ball.position.y = 0.72
	m.tilt.add_child(ball)
	lake.place(field.ball_shape(), Transform3D(Basis.from_scale(Vector3(0.82, 0.76, 0.82)), Vector3.ZERO), ball)
	var white := SphereMesh.new()
	white.radius = 0.155
	white.height = 0.31
	white.material = _eye_white
	var black := SphereMesh.new()
	black.radius = 0.075
	black.height = 0.15
	black.material = lake.material("coal")
	for q: float in [-1.0, 1.0]:
		lake.place(white, Transform3D(Basis.IDENTITY, Vector3(q * 0.22, 0.2, 0.71)), ball)
		lake.place(black, Transform3D(Basis.IDENTITY, Vector3(q * 0.2, 0.2 + q * 0.02, 0.83)), ball)
	var nose := CylinderMesh.new()
	nose.top_radius = 0.0
	nose.bottom_radius = 0.075
	nose.height = 0.42
	nose.material = lake.material("carrot")
	lake.place(nose, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, 0.02, 0.98)), ball)
	ball.visible = false
	b.shell = ball


func _make_ring(c: Color) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 36
	for i in n:
		var a := Vector3.BACK.rotated(Vector3.UP, TAU * i / n)
		var b := Vector3.BACK.rotated(Vector3.UP, TAU * (i + 1) / n)
		for v: Vector3 in [a * 0.62, a * 0.78, b * 0.62, b * 0.62, a * 0.78, b * 0.78]:
			st.add_vertex(v)
	for v: Vector3 in [Vector3(-0.27, 0, 0.84), Vector3(0.27, 0, 0.84), Vector3(0, 0, 1.28)]:
		st.add_vertex(v)
	var me := st.commit()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = c
	me.surface_set_material(0, m)
	return me


func phone_for(pid: String) -> Dictionary:
	var v := phone.duplicate(true)
	if men.has(pid):
		var t := team(pid)
		v.prompt = Locale.t("Du bist Team %s! %s") % [team_names[t], "🔴" if t == 0 else "🔵"]
		v.button.wait = maxf(0.3, refill(t) - 0.45)
	return v


# --- play ---------------------------------------------------------------------------------------

func over() -> bool:
	return size_of(0) == 0 or size_of(1) == 0


func pressed(pid: String) -> void:
	var b: Dictionary = men[pid].bag
	if b.ball > 0.0:
		b.ball = maxf(0.05, b.ball - 0.2)          # tapping shakes the snow off faster
		men[pid].squash(0.12)
	else:
		b.queued = 1.0                      # too early? it flies as soon as the ball is ready


func step(d: float) -> void:
	for pid in men:
		var m: Man = men[pid]
		var b := m.bag
		var s := Field.side(b.team)
		var want := stick(pid, d)
		if b.ball > 0.0:
			b.ball -= d
			if b.ball <= 0.0:
				_free(m)
		if want.length() > 0.25:
			b.aim = Vector2(-s, want.y * 1.1).normalized()
		else:
			b.aim = (b.aim as Vector2).lerp(Vector2(-s, 0), 1.0 - exp(-1.5 * d))
		var target := _target(m)
		var to := Vector2(-s, 0)
		if target:
			to = Vector2(target.position.x - m.position.x, target.position.z - m.position.z)
		b.at = to
		var look := atan2(to.x, to.y) if b.ball <= 0.0 else 0.0
		m.face = lerp_angle(m.face, look, 1.0 - exp(-10.0 * d))
		m.move(want, 4.7 if b.ball <= 0.0 else 1.7, 9.0 if b.ball <= 0.0 else 4.0, d)
		b.load = minf(1.0, b.load + d / refill(b.team))
		b.queued = maxf(0.0, b.queued - d)
		if b.queued > 0.0 and b.load >= 1.0 and b.ball <= 0.0:
			_throw(m, target)
	for h in Man.bump_all(men.values(), 0.3):
		if h[2] > 3.0:
			snd.play("snow", -14.0, 1.3)
	for m in men.values():
		var s := Field.side(m.bag.team)
		field.keep_out(m, m.bag.team)
		m.position.x = s * clampf(m.position.x * s, Field.X_IN, Field.X_OUT)
		m.position.z = clampf(m.position.z, -Field.Z_MAX, Field.Z_MAX)
	_gifts(d)


func _target(m: Man) -> Man:
	var best: Man = null
	var low := 99.0
	for q in men.values():
		if q.bag.team == m.bag.team:
			continue
		var v := Vector2(q.position.x - m.position.x, q.position.z - m.position.z)
		var k := absf((m.bag.aim as Vector2).angle_to(v)) + v.length() * 0.012
		if q.bag.ball > 0.35 or q.safe > 0.4:
			k += 1.2
		if q == m.bag.get("last"):
			k -= 0.08                       # does not flicker between two
		if k < low:
			low = k
			best = q
	m.bag.last = best
	return best


func _throw(m: Man, target: Man) -> void:
	var b := m.bag
	b.load = 0.0
	b.queued = 0.0
	var to := m.position + Vector3(-Field.side(b.team) * 9.0, 0, 0)
	var dur := 0.7
	if target:
		var far := m.position.distance_to(target.position)
		dur = clampf(0.46 + far * 0.027, 0.6, 0.82)
		to = target.position + target.vel * dur * randf_range(0.45, 0.95)
		to.z = clampf(to.z, -Field.Z_MAX, Field.Z_MAX)
	var r := BALL_R * pow(odds(b.team), 0.25)
	var big: bool = b.extra == "big"
	var fan := [0.0]
	if b.extra == "three":
		fan = [-1.5, 0.0, 1.5]
	if big:
		r = 0.62
		dur += 0.12
		snd.play("whoosh", -4.0, 0.6)
	if b.extra != "":
		b.uses -= 1
		if b.uses <= 0:
			b.extra = ""
	for k: float in fan:
		if balls.size() >= Field.MAX_BALLS:
			break
		var from := m.position + Vector3(-Field.side(b.team) * 0.5, 1.1 if not big else 1.7, 0)
		balls.append({"team": b.team, "pid": m.pid, "from": from, "to": Vector3(to.x, Field.G + 0.65, to.z + k), "t": 0.0, "dur": dur,
			"arc": 1.15 if not big else 1.9, "r": r, "big": big, "add": float(assist.get(m.pid, 0.1)), "near": ""})
	m.squash(-0.22)
	m.vel += Vector3(to.x - m.position.x, 0, to.z - m.position.z).normalized() * 1.2
	snd.play("whoosh", -13.0, randf_range(1.25, 1.7))
	count(m.pid, "throws")


## Balls also land after the whistle, but then they no longer count.
func _fly(d: float) -> void:
	var k := 0
	while k < balls.size():
		var b: Dictionary = balls[k]
		var x0 := Field.along(b, b.t).x
		b.t += d
		var p := Field.along(b, b.t)
		if _lands(b, p, x0):
			balls.remove_at(k)
		else:
			k += 1
	field.show_balls(balls)


func _lands(b: Dictionary, p: Vector3, x0: float) -> bool:
	var foe: int = 1 - int(b.team)
	var wx := Field.side(foe) * Field.WALL_X
	if (x0 - wx) * (p.x - wx) <= 0.0:
		var c := field.wall_at(foe, p, b.r)
		if c >= 0:
			field.smash(foe, c, 3 if b.big else 1)
			snd.play("thud", -8.0, 1.2 if not b.big else 0.8)
			if b.big:
				shake(0.3)
				_splash(b, p, null)
			return true
	if b.t > b.dur * 0.45 and p.y < Field.G + 1.75:
		for m in men.values():
			if m.bag.team != foe:
				continue
			var flat := Vector2(m.position.x - p.x, m.position.z - p.z).length()
			var reach: float = 0.42 + b.r + b.add + clampf((hits[foe] - hits[b.team]) * 0.016, 0.0, 0.12)
			if flat < reach:
				if m.bag.ball > 0.0 or m.safe > 0.0:
					m.vel += Vector3(Field.side(foe), 0, 0) * 1.5
					field.burst(p, 0.7, false)
					snd.play("snow", -10.0, 1.2)
					if not b.big:
						return true
				_hit(b, m, p)
				_splash(b, p, m)
				return true
			elif flat < reach + 0.55:
				b.near = m.pid
	if p.y < Field.G + b.r * 0.4:
		field.burst(p, 1.6 if b.big else 0.75, b.big)
		snd.play("snow", -9.0 if not b.big else -3.0, randf_range(0.9, 1.3))
		if b.near != "" and going:
			count(b.near, "dodged")
		_splash(b, p, null)
		return true
	return false


## The giant ball also gets those who stand near by.
func _splash(b: Dictionary, p: Vector3, but: Man) -> void:
	if not b.big:
		return
	shake(0.5)
	snd.play("iceboom", -8.0, 1.3)
	field.burst(p + Vector3(0.4, 0.2, 0.3), 1.9)
	for m in men.values():
		if m != but and m.bag.team != b.team and m.position.distance_to(p) < 2.1:
			_hit(b, m, p)


func _hit(b: Dictionary, m: Man, p: Vector3) -> void:
	if m.bag.ball > 0.0 or m.safe > 0.0:
		return
	var away := Vector3(Field.side(m.bag.team), 0, clampf(m.position.z - p.z, -0.6, 0.6)).normalized()
	m.vel = away * (5.0 if b.big else 3.4)
	m.vy = 3.4 if b.big else 2.2
	m.squash(0.35)
	m.bag.ball = STUN / pow(odds(m.bag.team), 0.2)
	m.bag.fat = minf(0.42, m.bag.fat + 0.14)
	m.bag.queued = 0.0
	field.burst(m.position + Vector3(0, 0.9, 0), 1.35)
	snd.play("thud", -4.0, randf_range(0.95, 1.25))
	snd.play("snow", -5.0, 0.8)
	shake(0.14)
	if not going:
		return
	Room.fx(m.pid, "vibrate", {"ms": 220})
	hits[b.team] += 1
	_pulse[b.team] = clock
	count(m.pid, "got")
	count(b.pid, "hits")
	# Share each hit. Otherwise a solo player could get twice the points
	# of either opponent for a tied game purely from having faster refills.
	for pid in men:
		if team(pid) == b.team:
			gain[pid] += 1
	hud.pop(m.position + Vector3(0, 2.0, 0), "+%d" % factor, Field.TEAM[b.team])
	if men.has(b.pid):
		Room.fx(b.pid, "vibrate", {"ms": 40})
	if randf() < 0.25:
		snd.play(["ooh", "wow"][randi() % 2], -12.0, randf_range(1.0, 1.2))
	if left < 2.2 and not _slowed and round_sec > 0.0:
		_slowed = true                     # the last hit, slowly and close
		_slow = 1.5
		_spot = m.position
		Engine.time_scale = 0.28
		snd.play("whoosh", -5.0, 0.45)


func _free(m: Man) -> void:
	m.bag.ball = 0.0
	m.safe = 0.9
	m.bag.load = maxf(m.bag.load, 0.7)
	m.jump(4.2)
	field.burst(m.position + Vector3(0, 0.8, 0), 1.15)
	snd.play("plop", -10.0, 1.2)


# --- presents -------------------------------------------------------------------------------------

func _gifts(d: float) -> void:
	if _next_gift < GIFTS_AT.size() and left < GIFTS_AT[_next_gift]:
		var kind := (_next_gift + round_no) % 2
		_next_gift += 1
		var at := Vector3(randf_range(4.9, 7.6), 8.5, randf_range(-2.6, 2.6))
		for g in gifts:                    # one for each side, the same thing at the same place
			g.kind = kind
			g.age = 0.0
			g.down = false
			g.node.position = Vector3(at.x * Field.side(g.team), at.y, at.z)
			g.node.get_node("Big").visible = kind == 0
			g.node.get_node("Three").visible = kind == 1
			g.node.get_node("Chute").visible = true
			g.node.get_node("Chute").scale = Vector3.ONE
		snd.play("chime2", -8.0)
	for g in gifts:
		if g.age < 0.0:
			continue
		g.age += d
		var n: Node3D = g.node
		var ground := Field.G + 0.55
		if n.position.y > ground:
			n.position.y = maxf(ground, n.position.y - 2.5 * d)
			n.rotation.z = sin(clock * 2.2) * 0.14
			if n.position.y <= ground:
				field.burst(n.position - Vector3(0, 0.4, 0), 0.9, false)
				snd.play("snow", -10.0)
		else:
			n.rotation.z = 0.0
			n.rotation.y += d * 1.2
			n.position.y = ground
			var ch: Node3D = n.get_node("Chute")
			ch.scale = ch.scale.lerp(Vector3(1.0, 0.02, 1.0), 1.0 - exp(-4.0 * d))
			ch.visible = ch.scale.y > 0.08
		if n.position.y < Field.G + 1.7:
			for m in men.values():
				if m.bag.team == g.team and m.bag.ball <= 0.0 and Vector2(m.position.x - n.position.x, m.position.z - n.position.z).length() < 1.1:
					m.bag.extra = "big" if g.kind == 0 else "three"
					m.bag.uses = 1 if g.kind == 0 else 2
					m.bag.load = 1.0
					m.squash(-0.3)
					hud.pop(m.position + Vector3(0, 2.4, 0), Locale.t("Riesenball!") if g.kind == 0 else Locale.t("Dreifach!"), UI.SNOW)
					snd.play("chime4", -5.0)
					Room.fx(m.pid, "vibrate", {"ms": 90})
					count(m.pid, "gifts")
					g.age = -1.0
					break
		if g.age > 13.0:
			g.age = -1.0
		if g.age < 0.0:
			field.burst(n.position, 0.9, false)
			n.position.y = -9.0


# --- every frame ------------------------------------------------------------------------------------

func draw(d: float) -> void:
	if field == null:
		return
	# Team counters replace the individual leaderboard during play.
	if going:
		hud.board = false
	_fly(d)
	if _slow > 0.0:
		_slow -= d / Engine.time_scale
		frame(_spot + Vector3(0, 0.8, 0), 2.7, 22.0)
		if _slow <= 0.0 or not going:
			_slow = 0.0
			Engine.time_scale = 1.0
			if going:
				_wide()
	for m in men.values():
		var b: Dictionary = m.bag
		if not going and b.ball > 0.0 and winner >= 0:
			b.ball -= d
			if b.ball <= 0.0:
				b.ball = 0.0
				field.burst(m.position + Vector3(0, 0.8, 0), 1.0)
		var shell: Node3D = b.shell
		var on: bool = b.ball > 0.0
		if on and not shell.visible:
			shell.scale = Vector3.ONE * 0.5
		shell.visible = on
		if on:
			shell.scale = shell.scale.lerp(Vector3.ONE, 1.0 - exp(-14.0 * d))
			var k: float = 0.13 if b.ball < 0.6 else 0.03
			shell.rotation = Vector3(sin(clock * 9.0) * 0.06, sin(clock * (48.0 if b.ball < 0.6 else 3.0)) * k * 2.0, sin(clock * (41.0 if b.ball < 0.6 else 5.0)) * k)
		b.fat = maxf(0.0, b.fat - d * 0.022)
		var f: float = 1.0 + b.fat
		m.body.scale = m.body.scale.lerp(Vector3(f, 1.0 + b.fat * 0.12, f), 1.0 - exp(-8.0 * d))
		var ring: Node3D = b.ring
		ring.position.y = Field.G + 0.04 - m.position.y
		var to: Vector2 = b.get("at", Vector2(-Field.side(b.team), 0))
		ring.rotation.y = lerp_angle(ring.rotation.y, atan2(to.x, to.y), 1.0 - exp(-14.0 * d))
		_show_hand(m, on)


func _show_hand(m: Man, hidden: bool) -> void:
	var b := m.bag
	var hold: Node3D = b.hold
	hold.visible = not hidden
	var k := smoothstep(0.0, 1.0, float(b.load))
	b.tag_up = lerpf(b.tag_up, 0.95 if b.extra == "big" and not hidden else 0.0, 0.2)
	for i in 3:
		var h: Node3D = b.hand[i]
		h.visible = i == 0 or b.extra == "three"
		if b.extra == "big":
			h.transform = Transform3D(Basis.from_scale(Vector3.ONE * 0.58), Vector3(0, 2.15 + 0.05 * sin(clock * 6.0), 0))
		elif b.extra == "three":
			var a := clock * 4.0 + TAU * i / 3.0
			h.transform = Transform3D(Basis.from_scale(Vector3.ONE * 0.2), Vector3(cos(a) * 0.8, 1.0, sin(a) * 0.8))
		else:
			h.transform = Transform3D(Basis.from_scale(Vector3.ONE * maxf(0.02, 0.24 * k * pow(odds(b.team), 0.25))), Vector3(-0.5, 0.95 + 0.1 * k, 0.42))


# --- bots and silent phones ---------------------------------------------------------------------------

func pilot(pid: String, d: float) -> Vector2:
	var m: Man = men[pid]
	var b := m.bag
	var s := Field.side(b.team)
	b.wait -= d
	if b.wait <= 0.0:
		if b.ball > 0.0:
			pressed(pid)
			b.wait = randf_range(0.25, 0.5)
		elif b.load >= 1.0:
			pressed(pid)
			b.wait = randf_range(0.15, 0.7)
	b.think -= d
	if b.think <= 0.0:
		b.think = randf_range(0.5, 1.3)
		var goal := Vector2(s * randf_range(4.2, 7.6), randf_range(-3.4, 3.4))
		if randf() < 0.25:                    # behind a wall
			goal = Vector2(s * 4.5, (randi() % 3 - 1) * 2.9)
		b.wish = Vector2.ZERO if randf() < 0.22 else (goal - Vector2(m.position.x, m.position.z)).limit_length(1.0)
		var g: Dictionary = gifts[b.team]
		if g.age > 0.5 and b.extra == "":
			var v := Vector2(g.node.position.x - m.position.x, g.node.position.z - m.position.z)
			if v.length() < 6.0 and randf() < 0.75:
				b.wish = v.limit_length(1.0)
				b.think = minf(0.35, v.length() / 5.0)
		for q in balls:                       # sidestep what comes flying
			if q.team != b.team and Vector2(q.to.x - m.position.x, q.to.z - m.position.z).length() < 1.3 and randf() < b.skill:
				b.wish = Vector2(0, 1.0 if m.position.z > q.to.z else -1.0)
				if absf(m.position.z + b.wish.y) > Field.Z_MAX:
					b.wish.y *= -1.0
				b.think = 0.35
	return b.wish


# --- the end of a round --------------------------------------------------------------------------------

func settle() -> void:
	Engine.time_scale = 1.0
	winner = -1 if hits[0] == hits[1] else (0 if hits[0] > hits[1] else 1)
	for pid in men:
		var t := team(pid)
		if winner == -1:
			gain[pid] += 2
		elif t == winner:
			gain[pid] += 4
	if OS.has_environment("SB_LOG"):
		print("TEAMS %d:%d hits %d:%d" % [size_of(0), size_of(1), hits[0], hits[1]])


func _result(i: int) -> void:
	var wait := 2.2
	if winner == -1:
		winner = 2
		hud.big(Locale.t("Unentschieden!"), Locale.t("%d zu %d: +%d für alle") % [hits[0], hits[1], 2 * factor])
		_wide()
	else:
		hud.big(Locale.t("Team %s gewinnt!") % team_names[winner],
			Locale.t("%d zu %d Treffer: +%d für jeden im Team") % [hits[winner], hits[1 - winner], 4 * factor])
		frame(Vector3(Field.side(winner) * 5.2, 1.6, 0), 4.3, 22.0)
	snd.play("cheer", -7.0)
	for m in men.values():
		if m.bag.ball > 0.0:
			m.bag.ball = 0.05
		m.face = 0.0
		if m.bag.team == winner or winner == 2:
			lake.hop(m.body, 0.55, 4)
	await sleep(wait)
	hud.big("")
	await super(i)


func row_text(pid: String) -> String:
	if not men.has(pid):
		return ""
	var bonus := 2 if winner == 2 or winner == -1 else (4 if team(pid) == winner else 0)
	return Locale.t("%s · %d Treffer%s") % [team_names[team(pid)], hits[team(pid)], Locale.t(" + Sieg") if bonus == 4 else ""]


func honours() -> Array:
	return [["hits", "🎯", "Volltreffer", Locale.t("%s hat %d-mal getroffen"), 3],
		["got", "☃️", "Lebende Schneekugel", Locale.t("%s wurde %d-mal eingeschneit"), 3],
		["dodged", "🤸", "Schlangenmensch", Locale.t("%s ist %d Bällen knapp entwischt"), 3],
		["gifts", "🎁", "Päcklijäger", Locale.t("%s hat %d Geschenke geschnappt"), 2]]


# --- on top of the picture ------------------------------------------------------------------------------

func _paint_teams() -> void:
	if hud.step >= 0 or men.is_empty() or not hud.rows.is_empty():
		return
	var ci := hud.paint
	var f := UI.font()
	for m in men.values():                    # a little pennant in the team's colour under each name
		if not m.visible or (not going and hud._big.text != ""):
			continue
		var o := hud.spot(m.position + Vector3(0, 2.05 + float(m.bag.tag_up), 0))
		if o == Vector2.INF:
			continue
		var c: Color = Field.TEAM[m.bag.team]
		if men.size() > 6:
			ci.draw_arc(o + Vector2(0, -30), 33, 0, TAU, 32, c, 7, true)
		ci.draw_colored_polygon(PackedVector2Array([o + Vector2(-19, 0), o + Vector2(19, 0), o + Vector2(0, 19)]), c)
	if not going:
		return
	var mid := Vector2(ci.size.x / 2.0, 84)
	for t in 2:
		var s := Field.side(t)
		var k := 1.0 - clampf((clock - float(_pulse[t])) / 0.35, 0.0, 1.0)
		var r := Rect2(mid + Vector2(68 if s > 0 else -328, -40), Vector2(260, 80)).grow(7.0 * k)
		ci.draw_style_box(UI.box(Field.TEAM[t].darkened(0.22).lerp(Color.WHITE, 0.35 * k), 30, 0, false), r)
		var word := r.position + Vector2(94 if s > 0 else 14, 55 + 7 * k)
		ci.draw_string(f, word, team_names[t], HORIZONTAL_ALIGNMENT_CENTER, 150, 46, UI.SNOW)
		var num := r.position + Vector2(8 if s > 0 else 162, 61 + 7 * k)
		ci.draw_string(f, num, str(hits[t]), HORIZONTAL_ALIGNMENT_CENTER, 90, int(62 + 14 * k), UI.SNOW)
	if factor > 1:
		ci.draw_style_box(UI.box(UI.HONEY, 20, 0, false), Rect2(mid + Vector2(-88, 66), Vector2(176, 46)))
		ci.draw_string(f, mid + Vector2(-88, 101), Locale.t("doppelt!"), HORIZONTAL_ALIGNMENT_CENTER, 176, 34, UI.INK)


# --- how to play ------------------------------------------------------------------------------------------

func _ball2(ci: Control, at: Vector2, r: float) -> void:
	ci.draw_circle(at, r + 4, Color("#9db8cc"), true, -1.0, true)
	ci.draw_circle(at, r, Color("#f7fbfd"), true, -1.0, true)


func _wall2(ci: Control, at: Vector2, n: int) -> void:
	for i in n:
		ci.draw_style_box(UI.box(Color("#dbe8f1") if i % 2 == 0 else Color("#c9dbe8"), 20, 0, false), Rect2(at + Vector2(-44, -58 * (i + 1)), Vector2(88, 54)))


func _mate(h: Hud, ci: Control, at: Vector2, t: int, s := 1.0, lean := 0.0) -> void:
	ci.draw_set_transform(at, 0.0, Vector2(1, 0.32))
	ci.draw_arc(Vector2.ZERO, 82 * s, 0, TAU, 40, Field.TEAM[t], 16, true)
	h.draw_man(ci, at, Field.TEAM[t], s, lean)


func _shell2(ci: Control, at: Vector2, t: int) -> void:
	_ball2(ci, at + Vector2(0, -84), 92)
	ci.draw_circle(at + Vector2(0, -182), 30, Field.TEAM[t], true, -1.0, true)
	for q: float in [-1.0, 1.0]:
		ci.draw_circle(at + Vector2(q * 28, -108), 21, Color.WHITE, true, -1.0, true)
		ci.draw_arc(at + Vector2(q * 28, -108), 21, 0, TAU, 24, UI.INK, 3, true)
		ci.draw_circle(at + Vector2(q * 25, -106), 9, UI.INK, true, -1.0, true)
	ci.draw_colored_polygon(PackedVector2Array([at + Vector2(-9, -84), at + Vector2(9, -84), at + Vector2(2, -46)]), Color("#f07a2e"))


func paint_step(h: Hud, ci: Control, i: int, t: float) -> void:
	var hop := absf(sin(t * 5.0)) * 8.0
	if i == 0:
		var a := sin(t * 2.4)
		h.draw_stick_phone(ci, Vector2(250, 365), Vector2(0.25, a), "❄️")
		var x := 640.0 + a * 60.0
		_mate(h, ci, Vector2(x, 530 - hop), 0, 1.35, a * 0.06)
		var b := fmod(t, 1.4) / 1.4
		_ball2(ci, Vector2(lerpf(1080, 400, b), 330 - 150 * sin(b * PI) + 120 * b), 20)
		ci.draw_style_box(UI.box(Color("#7fb6dd"), 24, 0, false), Rect2(860, 500, 130, 60))
		_mate(h, ci, Vector2(1240, 530), 1, 1.35, sin(t * 3.0) * 0.05)
	elif i == 1:
		var k := fmod(t, 2.0)
		h.draw_stick_phone(ci, Vector2(250, 365), Vector2.ZERO, "❄️", k < 0.35)
		_mate(h, ci, Vector2(620, 530), 0, 1.35, 0.14 if k < 0.35 else 0.0)
		if k < 0.9:
			_mate(h, ci, Vector2(1230, 530), 1, 1.35)
			if k > 0.2:
				var b := (k - 0.2) / 0.7
				for j in 7:
					var q := maxf(0.0, b - j * 0.035)
					ci.draw_circle(Vector2(lerpf(700, 1210, q), 400 - 190 * sin(q * PI)), 24 - j * 2.5, Color(Field.TEAM[0], 0.5 - j * 0.06), true, -1.0, true)
				_ball2(ci, Vector2(lerpf(700, 1210, b), 400 - 190 * sin(b * PI)), 26)
		else:
			_shell2(ci, Vector2(1230 + sin(t * 40.0) * 5.0, 530), 1)
			ci.draw_string(UI.font(), Vector2(1130, 300 - 60 * (k - 0.9)), "+1", HORIZONTAL_ALIGNMENT_CENTER, 200, 90, UI.HONEY)
	else:
		_mate(h, ci, Vector2(230, 530), 0, 1.15)
		var k := fmod(t, 1.6) / 1.6
		_wall2(ci, Vector2(400, 540), 3 if t < 1.6 else 2)
		if k < 0.6:
			_ball2(ci, Vector2(lerpf(760, 440, k / 0.6), 430 - 90 * sin(k / 0.6 * PI)), 22)
		else:
			for j in 7:
				ci.draw_circle(Vector2(445, 420) + Vector2.from_angle(j * 0.9) * 150.0 * (k - 0.6), 14 * (1.6 - k), UI.SNOW, true, -1.0, true)
		var y := minf(0.0, -160.0 + t * 75.0)
		var o := Vector2(1010 + sin(t * 2.0) * 10.0, 440 + y)
		for j in 5:
			ci.draw_line(o, o + Vector2(-100 + j * 50, -130), UI.SNOW, 3, true)
		var pts := PackedVector2Array()
		for j in 21:
			pts.append(o + Vector2(0, -125) + Vector2(-cos(PI * j / 20.0) * 108, -sin(PI * j / 20.0) * 74))
		ci.draw_colored_polygon(pts, UI.HONEY)
		_ball2(ci, o + Vector2(0, 26), 48)
		ci.draw_line(o + Vector2(0, -22), o + Vector2(0, 74), UI.EMBER, 12, true)
		ci.draw_line(o + Vector2(-48, 26), o + Vector2(48, 26), UI.EMBER, 12, true)
		_mate(h, ci, Vector2(1280, 530 - hop), 1, 1.15)
