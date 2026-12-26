extends "res://scenes/kit/arcade.gd"
## Marmots nibble carrots, the gardener has a hammer. Points of a marmot count only once it
## dives; whoever is hit loses the bites of this visit. Everybody is the gardener once.

const Garden := preload("res://games/murmeli/garden.gd")
const UNDER := 0
const GOTO := 1
const UP := 2
const DIVE := 3
const FLAT := 4

const WINDUP := 0.34           # from the button to the blow: time to dive
const OUT := 2.0
const MOLE_SPEED := 4.6
const BITE_SEC := 0.68

class Mole:
	var pid := ""
	var p := Vector3.ZERO      # where it really is
	var state := UNDER
	var hole := -1
	var up := 0.0
	var bites := 0
	var bite_t := 0.0
	var out := 0.0
	var free := false          # the stick was let go since it popped up
	var rig: Node3D            # the whole marmot
	var arms: Node3D
	var food: MeshInstance3D
	var crumbs: CPUParticles3D
	var heap: MeshInstance3D
	var seed_ := 0.0
	var squash := 0.0
	var shown := Vector3.ZERO  # where the heap seems to be
	var goal := -1             # pilot
	var think := 0.0
	var fear := 0.0

class Keeper:
	var pid := ""
	var arm: Node3D
	var swing := -1.0          # seconds since the button, -1 = ready
	var rest := 0.0
	var struck := false
	var target := Vector3.ZERO
	var ring: MeshInstance3D
	var aim := ""              # pilot
	var think := 0.0

var garden: Garden
var moles := {}                # pid -> Mole
var keepers := {}              # pid -> Keeper
var turns := {}                # pid -> how often it had the hammer
var per_head := 1
var pace := 5.0                # of the gardener
var reach := 0.9               # radius of the blow
var hit_points := 2


func _init() -> void:
	title = Locale.t("Murmeli-Alarm")
	slogan = Locale.t("Einer hat den Hammer, alle anderen den Hunger")
	emoji = "🥕"
	steps = [[Locale.t("Du bist ein Murmeli"), Locale.t("Zieh deinen Daumen zu einem freien Loch"), "🐿️"],
		[Locale.t("Auftauchen und mampfen"), Locale.t("Tippe zum Fressen. Tippe nochmals zum Sichern!"), "🥕"],
		[Locale.t("Achtung, Gärtner!"), Locale.t("Lauf zum Murmeli und tippe auf den Hammer!"), "🔨"]]
	last_double = false
	clearing = Vector4(0, 2, 12, 0)


func start(p_players: Array[String]) -> void:
	var n := p_players.size()
	per_head = 2 if n <= 2 else 1
	round_sec = 32.0 if n <= 3 else (28.0 if n == 4 else 25.0)
	rounds = []
	for i in (n * per_head if n <= 6 else ceili(n / 2.0)):
		rounds.append(["", ""])
	super(p_players)


func build() -> void:
	garden = Garden.new()
	lake.add_child(garden)
	garden.setup(lake, players.size())
	hud.paint.draw.connect(_paint_more)
	puff(Vector3(0, -3, 0), 4)


func line_up(i: int) -> void:
	for m: Mole in moles.values():
		m.rig.queue_free()
		m.heap.queue_free()
	for k: Keeper in keepers.values():
		k.ring.queue_free()
	moles.clear()
	keepers.clear()
	var ids := here()
	# who has the hammer: whoever had it least, so that it works out with people coming and going
	var due := 0
	for pid: String in ids:
		due += maxi(0, per_head - int(turns.get(pid, 0)))
	var k := clampi(ceili(float(due) / maxi(1, rounds.size() - i)), 1, 3)
	k = clampi(k, 1, maxi(1, ids.size() - 1))
	var order := ids.duplicate()
	order.sort_custom(func(a, b): return turns.get(a, 0) < turns.get(b, 0) if turns.get(a, 0) != turns.get(b, 0) else Room.p(a).seat < Room.p(b).seat)
	var chosen := order.slice(0, k)
	var names := []
	for j in chosen.size():
		var pid: String = chosen[j]
		turns[pid] = turns.get(pid, 0) + 1
		names.append(Room.name_of(pid))
		_make_keeper(pid, (j - (chosen.size() - 1) / 2.0) * 3.0)
	rounds[i] = [Locale.t(" und ").join(names), Locale.t("hat den Hammer!") if names.size() == 1 else Locale.t("haben den Hammer!")]
	var prey := ids.filter(func(q): return not q in chosen)
	var spots := range(garden.holes.size())
	spots.sort_custom(func(a, b): return absf(garden.holes[a].x) + absf(garden.holes[a].z + 1.0) * 0.4 < absf(garden.holes[b].x) + absf(garden.holes[b].z + 1.0) * 0.4)
	for j in prey.size():
		_make_mole(prey[j], spots[j % spots.size()])
	# balance, see the numbers printed with --balance
	var crowd := float(prey.size()) / maxi(1, chosen.size())
	hit_points = 1 if prey.size() == 1 else 2
	pace = 4.0 if prey.size() == 1 else clampf(5.8 - 0.22 * crowd, 4.2, 6.0)
	if chosen.size() > 1:
		pace *= 0.89
	reach = clampf(1.05 - 0.03 * crowd, 0.8, 1.05)
	_wide()
	cut()


## Garden in the lower two thirds, village and mountains behind it.
func _wide() -> void:
	lake.cam.fov = 44.0
	_eye = Vector3(0, 7.4, 12.6)
	_look = Vector3(0, 2.35, 0)


func _make_keeper(pid: String, x: float) -> void:
	men[pid].queue_free()
	var m := Man.new()
	lake.add_child(m)
	m.setup(lake, pid, Room.color_of(pid), 1.3)
	m.floor_y = Garden.G
	m.position = Vector3(x, Garden.G, 1.35)
	m.bag.tag_up = -0.1
	men[pid] = m
	var k := Keeper.new()
	k.pid = pid
	k.arm = Node3D.new()
	m.tilt.add_child(k.arm)
	var h := lake.place(garden.hammer, Transform3D.IDENTITY, k.arm)
	h.set_surface_override_material(0, garden.knit(Room.color_of(pid)))
	var t := TorusMesh.new()
	t.inner_radius = 0.86
	t.outer_radius = 1.0
	t.rings = 40
	t.ring_segments = 6
	var rm := lake.plain(Color(1.0, 0.25, 0.12))
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	k.ring = lake.place(t, Transform3D.IDENTITY)
	k.ring.material_override = rm
	k.ring.visible = false
	keepers[pid] = k
	_pose(k, 0.0)


func _make_mole(pid: String, hole: int) -> void:
	var c := Room.color_of(pid)
	var m := Mole.new()
	m.pid = pid
	m.hole = hole
	m.p = garden.holes[hole]
	m.shown = m.p
	m.state = UP
	m.up = 1.0
	m.seed_ = float(hash(pid) % 100)
	m.rig = Node3D.new()
	lake.add_child(m.rig)
	var knit := garden.knit(c)
	lake.place(garden.marmot, Transform3D.IDENTITY, m.rig).set_surface_override_material(0, knit)
	m.arms = Node3D.new()
	m.arms.position = Vector3(0, 0.60, 0.42)
	m.rig.add_child(m.arms)
	lake.place(garden.paws, Transform3D.IDENTITY, m.arms)
	m.food = lake.place(garden.carrot, Transform3D(Basis.from_euler(Vector3(2.75, 0, 0.2)), Vector3(0, 0.05, 0.14)), m.arms)
	m.crumbs = CPUParticles3D.new()
	var bit := SphereMesh.new()
	bit.radius = 0.035
	bit.height = 0.07
	bit.radial_segments = 6
	bit.rings = 3
	bit.material = garden._m.orange
	m.crumbs.mesh = bit
	m.crumbs.amount = 12
	m.crumbs.lifetime = 0.6
	m.crumbs.direction = Vector3(0, 0.7, 1)
	m.crumbs.spread = 50.0
	m.crumbs.initial_velocity_min = 1.0
	m.crumbs.initial_velocity_max = 2.4
	m.crumbs.gravity = Vector3(0, -8, 0)
	m.crumbs.position = Vector3(0, 0.85, 0.45)
	m.crumbs.emitting = false
	m.rig.add_child(m.crumbs)
	m.heap = lake.place(garden.heap, Transform3D(Basis.IDENTITY, m.p))
	m.heap.set_surface_override_material(0, knit)
	moles[pid] = m
	var man: Man = men[pid]
	man.tilt.visible = false
	man.bag.tag_up = -0.42
	_show_mole(m, 0.0)


func phone_for(pid: String) -> Dictionary:
	if keepers.has(pid):
		return {"kind": "motion", "mode": "stick", "title": Locale.t("Du bist der Gärtner"), "accent": "#e5482f", "prompt": Locale.t("Lauf hin und tippe!"),
			"button": {"label": Locale.t("Hammer"), "emoji": "🔨", "wait": 0.7}}
	return {"kind": "motion", "mode": "stick", "title": Locale.t("Du bist ein Murmeli"), "accent": "#58a845", "prompt": Locale.t("Tippen zum Fressen, nochmals zum Sichern!"),
		"button": {"label": Locale.t("Auf / Ab"), "emoji": "🥕", "wait": 0.2}}


# --- a round -----------------------------------------------------------------------------------

func step(d: float) -> void:
	if left > round_sec - 0.05:
		for m: Mole in moles.values():     # everybody showed where it is; now hide
			m.state = DIVE
	for k: Keeper in keepers.values():
		_step_keeper(k, d)
	if keepers.size() > 1:
		Man.bump_all(keepers.keys().map(func(q): return men[q]), 0.4)
	for m: Mole in moles.values():
		_step_mole(m, d)


func over() -> bool:
	return keepers.is_empty() or moles.is_empty()


func pressed(pid: String) -> void:
	if keepers.has(pid):
		var k: Keeper = keepers[pid]
		if k.swing < 0.0 and k.rest <= 0.0:
			_aim(k)
			k.swing = 0.0
			k.struck = false
			snd.play("whoosh", -9.0, 0.8)
		return
	var m: Mole = moles.get(pid)
	if m == null:
		return
	if m.state == UNDER:
		m.hole = _hole_near(m.p, m)
		m.state = GOTO
	elif m.state == UP or m.state == GOTO:
		_dive(m)


func _hole_near(at: Vector3, me: Mole = null) -> int:
	var best := 0
	var far := INF
	for i in garden.holes.size():
		var d := garden.holes[i].distance_squared_to(at)
		if d < far and (me == null or not _taken(i, me)):
			far = d
			best = i
	return best


func _taken(i: int, me: Mole) -> bool:
	for m: Mole in moles.values():
		if m != me and m.hole == i and m.state != UNDER:
			return true
	return false


func _dive(m: Mole) -> void:
	m.state = DIVE
	if m.bites > 0:
		award(m.pid, m.bites, m.p + Vector3(0, 1.5, 0))
		count(m.pid, "eaten", m.bites)
		if m.bites > int(log_.get(m.pid, {}).get("brave", 0)):
			log_[m.pid]["brave"] = m.bites
		m.bites = 0
	snd.play("snow", -10.0, 1.3)


func _step_mole(m: Mole, d: float) -> void:
	var s := stick(m.pid, d)
	match m.state:
		UNDER:
			if s.length() > 0.2:
				m.p += Vector3(s.x, 0, s.y) * MOLE_SPEED * d
				m.p.x = clampf(m.p.x, -Garden.HALF.x, Garden.HALF.x)
				m.p.z = clampf(m.p.z, -Garden.HALF.y, Garden.HALF.y)
			else:                      # let go: slides to the nearest hole by itself
				m.p = m.p.move_toward(garden.holes[_hole_near(m.p)], 3.0 * d)
		GOTO:
			m.p = m.p.move_toward(garden.holes[m.hole], 10.0 * d)
			if m.p.distance_to(garden.holes[m.hole]) < 0.02:
				m.state = UP
				m.bites = 0
				m.bite_t = 0.0
				m.free = false
				m.squash = -0.35
				puff(m.p + Vector3(0, 0.2, 0), 10, 0.7)
				snd.play("plop", -7.0, randf_range(1.1, 1.35))
		UP:
			m.up = minf(1.0, m.up + d / 0.16)
			if s.length() < 0.35:
				m.free = true
			elif m.free and s.length() > 0.55:
				_dive(m)
				return
			m.bite_t += d
			# a little help for whoever is last
			if m.bite_t >= BITE_SEC * (0.92 if _last(m.pid) else 1.0):
				m.bite_t = 0.0
				m.bites += 1
				m.squash = 0.12
				snd.play("clack%d" % (1 + m.bites % 3), -17.0, 1.7 + 0.06 * minf(m.bites, 10))
		DIVE:
			m.up = maxf(0.0, m.up - d / 0.15)
			if m.up <= 0.0:
				m.state = UNDER
		FLAT:
			m.out -= d
			if m.out < OUT - 1.0:
				m.up = maxf(0.0, m.up - d / 0.4)
			if m.out <= 0.0:
				m.state = UNDER
				m.up = 0.0


func _last(pid: String) -> bool:
	if round_no == 0:
		return false
	var behind := false
	for q in men:
		if total.get(q, 0) < total.get(pid, 0):
			return false
		if total.get(q, 0) > total.get(pid, 0):
			behind = true
	return behind


func _aim(k: Keeper) -> void:
	var man: Man = men[k.pid]
	var ahead := Vector3(sin(man.face), 0, cos(man.face))
	k.target = man.position + ahead * 1.6
	var best := 3.0
	for m: Mole in moles.values():
		if m.state != UP:
			continue
		var gap := m.p - man.position
		gap.y = 0.0
		var far := gap.length() - 0.5 * gap.normalized().dot(ahead)
		if far < best and gap.length() < 2.6:
			best = far
			k.target = man.position + gap.normalized() * clampf(gap.length(), 1.0, 2.2)
	k.target.y = Garden.G


func _step_keeper(k: Keeper, d: float) -> void:
	var man: Man = men[k.pid]
	var s := stick(k.pid, d)
	k.rest = maxf(0.0, k.rest - d)
	man.turn_to_go = k.swing < 0.0
	if k.swing >= 0.0:
		k.swing += d
		var gap := k.target - man.position
		man.face = lerp_angle(man.face, atan2(gap.x, gap.z), 1.0 - exp(-18.0 * d))
		if not k.struck:           # a small step so that the hammer really lands there
			gap.y = 0.0
			man.move(Vector2.ZERO, pace, 12.0, d)
			man.position += gap.normalized() * clampf(gap.length() - 1.75, -0.6, 0.6) * minf(1.0, 9.0 * d)
		else:
			man.move(s * 0.25, pace, 9.0, d)
		if k.swing >= WINDUP and not k.struck:
			k.struck = true
			_blow(k)
		if k.swing > WINDUP + 0.32:
			k.swing = -1.0
	else:
		man.move(s * (0.55 if k.rest > 0.0 else 1.0), pace, 9.0, d)
	for m: Mole in moles.values():     # nobody pops up inside the snowman
		if m.up > 0.3 and m.state != FLAT:
			var gap := man.position - m.p
			gap.y = 0.0
			if gap.length() < 1.05:
				man.position += (gap.normalized() if gap.length() > 0.01 else Vector3.BACK) * (1.05 - gap.length()) * minf(1.0, 14.0 * d)
	man.position.x = clampf(man.position.x, -Garden.HALF.x - 0.6, Garden.HALF.x + 0.6)
	man.position.z = clampf(man.position.z, -Garden.HALF.y - 0.3, Garden.HALF.y + 0.5)


func _blow(k: Keeper) -> void:
	var man: Man = men[k.pid]
	var hits := 0
	var lost := 0
	for m: Mole in moles.values():
		if m.state == UP or m.state == GOTO or (m.state == DIVE and m.up > 0.6):
			if m.state == GOTO and m.up <= 0.0:
				continue
			if Vector2(m.p.x - k.target.x, m.p.z - k.target.z).length() > reach:
				continue
			hits += 1
			lost = maxi(lost, m.bites)
			if m.bites > 0:
				hud.pop(m.p + Vector3(-0.9, 0.9, 0), "−%d 🥕" % m.bites, UI.EMBER)
			m.bites = 0
			m.state = FLAT
			m.out = OUT
			m.up = 1.0
			count(m.pid, "flat")
			Room.fx(m.pid, "vibrate", {"ms": 350})
	man.squash(0.2)
	if hits > 0:
		award(k.pid, hit_points * hits, k.target + Vector3(0.6, 1.9, 0))
		count(k.pid, "hits", hits)
		snd.play("thud", 2.0, 0.85)
		snd.play("clack1", -3.0, 0.6)
		if lost >= 4 or hits > 1:
			snd.play("ooh", -5.0)
		puff(k.target + Vector3(0, 0.25, 0), 34, 1.35)
		shake(0.32 + 0.1 * hits)
	else:
		k.rest = 0.35              # the hammer sticks in the snow for a moment
		snd.play("thud", -7.0, 1.15)
		puff(k.target + Vector3(0, 0.15, 0), 16, 0.8)
		shake(0.1)


func settle() -> void:
	for m: Mole in moles.values():
		if m.state == UP:
			_dive(m)
	# all come out once more, the camera goes to the best of the round
	var best := ""
	for pid: String in gain:
		if men.has(pid) and (best == "" or gain[pid] > gain[best]):
			best = pid
	for m: Mole in moles.values():
		m.hole = _hole_near(m.p, m)
		m.state = UP
		m.p = garden.holes[m.hole]
		m.bites = 0
	for k: Keeper in keepers.values():
		k.swing = -1.0
		k.ring.visible = false
	if best != "":
		var at: Vector3 = moles[best].p if moles.has(best) else men[best].position
		_eye = at + Vector3(0, 3.1, 7.0)
		_look = at + Vector3(0, 1.2, 0)
	if "--balance" in OS.get_cmdline_user_args():
		var a := 0.0
		var b := 0.0
		for pid: String in gain:
			if keepers.has(pid):
				a += float(gain[pid]) / keepers.size()
			elif moles.has(pid):
				b += float(gain[pid]) / moles.size()
		print("BALANCE %d gardener %.1f marmot %.1f" % [players.size(), a, b])


func row_text(pid: String) -> String:
	if keepers.has(pid):
		return Locale.t("🔨 %d-mal getroffen") % (int(gain[pid]) / hit_points)
	return Locale.t("🥕 %d Rüebli gemampft") % int(gain.get(pid, 0))


func honours() -> Array:
	return [["hits", "🔨", "Oberster Gärtner", Locale.t("%s trifft %d Murmeli"), 3],
		["brave", "😎", "Nerven aus Stahl", Locale.t("%s holt %d Rüebli am Stück"), 4],
		["flat", "🥞", "Murmeli-Omelette", Locale.t("%s wird %d-mal plattgehauen"), 3],
		["eaten", "🥕", "Rüebli-Raffel", Locale.t("%s verputzt %d Rüebli"), 8]]


func gone(pid: String) -> void:
	if moles.has(pid):
		moles[pid].rig.queue_free()
		moles[pid].heap.queue_free()
		moles.erase(pid)
	if keepers.has(pid):
		keepers[pid].ring.queue_free()
		keepers.erase(pid)


# --- what you see --------------------------------------------------------------------------------

func draw(d: float) -> void:
	for k: Keeper in keepers.values():
		_pose(k, d)
	for m: Mole in moles.values():
		_show_mole(m, d)


func _pose(k: Keeper, d: float) -> void:
	var rest := -0.35 + 0.05 * sin(clock * 3.0)
	var a := rest
	var side := 0.62
	if k.swing >= 0.0:
		var t := k.swing
		if t < WINDUP * 0.68:
			var q := ease(t / (WINDUP * 0.68), 0.4)
			a = lerpf(rest, -1.15, q)
			side = lerpf(0.62, 0.15, q)
		elif t < WINDUP:
			var q := (t - WINDUP * 0.68) / (WINDUP * 0.32)
			a = lerpf(-1.15, 2.0, q * q)
			side = 0.05
		else:
			var q := (t - WINDUP) / 0.32
			a = 2.0 - 0.22 * absf(sin(q * 7.0)) * (1.0 - q) if q < 0.5 else lerpf(2.0, rest, smoothstep(0.5, 1.0, q))
			side = lerpf(0.05, 0.62, smoothstep(0.5, 1.0, q))
	k.arm.position = Vector3(side, 1.0, 0.32)
	k.arm.rotation = Vector3(a, 0, -0.12 if k.swing < 0.0 else 0.0)
	k.ring.visible = k.swing >= 0.0 and not k.struck
	if k.ring.visible:
		k.ring.position = k.target + Vector3(0, 0.12, 0)
		k.ring.scale = Vector3(1, 0.3, 1) * reach * lerpf(1.35, 1.0, k.swing / WINDUP)
		k.ring.scale.y = 0.3


func _show_mole(m: Mole, d: float) -> void:
	var t := clock + m.seed_
	var man: Man = men[m.pid]
	man.position = m.p
	man.visible = m.up > 0.35
	man.dizzy = 1.0 if m.state == FLAT else 0.0
	m.rig.visible = m.up > 0.02
	m.squash = lerpf(m.squash, 0.0, 1.0 - exp(-9.0 * d))
	if m.rig.visible:
		var rise := 1.0 - pow(1.0 - m.up, 2.0)
		m.rig.position = m.p + Vector3(0, lerpf(-1.75, -0.12, rise), 0)
		var sq := m.squash
		var party := not going and m.state == UP
		if m.state == FLAT:
			var hit := OUT - m.out
			var wob := 0.10 * sin(hit * 26.0) * exp(-hit * 5.0)
			m.rig.scale = Vector3(1.62 + wob, 0.20 - wob * 0.3, 1.62 + wob)
			m.rig.position = m.p + Vector3(0, 0.12 if m.up >= 1.0 else lerpf(-0.5, 0.12, m.up), 0)
			m.rig.rotation = Vector3(0, sin(hit * 5.0) * 0.3, 0)
		else:
			if party:
				m.rig.position.y += 0.22 * absf(sin(t * 6.0))
			m.rig.scale = Vector3(1 + sq * 0.5, 1 - sq, 1 + sq * 0.5) * 1.12
			# looks around for the hammer
			m.rig.rotation = Vector3(0.05 * sin(t * 9.0), 0.35 * sin(t * 1.7), 0.05 * sin(t * 2.3))
		m.arms.rotation.x = -0.15 + 0.16 * sin(t * 19.0) if m.state == UP and going else (-0.9 + 0.4 * sin(t * 12.0) if party else 0.0)
		m.food.scale = Vector3.ONE * (1.05 - 0.35 * m.bite_t / BITE_SEC)
	m.crumbs.emitting = m.state == UP and going and m.up >= 1.0
	# the heap follows, but never quite tells the truth
	var lie := Vector3(sin(t * 1.3) + 0.6 * sin(t * 2.9), 0, 0.8 * cos(t * 1.7)) * 0.34
	var hidden := m.state == UNDER or m.state == GOTO
	m.shown = m.shown.lerp(m.p + lie, 1.0 - exp(-7.0 * d)) if m.heap.visible else m.p
	m.heap.visible = hidden and m.up <= 0.02
	if m.heap.visible:
		m.heap.position = m.shown + Vector3(0, 0.03 * sin(t * 14.0), 0)
		m.heap.rotation.z = 0.10 * sin(t * 11.0)


func _paint_more() -> void:
	if hud.step >= 0 or not hud.rows.is_empty() or not going:
		return
	var c := hud.paint
	for m: Mole in moles.values():
		if Room.p(m.pid).is_empty():
			continue
		if m.heap.visible:         # small face so that you find yourself
			var o := hud.spot(m.heap.position + Vector3(0, 0.62, 0))
			if o != Vector2.INF:
				c.draw_circle(o + Vector2(0, -24), 25, UI.SNOW, true, -1.0, true)
				c.draw_circle(o + Vector2(0, -24), 21, Room.color_of(m.pid), true, -1.0, true)
				UI.draw_emoji(c, str(Room.p(m.pid).avatar), o + Vector2(0, -24), 28)
		elif m.state == UP:
			var o := hud.spot(m.p + Vector3(0.95, 0.95, 0))
			if o != Vector2.INF:
				var k := 1.0 + 0.35 * maxf(0.0, 1.0 - m.bite_t * 6.0)
				c.draw_circle(o, 40 * k, Color(0.05, 0.09, 0.17, 0.85), true, -1.0, true)
				c.draw_arc(o, 40 * k, -PI / 2, -PI / 2 + TAU * minf(1.0, m.bite_t / BITE_SEC), 32, Color("#ff8a2a"), 6, true)
				c.draw_string(UI.font(), o + Vector2(-40, 16), str(m.bites), HORIZONTAL_ALIGNMENT_CENTER, 80, int(44 * k), UI.HONEY)


# --- bots and silent phones -------------------------------------------------------------------------

func pilot(pid: String, d: float) -> Vector2:
	if keepers.has(pid):
		return _pilot_keeper(keepers[pid], d)
	return _pilot_mole(moles[pid], d) if moles.has(pid) else Vector2.ZERO


func _pilot_keeper(k: Keeper, d: float) -> Vector2:
	var man: Man = men[k.pid]
	k.think -= d
	if k.think <= 0.0 or not moles.has(k.aim):
		k.think = randf_range(0.25, 0.5)
		var best := INF
		for m: Mole in moles.values():
			if m.state == FLAT:
				continue
			var far := man.position.distance_to(m.p) + (0.0 if m.state == UP else 3.0) + randf() * 0.8
			for o: Keeper in keepers.values():
				if o != k and o.aim == m.pid:
					far += 4.0
			if far < best:
				best = far
				k.aim = m.pid
	if not moles.has(k.aim):
		return Vector2.ZERO
	var m: Mole = moles[k.aim]
	# In a duel, tracking the only moving mound would let the faster
	# keeper camp on it forever. Patrol the middle until it surfaces.
	var target := m.p if m.state == UP else m.shown
	if moles.size() == 1 and m.state != UP:
		target = Vector3(0.0, Garden.G, 0.0)
	var gap := target - man.position
	if m.state == UP and gap.length() < 2.3 and k.swing < 0.0 and randf() < d * 9.0:
		pressed(k.pid)
	return Vector2(gap.x, gap.z).normalized() if gap.length() > 1.3 else Vector2.ZERO


func _pilot_mole(m: Mole, d: float) -> Vector2:
	var near := INF
	for k: Keeper in keepers.values():
		var man: Man = men[k.pid]
		near = minf(near, man.position.distance_to(m.p) - (0.8 if k.swing >= 0.0 else 0.0))
	if m.state == UP:
		m.goal = -1
		if near < 3.1:
			m.fear += d
			if m.fear > m.think:   # how quick it notices, drawn when it popped up
				pressed(m.pid)
		else:
			m.fear = 0.0
		return Vector2.ZERO
	m.think -= d
	if m.state != UNDER:
		return Vector2.ZERO
	if m.goal < 0:
		var best := -INF
		for i in garden.holes.size():
			var q := -garden.holes[i].distance_to(m.p) * 0.5 + randf() * 3.0 - (6.0 if _taken(i, m) else 0.0)
			for k: Keeper in keepers.values():
				q += minf(5.0, garden.holes[i].distance_to(men[k.pid].position))
			if q > best:
				best = q
				m.goal = i
		m.think = randf_range(0.2, 0.7)
	var gap := garden.holes[m.goal] - m.p
	if gap.length() > 0.5:
		return Vector2(gap.x, gap.z).normalized()
	if m.think <= 0.0:
		if near < 3.0:
			m.goal = -1
		else:
			m.fear = 0.0
			m.think = randf_range(0.27, 0.89) if keepers.size() == 1 else randf_range(0.24, 0.76)
			pressed(m.pid)
	return Vector2.ZERO


# --- explanation --------------------------------------------------------------------------------------

func paint_step(h: Hud, ci: Control, i: int, t: float) -> void:
	var loop := fmod(t, 2.0)
	if i == 0:
		var x := sin(t * 1.9)
		h.draw_stick_phone(ci, Vector2(300, 365), Vector2(cos(t * 1.9), 0), "🥕")
		_field(ci, 460)
		for q: float in [640.0, 960.0, 1280.0]:
			_hole(ci, Vector2(q, 470))
		_heap(ci, Vector2(960 + x * 320, 450), UI.EMBER, sin(t * 16.0) * 0.06)
	elif i == 1:
		var up := smoothstep(0.2, 0.4, loop) * (1.0 - smoothstep(1.65, 1.8, loop))
		h.draw_stick_phone(ci, Vector2(300, 365), Vector2.ZERO, "🥕", (loop > 0.1 and loop < 0.35) or (loop > 1.55 and loop < 1.8))
		_field(ci, 460)
		_hole(ci, Vector2(880, 480))
		if up > 0.0:
			_marmot(ci, Vector2(880, 480 + (1.0 - up) * 260), UI.EMBER, 1.45, 480.0)
		var n := clampi(int((loop - 0.4) / 0.4) + 1, 0, 3)
		for k in n:
			UI.draw_emoji(ci, "🥕", Vector2(1080 + k * 100, 330), 88)
		if loop > 1.65:
			ci.draw_string_outline(UI.font(), Vector2(1060, 230), "+3", HORIZONTAL_ALIGNMENT_CENTER, 240, 90, 14, Hud.INK)
			ci.draw_string(UI.font(), Vector2(1060, 230), "+3", HORIZONTAL_ALIGNMENT_CENTER, 240, 90, UI.HONEY)
	else:
		h.draw_stick_phone(ci, Vector2(300, 365), Vector2(minf(1.0, loop), 0), "🔨", loop > 0.6 and loop < 0.95)
		_field(ci, 460)
		_hole(ci, Vector2(1110, 490))
		var hit := loop > 1.0
		h.draw_man(ci, Vector2(760, 510), UI.HONEY, 1.55, 0.06 * sin(t * 6.0))
		if hit:
			ci.draw_set_transform(Vector2(1110, 480), 0.0, Vector2(1.5, 0.22))
		_marmot(ci, Vector2.ZERO if hit else Vector2(1110, 480), UI.EMBER, 1.25)
		ci.draw_set_transform(Vector2.ZERO)
		var a := lerpf(-0.5, -0.9, smoothstep(0.5, 0.85, loop)) if loop < 0.85 else lerpf(-0.9, 1.45, minf(1.0, (loop - 0.85) / 0.15))
		_hammer(ci, Vector2(830, 400), a)
		if hit:
			for k in 3:
				UI.draw_emoji(ci, "⭐", Vector2(1110, 330) + Vector2(cos(t * 5.0 + k * 2.1) * 110, sin(t * 5.0 + k * 2.1) * 30), 48)


func _field(ci: Control, y: float) -> void:
	ci.draw_style_box(UI.box(Color("#dfe9f2"), 60, 0, false), Rect2(500, y - 20, 940, 110))
	ci.draw_style_box(UI.box(Color("#7a5236"), 40, 0, false), Rect2(530, y - 6, 880, 66))


func _oval(ci: Control, at: Vector2, r: Vector2, c: Color) -> void:
	var pts := PackedVector2Array()
	for k in 28:
		pts.append(at + Vector2(cos(TAU * k / 28.0) * r.x, sin(TAU * k / 28.0) * r.y))
	ci.draw_colored_polygon(pts, c)


func _hole(ci: Control, at: Vector2) -> void:
	_oval(ci, at, Vector2(96, 30), Color("#4c301f"))
	_oval(ci, at + Vector2(0, 3), Vector2(80, 22), Color("#120b08"))


func _heap(ci: Control, at: Vector2, c: Color, lean: float) -> void:
	ci.draw_circle(at + Vector2(lean * 100, -46), 38, c, true, -1.0, true)
	ci.draw_circle(at + Vector2(lean * 160, -88), 15, UI.SNOW, true, -1.0, true)
	_oval(ci, at, Vector2(92, 40), Color("#f7fbfd"))


## floor_y hides what is still in the hole.
func _marmot(ci: Control, at: Vector2, c: Color, s: float, floor_y := INF) -> void:
	var fur := Color("#a8693a")
	var cream := Color("#f0cf9c")
	var o := func(x: float, y: float, rx: float, ry: float, col: Color) -> void:
		var p := at + Vector2(x, y) * s
		if p.y + ry * s * 0.4 < floor_y:
			_oval(ci, p, Vector2(rx, ry) * s, col)
	o.call(0, -50, 52, 58, fur)
	o.call(0, -42, 34, 42, cream)
	for q: float in [-1.0, 1.0]:
		o.call(q * 40, -142, 13, 14, fur)
	o.call(0, -122, 46, 42, fur)
	o.call(0, -154, 40, 26, c)
	o.call(0, -140, 43, 9, UI.SNOW)
	o.call(0, -184, 12, 12, UI.SNOW)
	o.call(0, -84, 40, 11, c)
	for q: float in [-1.0, 1.0]:
		o.call(q * 14, -104, 17, 14, cream)
		o.call(q * 17, -124, 8, 10, UI.INK)
		o.call(q * 17 + 3, -128, 3, 3, UI.SNOW)
		o.call(q * 5, -90, 4.5, 8, UI.SNOW)
	o.call(0, -114, 9, 6, UI.INK)


func _hammer(ci: Control, at: Vector2, a: float) -> void:
	ci.draw_set_transform(at, a, Vector2.ONE)
	ci.draw_style_box(UI.box(Color("#a9713f"), 8, 0, false), Rect2(-11, -290, 22, 300))
	ci.draw_style_box(UI.box(Color("#c98a50"), 14, 0, false), Rect2(-80, -350, 160, 110))
	for q: float in [-108.0, 68.0]:
		ci.draw_style_box(UI.box(Color("#d3382c"), 16, 0, false), Rect2(q, -358, 40, 126))
	ci.draw_set_transform(Vector2.ZERO)
