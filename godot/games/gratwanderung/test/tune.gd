extends SceneTree
const Ride := preload("res://games/gratwanderung/ride.gd")
func _init() -> void:
	seed(1234)
	var courses := [Ride.Course.new(0), Ride.Course.new(1), Ride.Course.new(2)]
	for sk in [-1.0, 0.0, 0.2, 0.4, 0.6, 0.8, 1.0]:
		var r := []
		var tm := 0.0
		for i in 120:
			var g := Ride.new(courses[i % 3])
			g.events = Ride.weather(i % 6)
			g.begin()
			while g.state in [Ride.SPEED, Ride.RIDE]:
				var p: Vector2 = Vector2.ZERO if sk < 0.0 else g.pilot(1.0 / 60, sk)
				g.step(1.0 / 60, p.x, p.y)
				if g.state == Ride.RIDE: tm += 1.0/60
			r.append(g.s)
		r.sort()
		print("skill %4.1f: 10%% %3d  median %3d  90%% %3d  max %3d  sec %.1f" % [sk, r[12], r[60], r[108], r[119], tm / 120])
	quit()
