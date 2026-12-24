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
	if mode == "menu" and not _stopping:
		return
	mode = "menu"
	_queue = _matching(MENU_WORDS)
	if _queue.is_empty():
		_queue = _race_tracks()
	_next()


func play_race(venue_id: String) -> void:
	if mode == venue_id and not _stopping:
		return
	mode = venue_id
	_queue = playlist_for(venue_id)
	_next()


func stop(fade: float = 1.5) -> void:
	_fade = maxf(fade, 0.02)
	_stopping = true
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


func _next() -> void:
	var s: AudioStream = null
	while s == null and not _queue.is_empty():
		var path: String = _queue.pop_front()
		s = SfxScript.load_stream(path)
		if s != null:
			_queue.append(path)
			current = path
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


func _process(dt: float) -> void:
	for i: int in 2:
		var goal: float = 1.0 if i == _active and not _stopping else 0.0
		_levels[i] = move_toward(_levels[i], goal, dt / _fade)
		_players[i].volume_db = TRIM_DB + linear_to_db(maxf(sin(_levels[i] * PI * 0.5), 0.0001))
		if goal == 0.0 and _levels[i] == 0.0 and _players[i].playing:
			_players[i].stop()
	if _stopping or current == "":
		return
	var p: AudioStreamPlayer = _players[_active]
	var length: float = p.stream.get_length()
	if not p.playing or (length > CROSSFADE * 3.0 and length - p.get_playback_position() < CROSSFADE):
		_next()
