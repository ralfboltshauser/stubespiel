extends SceneTree
## godot --headless --path godot -s ../tests/course.gd
const Ride := preload("res://games/gratwanderung/ride.gd")
const Course := Ride.Course


func _initialize() -> void:
	for attempt in Course.MAPS.size():
		var track := Course.new(attempt)
		var left := false
		var right := false
		for p in track.samples:
			if p.z < 0.1 or absf(p.x) + p.z >= 2.92 / 2:
				push_error("Ice outside lane on run %d" % attempt)
				quit(1)
				return
			left = left or p.x < -0.9
			right = right or p.x > 0.9
		if not (left and right):
			push_error("Need turns both ways")
			quit(1)
			return
		for rest in track.map.rests:
			# At the start of a wide patch, even a bad wobble should settle
			# with a level phone before we return to one skate.
			var g := Ride.new(track)
			g.state = Ride.RIDE
			g.a = 0.74
			g.s = rest.y
			g.v = 16
			g.t = 14
			while g.s < rest.z and g.state == Ride.RIDE:
				g.step(1.0 / 60, 0, 0)
			if absf(g.a) > 0.25 or track.profile(rest.w).w > 0.01:
				push_error("Failed to recover and return to one skate")
				quit(1)
				return
		# Someone who takes 300 ms to respond to the arrow should still be
		# able to recover. Release when it disappears, also after a late bend.
		for side in [-1, 1]:
			var ride := Ride.new(track)
			ride.state = Ride.RIDE
			ride.s = 112.0
			ride.v = 14
			ride.a = side * 0.22
			ride.w = side * 0.16
			ride.t = 8.0
			if ride.cue() != -side:
				push_error("Arrow must point back towards the centre")
				quit(1)
				return
			var cues := []
			for frame in 90:
				cues.append(ride.cue())
				ride.step(1.0 / 60, 0 if frame < 18 else cues[frame - 18] * 0.65, 0)
			if ride.state != Ride.RIDE or absf(ride.a) > 0.54:
				push_error("Delayed correction failed on run %d, side %d, lean %.2f" % [attempt, side, ride.a])
				quit(1)
				return
			ride.a = side * 0.12
			ride.w = -side * 0.4
			if ride.cue() != 0:
				push_error("No second correction while returning to centre")
				quit(1)
				return
		var finish := Ride.new(track)
		finish.state = Ride.RIDE
		finish.s = Course.GOAL - 0.01
		finish.v = 18
		finish.step(1.0 / 30, 0, 0)
		if finish.s != Course.GOAL or finish.state != Ride.DONE:
			push_error("Finish distance must be exact")
			quit(1)
			return
	print("OK three courses, delayed corrections, recovery stretches and finish")
	quit()
