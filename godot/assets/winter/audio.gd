extends Node
## Sounds of the winter games. Loops are named beds whose volume and pitch follow the game.

const DIR := "res://assets/winter/audio/"
var _streams := {}
var _loops := {}
var _bell := 14.0


func _ready() -> void:
	bed("wind", -24.0)
	Sfx.music("music_ice")


func _process(delta: float) -> void:
	_bell -= delta
	if _bell < 0.0:           # the church, far across the lake
		_bell = randf_range(38.0, 70.0)
		play("bell", -26.0)


func _stream(n: String, looped := false) -> AudioStream:
	var key := n + ("*" if looped else "")
	if not _streams.has(key):
		var s := load(DIR + n + ".ogg") as AudioStreamOggVorbis
		if looped:
			s = s.duplicate()
			s.loop = true
		_streams[key] = s
	return _streams[key]


func play(n: String, db := 0.0, pitch := 1.0) -> void:
	if n == "win":
		Sfx.duck(3.0)
	var a := AudioStreamPlayer.new()
	a.bus = "Effects"
	a.stream = _stream(n)
	a.volume_db = db
	a.pitch_scale = pitch
	a.finished.connect(a.queue_free)
	add_child(a)
	a.play()


## Start or adjust a loop. Below -60 dB it pauses.
func bed(n: String, db: float, pitch := 1.0) -> void:
	if not _loops.has(n):
		var p := AudioStreamPlayer.new()
		p.stream = _stream(n, true)
		p.bus = "Effects"
		add_child(p)
		_loops[n] = p
	var a: AudioStreamPlayer = _loops[n]
	a.volume_db = db
	a.pitch_scale = maxf(pitch, 0.05)
	if db <= -60.0:
		a.stop()
	elif not a.playing:
		a.play(randf() * a.stream.get_length())
