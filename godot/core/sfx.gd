extends Node
## Sounds and music of the TV, and how loud they are.
##
## Sfx.play("pop"): plays res://assets/sfx/<name>.ogg; silent if missing.
## Shared names: pop, tick, join, submit, reveal, correct, wrong, whoosh, fanfare,
## count (soft countdown blip), drumroll (1.8 s swell before a reveal).
## Sfx.music("music_think") fades a playlist in and replaces the one playing;
## Sfx.stop_music() fades it out. A playlist goes on where it stopped, so short
## rounds do not start the same tune again and again. main.gd stops music
## whenever a game ends.
##
## Sfx.tempo(1.4) speeds the running music up.
##
## Volumes: set_level("music" | "fx", 0..10), kept in user://sound.cfg. Changed on
## the TV (scenes/sound_panel.gd) and on any phone (message `sound`).

signal levels_changed

const CAROLS := ["stille_nacht", "deck_the_halls", "tannenbaum", "jingle_bells", "kinderlein"]
const PLAYLISTS := {
	"music_lobby": CAROLS,
	"music_think": ["cozy_puzzle_2", "wintery_loop", "apple_cider", "cozy_puzzle_1"],
	"music_schoggi": ["jingle_bells", "deck_the_halls"],
	"music_ice": ["first_snow", "tannenbaum", "deck_the_halls", "stille_nacht", "kinderlein", "jingle_bells"],
}
const DEFAULTS := {"music": 5, "fx": 8}
const BUS := {"music": "Music", "fx": "Effects"}
const FILE := "user://sound.cfg"
## All tracks are mastered to -20 LUFS, effects peak well above that.
const MUSIC_DB := -4.0
const SILENT := -60.0

var levels := DEFAULTS.duplicate()
var _cache := {}
# Leave two voices for reveals and celebrations even when ten people cheer.
const MAX_VOICES := 12
var _voices: Array[AudioStreamPlayer] = []
var _music: AudioStreamPlayer
var _list := ""
var _spot := {}  # playlist -> {index, at}
var _duck: Tween
var _before_mute := 0
var _pace := 1.0
var _pacing: Tween


func _ready() -> void:
	for b in BUS.values():
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, b)
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Music"), AudioEffectAmplify.new())  # for ducking
	AudioServer.add_bus_effect(0, AudioEffectHardLimiter.new())
	var c := ConfigFile.new()
	if c.load(FILE) == OK:
		for k in levels:
			levels[k] = clampi(int(c.get_value("levels", k, levels[k])), 0, 10)
	_apply()


func set_level(kind: String, value: int) -> void:
	value = clampi(value, 0, 10)
	if not levels.has(kind) or levels[kind] == value:
		return
	levels[kind] = value
	_apply()
	var c := ConfigFile.new()
	for k in levels:
		c.set_value("levels", k, levels[k])
	c.save(FILE)
	levels_changed.emit()


func toggle_music() -> void:
	if levels.music > 0:
		_before_mute = levels.music
		set_level("music", 0)
	else:
		set_level("music", _before_mute if _before_mute > 0 else DEFAULTS.music)


func _apply() -> void:
	for k in levels:
		var bus := AudioServer.get_bus_index(BUS[k])
		AudioServer.set_bus_mute(bus, levels[k] == 0)
		AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(pow(levels[k] / 10.0, 2.0), 0.0001)))


func play(sound: String, volume_db := 0.0, pitch := 1.0) -> void:
	if levels.fx == 0:
		return
	var stream := _stream("res://assets/sfx/%s.ogg" % sound)
	if stream == null:
		return
	var important := sound in ["fanfare", "drumroll", "finale", "lead", "reveal", "count"]
	var limit := MAX_VOICES if important else MAX_VOICES - 2
	var voice: AudioStreamPlayer
	var copies := 0
	for i in mini(limit, _voices.size()):
		var candidate := _voices[i]
		if not candidate.playing:
			if voice == null:
				voice = candidate
		elif candidate.stream == stream:
			copies += 1
	if not important and copies >= 3:
		return
	if voice == null:
		if _voices.size() >= limit:
			if not important:
				return
			voice = _voices[0]
		else:
			voice = AudioStreamPlayer.new()
			voice.bus = "Effects"
			add_child(voice)
			_voices.append(voice)
	if sound in ["fanfare", "drumroll"]:
		duck(stream.get_length())
	voice.stream = stream
	voice.volume_db = volume_db - 3.0 * copies
	voice.pitch_scale = pitch
	voice.play()


## Music steps back for a big moment.
func duck(sec: float) -> void:
	var amp: AudioEffectAmplify = AudioServer.get_bus_effect(AudioServer.get_bus_index("Music"), 0)
	if _duck:
		_duck.kill()
	_duck = create_tween()
	_duck.tween_property(amp, "volume_db", -14.0, 0.15)
	_duck.tween_interval(sec)
	_duck.tween_property(amp, "volume_db", 0.0, 1.2)


func music(list: String) -> void:
	if list == _list:
		return
	stop_music()
	if not PLAYLISTS.has(list):
		return
	_list = list
	if not _spot.has(list):
		_spot[list] = {"index": 0, "at": 0.0}
	_start_track(1.6)


func stop_music(fade := 0.8) -> void:
	if _music == null:
		_list = ""
		return
	_pace = 1.0
	_spot[_list].at = _music.get_playback_position()
	_list = ""
	var old := _music
	_music = null
	old.finished.disconnect(_next_track)
	var t := old.create_tween()
	t.tween_property(old, "volume_db", SILENT, fade)
	t.tween_callback(old.queue_free)


## Plays the running music slower or faster, until it is stopped.
func tempo(k: float, sec := 0.7) -> void:
	_pace = k
	if _pacing:
		_pacing.kill()
	if _music:
		_pacing = _music.create_tween()
		_pacing.tween_property(_music, "pitch_scale", k, sec)


func _start_track(fade: float) -> void:
	var tracks: Array = PLAYLISTS[_list]
	var s: Dictionary = _spot[_list]
	var stream := _stream("res://assets/music/%s.ogg" % tracks[s.index])
	if stream == null:
		return
	_music = AudioStreamPlayer.new()
	_music.stream = stream
	_music.bus = "Music"
	_music.pitch_scale = _pace
	_music.volume_db = SILENT if fade > 0.0 else MUSIC_DB
	_music.finished.connect(_next_track)
	add_child(_music)
	_music.play(s.at)
	if fade > 0.0:
		_music.create_tween().tween_property(_music, "volume_db", MUSIC_DB, fade).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_EXPO)


func _next_track() -> void:
	_music.queue_free()
	_music = null
	_spot[_list] = {"index": (_spot[_list].index + 1) % PLAYLISTS[_list].size(), "at": 0.0}
	_start_track(0.0)


func _stream(path: String) -> AudioStream:
	if not _cache.has(path):
		_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _cache[path]
