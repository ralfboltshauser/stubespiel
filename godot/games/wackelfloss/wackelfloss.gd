extends "res://scenes/kit/arcade.gd"
## All rafts get the same cargo, in the same place. The phone sets the
## position of the counterweight, not a velocity. No recentering needed.
const Freight := preload("res://games/wackelfloss/freight.gd")
const GREEN := Color("#71f9b4")
const PERIOD := 6.0
const TOL := 0.32
const TARGET := 2.75
const GAUGE := 119.0

class Boat:
	var deck: Node3D
	var cargo: MeshInstance3D
	var nameplate: Vector2
	var lean := 0.0
	var turn := 0.0
	var spin := 0.0
	var charge := 0.0
	var saved := 0
	var autopilot := 0.0
	var think := 0.0

var freight: Freight
var boats := {}
var order := []
var side := []
var load_x := 0.0
var age := 0.0
var batch := -1
var elapsed := 0.0
var scored := false
var base_radius := 0.0

func _init() -> void:
	title = Locale.t("Wackelfloss")
	slogan = Locale.t("Wer bringt die Kuh trocken ans Ufer?")
	emoji = "🐄"
	steps = [[Locale.t("Gegengewicht"), Locale.t("Kuh rechts? Neige das Handy nach links."), "🐄"],
		[Locale.t("Bleib im Grünen"), Locale.t("Halte das Floss gerade, bis der Balken voll ist."), "🟢"]]
	rounds = [
		[Locale.t("Die Züglete"), Locale.t("Neige das Handy zur leichten Seite.")],
		[Locale.t("Seegang"), Locale.t("Jetzt rutscht die Ladung.")],
		[Locale.t("Die wilde Fahrt"), ""]]
	round_sec = PERIOD * 7
	phone = {"kind": "motion", "mode": "balance", "prompt": Locale.t("Gleich die Ladung aus!"),
		"hint": Locale.t("Neig das Handy gegen die Ladung."), "touchHint": Locale.t("Zieh den Finger nach links oder rechts."),
		"button": {"emoji": emoji}}
	clearing = Vector4(0,0,22,0)

func build() -> void:
	freight = Freight.new()
	hud.tags = false
	hud.paint.draw.connect(_gauges)
	var pool := PlaneMesh.new()
	pool.size = Vector2(48,28)
	pool.material = lake.shader_mat("water", {"noise": lake.tex("noise.png"), "stir": 0.08})
	lake.place(pool, Transform3D(Basis.IDENTITY,Vector3(0,0.05,5)))
	var line: Array[Vector3] = []
	for j in 7:
		var x := (j-3)*6.0
		lake.lantern_post(Vector3(x,0,-9.3),0.0)
		line.append(Vector3(x,1.56,-9.3))
	lake.string_lights(line)
	puff(Vector3.DOWN*4,4)

func line_up(i: int) -> void:
	for b: Boat in boats.values():
		b.deck.queue_free()
	boats.clear()
	order = [0,1,2,3,0,1,0]
	order.shuffle()
	order[order.find(0)] = order[0]
	order[0] = 0
	side.clear()
	var s := 1.0 if randf() < 0.5 else -1.0
	for j in 7:
		if j > 0 and (j < 2 or randf() < 0.74):
			s *= -1.0
		side.append(s * randf_range(0.49,0.83))
	batch = -1
	elapsed = 0.0
	age = 0.0
	load_x = side[0]
	# Two rows for big families. Reserve the same physical screen space for
	# each player and offset the further boats to correct for perspective.
	var n := men.size()
	var back := floori(n/2.0) if n >= 5 else 0
	var cols := maxi(1,n-back)
	var pitch := deg_to_rad(31.0 if back else 20.0)
	base_radius = maxf(3.4 if back == 0 else 5.1, cols * 1.80)
	frame(Vector3(0,1.25,0),base_radius,rad_to_deg(pitch),31.0)
	var dist := _eye.distance_to(_look)
	var focal := 540.0/tan(deg_to_rad(15.5))
	for k in n:
		var pid: String = men.keys()[k]
		var m: Man = men[pid]
		var b := Boat.new()
		boats[pid] = b
		var col := k if k < back else k-back
		var width := 1860.0/(back if k < back else cols)
		var x := 30.0 + (col+0.5)*width
		var y := 630.0 if back == 0 else (400.0 if k < back else 771.0)
		var slope := (y-540.0)/focal
		var z := (slope*dist - 0.52*cos(pitch) + slope*0.52*sin(pitch))/(sin(pitch)+slope*cos(pitch))
		var depth := dist + 0.52*sin(pitch) - z*cos(pitch)
		b.deck = Node3D.new()
		lake.add_child(b.deck)
		b.deck.position = Vector3((x-960.0)*depth/focal,0.73,z)
		lake.place(freight.raft,Transform3D.IDENTITY,b.deck)
		b.nameplate = Vector2(x, minf(988.0, y + minf(220.0,1.4*focal/depth+53.0)))
		b.cargo = lake.place(freight.toys[0],Transform3D.IDENTITY,b.deck)
		b.cargo.position = Vector3(load_x*1.41,0.22,-0.48)
		m.turn_to_go = false
		m.position = b.deck.position + Vector3(0,0.21,0.58)
		m.face = 0.0
		m.animate(0.01)

func gone(pid: String) -> void:
	boats[pid].deck.queue_free()
	boats.erase(pid)

func pilot(pid: String, d: float) -> Vector2:
	var b: Boat = boats[pid]
	b.think -= d
	if b.think <= 0:
		b.think = randf_range(0.4,0.86)
		b.autopilot = clampf(-load_x + randf_range(-0.39,0.39),-1.0,1.0)
	return Vector2(b.autopilot,0)

func step(d: float) -> void:
	elapsed += d
	hud.board = false
	var j := mini(6, floori(elapsed / PERIOD))
	age = elapsed - j * PERIOD
	if j != batch:
		batch = j
		scored = false
		for b: Boat in boats.values():
			b.cargo.mesh = freight.toys[order[j]]
			b.cargo.visible = true
			b.charge = 0
		snd.play("whoosh",-9)
	var shift := smoothstep(1.5,3.5,age)
	load_x = side[j]
	if round_no == 1:
		load_x *= 1.0 - 0.68 * shift
	elif round_no == 2:
		load_x *= 1.0 - 1.72 * shift
	if age >= 0.68 and age-d < 0.68:
		snd.play("thud",-4,0.88 if order[j] == 0 else 1.18)
		shake(0.12)
	for pid in boats:
		_balance(pid,d)
	if age >= 5.0 and not scored:
		scored = true
		var splashed := false
		for pid in boats:
			var b: Boat = boats[pid]
			if b.charge < TARGET:
				splashed = true
				Room.fx(pid,"vibrate",{"ms":170})
			else:
				b.saved += 1
				count(pid,"safe")
		if splashed:
			snd.play("aww",-9)
	if age >= 5.56 and age-d < 5.56:
		var wet := false
		for b: Boat in boats.values():
			if b.charge < TARGET:
				wet = true
				puff(b.cargo.global_position,17,1.22,Color("#91e6ff"))
				b.cargo.hide()
		if wet:
			snd.play("splash_big",-5)

func _balance(pid: String, d: float) -> void:
	var b: Boat = boats[pid]
	var m: Man = men[pid]
	b.lean = lerpf(b.lean,stick(pid,d).x,1.0-exp(-9.0*d))
	var landing := smoothstep(0.54,0.7,age)
	var release := smoothstep(5.0,5.5,age)
	var torque := load_x*landing*(1.0-release) + b.lean
	if age >= 0.68 and age-d < 0.68:
		b.spin -= load_x*1.6
		m.squash(0.25)
	b.spin += (-clampf(torque,-1.2,1.2)*0.31 - b.turn)*67.0*d
	b.spin *= exp(-9.1*d)
	b.turn += b.spin*d
	b.deck.rotation.z = b.turn
	b.deck.position.y = 0.73+0.05*sin(clock*2.9+b.deck.position.x)-0.14*exp(-absf(age-0.73)*10.0)
	m.position = b.deck.to_global(Vector3(b.lean*1.55,0.21,0.63))
	m.rotation.z = b.turn*0.6-b.lean*0.12
	m.animate(d)
	var saved := b.charge >= TARGET
	var jump := 1.4*(1.0-pow(minf(1.0,age/0.68),2.0))
	var slide := signf(load_x) * release
	var bounce := sin(clampf((age-0.68)*9,0,PI))*0.17
	b.cargo.position = Vector3(load_x*1.41 + (0.0 if saved else slide*1.22),
		0.22+jump+bounce+(sin(PI*release)*0.68 if saved else -release*release*1.18), -0.48)
	b.cargo.rotation.z = sin(clock*6.0)*0.045 - (0.0 if saved else slide*2.4)
	b.cargo.scale = Vector3.ONE * (1.0 - smoothstep(5.36,5.92,age)*0.99 if saved else 1.0)
	if age > 0.85 and age < 5.0 and absf(b.turn) < TOL*0.31:
		var before := b.charge
		b.charge += d
		if not saved and b.charge >= TARGET:
			award(pid,3,b.deck.position + Vector3.UP*1.35)
			snd.play("chime2",-10,randf_range(0.95,1.12))
			m.squash(-0.22)
		elif before < 1.2 and b.charge >= 1.2:
			award(pid,1,b.deck.position + Vector3.UP*1.35)

func _gauges() -> void:
	if not going:
		return
	var ci := hud.paint
	var points := live()
	for pid in boats:
		var b: Boat = boats[pid]
		var o := b.nameplate + (ci.size-Vector2(1920,1080))*0.5
		var c := Room.color_of(pid)
		ci.draw_style_box(UI.box(Color(Hud.INK,0.87),23,0,false), Rect2(o-Vector2(142,41),Vector2(284,102)))
		ci.draw_circle(o+Vector2(-111,30),22,c,true,-1,true)
		UI.draw_emoji(ci,Room.p(pid).avatar,o+Vector2(-111,30),32)
		ci.draw_string(UI.font(),o+Vector2(-81,42),Room.name_of(pid),HORIZONTAL_ALIGNMENT_LEFT,150,32,UI.SNOW)
		ci.draw_string(UI.font(),o+Vector2(71,42),str(points[pid]),HORIZONTAL_ALIGNMENT_RIGHT,55,33,UI.HONEY)
		_meter(ci,o-Vector2(0,15),-b.turn/0.31,b.charge/TARGET)

func _meter(ci: Control, o: Vector2, error: float, charge: float) -> void:
	ci.draw_line(o+Vector2(-GAUGE,0),o+Vector2(GAUGE,0),UI.EMBER,18,true)
	var reach := GAUGE*TOL
	ci.draw_line(o-Vector2(reach,0),o+Vector2(reach,0),GREEN,22,true)
	var x := clampf(error,-1.0,1.0)*GAUGE
	ci.draw_circle(o+Vector2(x,0),15,Hud.INK,true,-1,true)
	ci.draw_circle(o+Vector2(x,0),11,UI.SNOW,true,-1,true)
	var start := o+Vector2(-GAUGE,19)
	ci.draw_line(start,start+Vector2(GAUGE*2,0),Color(UI.SNOW,0.23),7,true)
	ci.draw_line(start,start+Vector2(GAUGE*2*minf(1.0,charge),0),GREEN if charge >= 1.0 else UI.HONEY,7,true)

func row_text(pid: String) -> String:
	return Locale.t("%d von 7 gerettet") % boats[pid].saved

func honours() -> Array:
	return [["safe","🐄","Kapitän zur See",Locale.t("%s bringt %d Ladungen trocken ans Ufer."),1]]

func paint_step(h: Hud, ci: Control, i: int, t: float) -> void:
	var lean := smoothstep(0.45,1.7,t)
	ci.draw_set_transform(Vector2(420,346),-0.45*lean)
	ci.draw_style_box(UI.box(Hud.INK,26,0,false),Rect2(-99,-162,198,324))
	ci.draw_style_box(UI.box(Color("#39527c"),20,0,false),Rect2(-88,-151,176,302))
	UI.draw_emoji(ci,emoji,Vector2(-36*lean,0),100)
	var a := 0.22*(1.0-lean)
	var mid := Vector2(1000,440)
	ci.draw_set_transform(mid,a)
	ci.draw_style_box(UI.box(Color("#cd7b47"),19,0,false),Rect2(-270,0,540,41))
	UI.draw_emoji(ci,emoji,Vector2(141,-97),182)
	h.draw_man(ci,mid+Vector2(-146*lean,0).rotated(a),UI.EMBER,1.12,a)
	if i == 1:
		ci.draw_set_transform(Vector2(1000,536),0,Vector2.ONE*1.6)
		_meter(ci,Vector2.ZERO,a/0.31,smoothstep(1.3,3.6,t))
