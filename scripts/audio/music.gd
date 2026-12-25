extends Node
## Autoload "Music". Menu track, per-venue race playlist, crossfades. Save sets the Music bus volume
## from settings. Keeps playing while the tree is paused.

const SfxScript := preload("res://scripts/audio/sfx.gd")
const DIR := "res://assets/music"
const CROSSFADE := 2.5
const TRIM_DB := -5.0
## Extra track-name words per venue, best first. The rest of the race set follows for variety.
const PLAYLISTS := {
	"saltpan": ["snakes_snakes", "exhilarate"],
	"cutter": ["exhilarate", "two_atomic_heroes"],
	"pinehollow": ["punk_rock_holiday", "two_atomic_heroes"],
	"gullcoast": ["surf_shimmy", "punk_rock_holiday"],
	"ironside": ["metalmania", "snakes_snakes"],
}
const MENU_WORDS: Array[String] = ["menu", "title"]
const SPECIAL_WORDS: Array[String] = ["menu", "title", "result", "win", "lose", "sting", "jingle"]

var tracks: Array[String] = []
var current: String = ""
var mode: String = ""  # "", "menu", or a venue id
var _players: Array[AudioStreamPlayer] = []
var _levels: Array[float] = [0.0, 0.0]
var _active: int = 0
var _fade: float = CROSSFADE
var _stopping: bool = true
var _queue: Array[String] = []
var _wanted: String = ""     # the track to start as soon as it is in memory
var _reading: String = ""    # the track a background thread is reading now


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i: int in 2:
		var p := AudioStreamPlayer.new()
		p.bus = SfxScript.bus_or_master(&"Music")
		p.volume_db = -80.0
		add_child(p)
		_players.append(p)
	tracks = SfxScript.list_audio(DIR)


func play_menu() -> void:
	if mode == "menu" and (_wanted != "" or not _stopping):
		return
	mode = "menu"
	_queue = _matching(MENU_WORDS)
	if _queue.is_empty():
		_queue = _race_tracks()
	_next()


func play_race(venue_id: String) -> void:
	if mode == venue_id and (_wanted != "" or not _stopping):
		return
	mode = venue_id
	_queue = playlist_for(venue_id)
	_next()


func stop(fade: float = 1.5) -> void:
	_fade = maxf(fade, 0.02)
	_stopping = true
	_wanted = ""
	mode = ""
	current = ""


func playlist_for(venue_id: String) -> Array[String]:
	var words: Array[String] = [venue_id]
	for w: String in PLAYLISTS.get(venue_id, []):
		words.append(w)
	var own: Array[String] = _matching(words)
	var rest: Array[String] = []
	for t: String in _race_tracks():
		if not own.has(t):
			rest.append(t)
	rest.shuffle()
	own.append_array(rest)
	return own


func _matching(words: Array[String]) -> Array[String]:
	var out: Array[String] = []
	for w: String in words:
		for t: String in tracks:
			if t.get_file().contains(w) and not out.has(t):
				out.append(t)
	return out


func _race_tracks() -> Array[String]:
	var out: Array[String] = []
	for t: String in tracks:
		var special: bool = false
		for w: String in SPECIAL_WORDS:
			special = special or t.get_file().contains(w)
		if not special:
			out.append(t)
	return out


## Tracks are several megabytes, so a background thread reads them; what plays now goes on meanwhile.
func _next() -> void:
	if not _queue.is_empty():
		_wanted = _queue.pop_front()
		current = _wanted
		_read()
		return
	_wanted = ""
	_start(null)


func _read() -> void:
	if _reading != "" or _wanted == "":
		return
	if ResourceLoader.exists(_wanted) and ResourceLoader.load_threaded_request(_wanted, "AudioStream") == OK:
		_reading = _wanted
	else:
		_arrived(_wanted, SfxScript.load_stream(_wanted))


func _poll() -> void:
	if _reading == "" or ResourceLoader.load_threaded_get_status(_reading) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return
	var path: String = _reading
	_reading = ""
	var s: AudioStream = ResourceLoader.load_threaded_get(path) as AudioStream
	if path == _wanted:
		_arrived(path, s)
	else:                        # another track was asked for in the meantime
		_read()


func _arrived(path: String, s: AudioStream) -> void:
	_wanted = ""
	if s == null:
		_next()
		return
	_queue.append(path)
	_start(s)


func _start(s: AudioStream) -> void:
	_fade = CROSSFADE
	if s == null:
		push_warning("Music: no recordings in %s for '%s'; staying silent" % [DIR, mode])
		_stopping = true
		current = ""
		return
	_active = 1 - _active
	var p: AudioStreamPlayer = _players[_active]
	p.stream = s
	p.volume_db = -80.0
	_levels[_active] = 0.0
	p.play()
	_stopping = false


## Lets go of every recording, before the game closes.
func silence() -> void:
	stop(0.02)
	for p: AudioStreamPlayer in _players:
		p.stop()
		p.stream = null


func _process(dt: float) -> void:
	_poll()
	for i: int in 2:
		var goal: float = 1.0 if i == _active and not _stopping else 0.0
		_levels[i] = move_toward(_levels[i], goal, dt / _fade)
		_players[i].volume_db = TRIM_DB + linear_to_db(maxf(sin(_levels[i] * PI * 0.5), 0.0001))
		if goal == 0.0 and _levels[i] == 0.0 and _players[i].playing:
			_players[i].stop()
	if _stopping or current == "" or _wanted != "":
		return
	var p: AudioStreamPlayer = _players[_active]
	var length: float = p.stream.get_length()
	if not p.playing or (length > CROSSFADE * 3.0 and length - p.get_playback_position() < CROSSFADE):
		_next()
