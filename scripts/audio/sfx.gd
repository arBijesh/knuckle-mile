extends Node
## Autoload "Sfx". One-shot sounds, attached loops, siren, whooshes, venue ambience.
## Every sound is a recorded file under assets/audio/<folder>/. "punch_01.wav" and "punch_02.wav" are
## variants of the id "punch". A missing recording warns once and stays silent.

const ROOT := "res://assets/audio/"
const SPEED_OF_SOUND := 343.0
const EXTENSIONS: Array[String] = ["wav", "ogg", "mp3"]
const FOLDER_BUS := {
	"vehicle": &"SFX", "combat": &"SFX", "ambience": &"Ambience", "voice": &"Voice", "ui": &"UI",
}
const POOL_2D := 14
const POOL_3D := 24
const POOL_UI := 4
const HEARING := 260.0

## Ids that other scripts use -> recorded groups to try, best first.
const ALIASES := {
	"siren": ["police_siren_wail_loop"],
	"siren_yelp": ["police_siren_yelp_loop"],
	"gear_shift": ["gear_shift_clunk"],
	"skid": ["tyre_screech"],
	"slide": ["bike_slide", "body_slide"],
	"crash": ["crash_metal"],
	"metal_debris": ["debris_metal", "debris"],
	"pipe": ["metal_hit"],
	"chain": ["chain_whip", "chain_rattle"],
	"whoosh": ["swing", "whoosh_swing", "swish"],
	"whoosh_pass": ["whoosh", "swing", "whoosh_swing", "swish"],
	"countdown": ["countdown_beep"],
	"go": ["countdown_go"],
	"finish": ["finish_bell", "race_finish", "finish_line", "crowd_cheer", "cheer"],
	"ui_move": ["hover"],
	"ui_select": ["click"],
	"ui_confirm": ["confirm"],
	"ui_prize": ["coins"],
	"ui_back": ["click"],
	"ui_cash": ["cash_register", "coin", "coins"],
	"ui_error": ["error", "deny", "denied", "click"],
}
## Seconds into each pass-by recording at which the vehicle is closest.
const PASS_PEAK := {
	"car_pass_1": 3.05, "car_pass_2": 3.75, "car_pass_3_accel": 4.3, "truck_pass_1": 4.7, "truck_pass_2": 4.95,
}
## Seconds of near silence to skip at the start of a recording.
const SKIP := {"gear_shift_clunk": 0.15}
## Extra sounds that go with an id. "min_db": only when the call itself is at least this loud.
const WITH := {
	"finish": {"id": "crowd_cheer_02", "db": -6.0, "min_db": -80.0},
	"crash": {"id": "glass_break", "db": -12.0, "min_db": -2.0},
}
const PASS_LEAD := 0.7
## Per-id tuning: db (trim), var (pitch variation, +/-), max (simultaneous voices), gap (s between starts).
const TUNING := {
	"countdown": {"var": 0.0}, "countdown_beep": {"var": 0.0, "db": -10.0}, "countdown_go": {"var": 0.0, "db": -4.0},
	"car_horn": {"db": -6.0, "var": 0.03, "max": 2}, "truck_horn": {"db": -4.0, "var": 0.03, "max": 2},
	"tyre_screech": {"db": -5.0, "max": 3}, "gravel_skid": {"db": -6.0, "max": 2, "gap": 0.2},
	"crash_metal": {"max": 3, "gap": 0.1}, "metal_hit": {"max": 4, "var": 0.08},
	"grunt": {"db": -6.0, "max": 2, "gap": 0.25, "var": 0.03},
	"grunt_male": {"db": -4.0, "max": 2, "gap": 0.25, "var": 0.03},
	"grunt_female": {"db": -6.0, "max": 2, "gap": 0.25, "var": 0.03},
	"whoosh_pass": {"var": 0.1, "max": 3, "gap": 0.08}, "car_pass": {"max": 3, "gap": 0.2}, "truck_pass": {"max": 2, "gap": 0.3},
	"police_siren_wail_loop": {"db": -2.0}, "police_siren_yelp_loop": {"db": -2.0},
	"amb_city_loop": {"db": -4.0}, "amb_coast_waves_loop": {"db": -13.0}, "amb_desert_wind_loop": {"db": -14.0},
	"amb_forest_birds_loop": {"db": -15.0}, "amb_night_crickets_loop": {"db": -24.0}, "amb_rain_loop": {"db": -7.0},
	"bike_slide": {"db": -4.0, "max": 3, "gap": 0.2}, "metal_debris": {"max": 3, "gap": 0.08},
	"whoosh": {"db": -2.0, "var": 0.08}, "finish_bell": {"var": 0.0},
	"body_fall": {"gap": 0.0},   # a knockout plays the blow and the fall in the same step
	"ui_move": {"db": -8.0}, "ui_back": {"db": -4.0},
}
## The dip starts below the floor of -8 dB, so it holds about 0.12 s and is gone after 0.5 s.
const DUCK_DB := -10.5
const DUCK_BACK := 21.0
const DEFAULT_TUNING := {"db": 0.0, "var": 0.05, "max": 4, "gap": 0.04}
## Venue -> ambience recordings played together. Levels are in TUNING.
const VENUE_AMBIENCE := {
	"saltpan": ["amb_desert_wind_loop"],
	"cutter": ["amb_desert_wind_loop"],
	"pinehollow": ["amb_forest_birds_loop"],
	"gullcoast": ["amb_coast_waves_loop"],
	"ironside": ["amb_city_loop", "amb_night_crickets_loop"],
}


class Voice:
	var player: Node  # AudioStreamPlayer or AudioStreamPlayer3D
	var id: String = ""
	var started: float = -1.0


## Seam-proof looping for recordings that were not cut as loops: two players overlap.
class OverlapLoop extends Node:
	var stream: AudioStream
	var target_db: float = 0.0
	var overlap: float = 3.0
	var level: float = 0.0
	var _goal: float = 1.0
	var _rate: float = 0.5
	var _players: Array[AudioStreamPlayer] = []
	var _age: Array[float] = [0.0, 0.0]
	var _active: int = 0

	func start(s: AudioStream, bus: StringName, db: float, fade: float) -> void:
		stream = s
		target_db = db
		overlap = clampf(s.get_length() * 0.25, 0.05, 3.0)
		_rate = 1.0 / maxf(fade, 0.01)
		for i: int in 2:
			var p := AudioStreamPlayer.new()
			p.stream = s
			p.bus = bus
			p.volume_db = -80.0
			add_child(p)
			_players.append(p)
		_players[0].play()
		_age = [overlap, overlap]  # the first pass is faded in by `level` only

	func fade_out(fade: float) -> void:
		_goal = 0.0
		_rate = 1.0 / maxf(fade, 0.01)

	func _process(dt: float) -> void:
		level = move_toward(level, _goal, _rate * dt)
		if _goal == 0.0 and level <= 0.0:
			queue_free()
			return
		var cur: AudioStreamPlayer = _players[_active]
		if not cur.playing or stream.get_length() - cur.get_playback_position() <= overlap + dt:
			_active = 1 - _active
			_age[_active] = 0.0
			_players[_active].play()
		_age[_active] += dt
		var t: float = clampf(_age[_active] / overlap, 0.0, 1.0)
		for i: int in 2:
			var g: float = sin(t * PI * 0.5) if i == _active else cos(t * PI * 0.5)
			_players[i].volume_db = target_db + linear_to_db(maxf(g * level, 0.0001))


## Radial Doppler between a node and the current camera, from smoothed positions.
class Doppler:
	var ratio: float = 1.0
	var _dist: float = -1.0
	var _radial: float = 0.0

	func update(node: Node3D, dt: float) -> float:
		if dt <= 0.0 or not node.is_inside_tree():
			return ratio
		var cam: Camera3D = node.get_viewport().get_camera_3d()
		if cam == null:
			return 1.0
		var d: float = cam.global_position.distance_to(node.global_position)
		if _dist < 0.0:
			_dist = d
			return ratio
		var v: float = (d - _dist) / dt  # + moving apart
		_dist = d
		if absf(v) > 250.0:  # respawn or camera cut, not motion
			return ratio
		_radial = lerpf(_radial, v, 1.0 - exp(-dt / 0.08))
		ratio = clampf(SPEED_OF_SOUND / (SPEED_OF_SOUND + clampf(_radial, -120.0, 120.0)), 0.7, 1.5)
		return ratio


## Looping 3D sound with its own Doppler, so cameras need no doppler_tracking setup.
class Emitter extends AudioStreamPlayer3D:
	var base_pitch: float = 1.0
	var base_db: float = 0.0
	var _dop := Doppler.new()
	var _level: float = 0.0
	var _goal: float = 1.0
	var _kill: bool = false

	func _process(dt: float) -> void:
		_level = move_toward(_level, _goal, dt * 3.0)
		volume_db = base_db + linear_to_db(maxf(_level, 0.0001))
		pitch_scale = clampf(base_pitch * _dop.update(self, dt), 0.25, 4.0)
		if _goal == 0.0 and _level == 0.0:
			if _kill:
				queue_free()
			elif playing:
				stop()

	func set_on(on: bool) -> void:
		_goal = 1.0 if on else 0.0
		if on and not playing and stream != null:
			play()

	func release() -> void:
		set_on(false)
		_kill = true


var groups: Dictionary = {}        # id -> Array of paths
var group_folder: Dictionary = {}  # id -> folder name
var _files: Dictionary = {}        # file name without extension -> path
var _resolved: Dictionary = {}
var _last_variant: Dictionary = {}
var _last_start: Dictionary = {}
var _warned: Dictionary = {}
var _v2: Array[Voice] = []
var _v3: Array[Voice] = []
var _vui: Array[Voice] = []
var _warm: Array[String] = []
var _ambience: Array[OverlapLoop] = []
var _venue: String = ""
var _world: Node
var _clock: float = 0.0
var _duck: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_world = Node.new()  # everything in the world goes quiet while the tree is paused
	_world.name = "World"
	_world.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_world)
	for i: int in POOL_2D:
		_v2.append(_make_voice(AudioStreamPlayer.new(), _world))
	for i: int in POOL_3D:
		var p := AudioStreamPlayer3D.new()
		p.unit_size = 9.0
		p.max_distance = HEARING
		p.panning_strength = 0.8
		p.attenuation_filter_cutoff_hz = 9000.0
		_v3.append(_make_voice(p, _world))
	for i: int in POOL_UI:
		_vui.append(_make_voice(AudioStreamPlayer.new(), self))
	rescan()
	for id: String in groups:
		if group_folder[id] in ["combat", "ui", "voice"]:
			for path: String in groups[id]:
				_warm.append(path)
	_connect_settings.call_deferred()


func _process(dt: float) -> void:
	_clock += dt
	_tick_duck(dt)
	_check_traffic()
	if not _warm.is_empty():  # one file a frame, so the first punch does not hitch
		var path: String = _warm.pop_back()
		_cache[path] = load_stream(path)


## Stops every sound at once, before the game closes: a recording that still plays then is reported as leaked.
func silence() -> void:
	for l: Node in get_children() + _world.get_children():
		if l is OverlapLoop or l is Emitter:
			l.free()
	_near.clear()
	_ambience.clear()
	for pool: Array[Voice] in [_v2, _v3, _vui]:
		for v: Voice in pool:
			v.player.call("stop")
			v.player.set("stream", null)


func _exit_tree() -> void:
	for e: Emitter in _near:
		if is_instance_valid(e):
			e.stop()
			e.stream = null


func _make_voice(player: Node, parent: Node) -> Voice:
	var v := Voice.new()
	v.player = player
	parent.add_child(player)
	return v


# --- one-shots ---------------------------------------------------------------

var _traffic: Node
var _player: Node3D
## Vehicles whose engine differs from their size: which of the three loops below, and its pitch. The old taxi and the mini
## truck run on small diesels, so they borrow the truck's recording, faster.
const ENGINES := {"auto_passenger": [2, 1.0], "hatch_small": [0, 1.12], "saloon": [0, 0.88], "taxi": [1, 1.25], "truck_mini": [1, 1.5]}
var _near: Array[Emitter] = []     # one loop for cars, one for heavy vehicles, one for three-wheelers
var _near_v: Array[Object] = []
var _passed: Dictionary = {}  # vehicle -> time of its last pass-by
var _cache: Dictionary = {}  # path -> AudioStream, kept so it is loaded once


## Plays a random variant. Give a world position for 3D, leave it out for flat sound.
func play(id: String, pos: Vector3 = Vector3.INF, volume_db: float = 0.0, pitch: float = 1.0, from: float = 0.0) -> Node:
	var key: String = resolve(id)
	if key == "":
		return null
	var tune: Dictionary = tuning(id, key)
	if _clock - float(_last_start.get(key, -10.0)) < float(tune["gap"]):
		return null
	var is_ui: bool = group_folder[key] == "ui"
	var spatial: bool = pos.is_finite() and not is_ui
	if spatial and _too_far(pos):
		return null
	var path: String = _pick(key)
	var file: String = path.get_file().get_basename()
	if PASS_PEAK.has(file):  # already has Doppler in the recording; none is added
		from = maxf(float(PASS_PEAK[file]) - PASS_LEAD * pitch, 0.0)
	elif SKIP.has(file):
		from = SKIP[file]
	if not _cache.has(path):
		_cache[path] = load_stream(path)
	var stream: AudioStream = _cache[path]
	if stream == null:
		return null
	var pool: Array[Voice] = _vui if is_ui else (_v3 if spatial else _v2)
	var v: Voice = _claim(pool, key, int(tune["max"]))
	v.id = key
	v.started = _clock
	_last_start[key] = _clock
	var spread: float = 0.0 if is_ui else float(tune["var"])
	v.player.set("stream", stream)
	v.player.set("bus", bus_or_master(FOLDER_BUS[group_folder[key]]))
	v.player.set("volume_db", volume_db + float(tune["db"]))
	v.player.set("pitch_scale", clampf(pitch * (1.0 + randf_range(-spread, spread)), 0.1, 4.0))
	if spatial:
		(v.player as AudioStreamPlayer3D).global_position = pos
	v.player.call("play", from)
	if WITH.has(id) and volume_db >= float(WITH[id]["min_db"]):
		play(WITH[id]["id"], pos, volume_db + float(WITH[id]["db"]))
	return v.player



## A blow that lands. mine: the player gave or took it.
func blow(kind: String, pos: Vector3, mine: bool) -> void:
	var at: Vector3 = Vector3.INF if mine else pos   # his own blows stay with him, not on the road behind
	var up: float = 5.0 if mine else 2.0
	var id: String = {"pipe": "metal_hit", "chain": "chain"}.get(kind, kind)
	play(id, at, up)
	if kind == "kick":
		play("body_fall", at, up + 3.0, 1.25)        # the boot in the ribs
		play("punch", at, up - 2.0, 0.75)            # slap of leather
	else:
		play("body_fall", at, up, 1.45)
	if mine:
		_duck = DUCK_DB


## Own engine dips for a moment so the blow is heard.
func _tick_duck(dt: float) -> void:
	if _duck >= 0.0:
		return
	_duck = minf(0.0, _duck + dt * DUCK_BACK)
	var bus: int = AudioServer.get_bus_index(&"EnginePlayer")
	if bus >= 0:
		AudioServer.set_bus_volume_db(bus, maxf(_duck, -8.0))


## Tyres and suspension coming down. strength 0..1.
func land(pos: Vector3, strength: float) -> void:
	var db: float = linear_to_db(clampf(strength, 0.15, 1.0))
	play("body_fall", pos, db + 2.0, 0.7)            # weight on the springs
	if strength > 0.35:
		play("skid", pos, db - 12.0, 1.2)            # tyres chirp



## Air rush of something passing close. closing_speed is the speed difference in m/s.
func whoosh(pos: Vector3, closing_speed: float, volume_db: float = 0.0) -> void:
	var v01: float = clampf(absf(closing_speed) / 70.0, 0.0, 1.0)
	if v01 > 0.2:
		play("whoosh_pass", pos, volume_db + lerpf(-12.0, 0.0, v01), lerpf(0.85, 1.25, v01))


## Pain grunt in a voice that fits the rider, each with a steady pitch of their own.
func grunt(rider: Node3D, volume_db: float = -3.0) -> void:
	var who: Dictionary = Rival.person(str(rider.get("rider_name")))
	play("grunt_" + str(who.get("grunt", who["body"])), rider.global_position, volume_db, float(who["voice"]))


## Plays a recorded pass-by each time a vehicle is about to go past the player. Call once per race.
func watch_traffic(traffic: Node, player: Node3D) -> void:
	_traffic = traffic
	_player = player
	_passed.clear()
	for e: Emitter in _near:
		if is_instance_valid(e):
			e.queue_free()
	_near.clear()
	_near_v.clear()
	for id: String in ["engine_car_2_low_loop", "truck_idle_loop", "engine_cruiser_1_idle_loop"]:     # the last one fast: a small single
		var e: Emitter = attach_loop(id, _world, [-11.0, -7.0, -12.0][_near.size()], 5.0)
		if e != null:
			e.max_distance = 60.0
			e.set_on(false)
			_near.append(e)
			_near_v.append(null)


## The engine of the nearest car, of the nearest truck or bus and of the nearest three-wheeler, also when it rides along or waits.
func _hum(best: Array[Object]) -> void:
	for i: int in _near.size():
		var e: Emitter = _near[i]
		if _near_v[i] != best[i]:
			e.set_on(false)              # fades out where it was, then moves to the next one
			if not e.playing or e._level <= 0.0:
				_near_v[i] = best[i]
				e._dop._dist = -1.0
		elif best[i] != null and best[i].get("node") != null:
			var speed: float = best[i].get("speed")
			e.global_position = (best[i].get("node") as Node3D).global_position + Vector3.UP * 0.8
			e.base_pitch = ([0.8, 0.8, 1.0][i] + speed / [60.0, 40.0, 13.0][i]) * float(ENGINES.get(str(best[i].get("kind")), [i, 1.0])[1])
			e.set_on(true)


func _check_traffic() -> void:
	if not is_instance_valid(_traffic) or not is_instance_valid(_player):
		for e: Emitter in _near:
			e.set_on(false)
		return
	if get_tree().paused:
		return
	var s: float = float(_player.get("s"))
	var speed: float = float(_player.get("speed"))
	var best: Array[Object] = [null, null, null]
	var least: Array[float] = [35.0, 35.0, 35.0]
	for v: Object in _traffic.get("vehicles"):
		var gap: float = float(v.get("s")) - s
		var auto: bool = str(v.get("kind")).begins_with("auto")
		var own: Array = ENGINES.get(str(v.get("kind")), [1 if float(v.get("mass_kg")) > 6000.0 else 0, 1.0])
		var big: int = own[0]
		if absf(gap) < least[big] and v.get("node") != null:
			least[big] = absf(gap)
			best[big] = v
		if absf(gap) > 90.0:
			continue
		var vehicle_v: float = float(v.call("vel"))
		var closing: float = speed - vehicle_v  # + when the player gains on it
		if absf(closing) < 9.0:
			continue
		var eta: float = gap / closing
		if eta <= 0.0 or eta > PASS_LEAD or _clock - float(_passed.get(v, -10.0)) < 4.0:
			continue
		_passed[v] = _clock
		var track: Object = _player.get("track")
		var meet: Vector3 = (track.call("sample", s + speed * eta) as Transform3D) * Vector3(float(v.get("x")), 1.0, 0.0)
		var id: String = "truck_pass" if float(v.get("mass_kg")) > 6000.0 else "car_pass"
		var v01: float = clampf(absf(closing) / 80.0, 0.0, 1.0)
		play(id, meet, lerpf(-10.0, 2.0, v01) - (3.0 if auto else 0.0), lerpf(0.9, 1.2, v01) * (1.2 if auto else lerpf(1.0, float(own[1]), 0.4)))
	_hum(best)


func has_sound(id: String) -> bool:
	return resolve(id, false) != ""


func ids() -> Array:
	var out: Array = groups.keys()
	out.sort()
	return out


func active_voices() -> int:
	var n: int = 0
	for pool: Array[Voice] in [_v2, _v3, _vui]:
		for v: Voice in pool:
			n += 1 if v.player.get("playing") else 0
	return n


func _too_far(pos: Vector3) -> bool:
	var cam: Camera3D = get_viewport().get_camera_3d()
	return cam != null and cam.global_position.distance_to(pos) > HEARING


## Free voice first; at the per-id limit reuse that id's oldest; otherwise steal the oldest of all.
func _claim(pool: Array[Voice], id: String, limit: int) -> Voice:
	var free_voice: Voice = null
	var oldest: Voice = pool[0]
	var oldest_same: Voice = null
	var same: int = 0
	for v: Voice in pool:
		if not v.player.get("playing"):
			if free_voice == null:
				free_voice = v
			continue
		if v.started < oldest.started:
			oldest = v
		if v.id == id:
			same += 1
			if oldest_same == null or v.started < oldest_same.started:
				oldest_same = v
	if same >= limit:
		return oldest_same
	return free_voice if free_voice != null else oldest


func _pick(key: String) -> String:
	var files: Array = groups[key]
	var i: int = randi() % files.size()
	if files.size() > 1 and i == int(_last_variant.get(key, -1)):
		i = (i + 1 + randi() % (files.size() - 1)) % files.size()
	_last_variant[key] = i
	return files[i]


func tuning(id: String, key: String) -> Dictionary:
	var t: Dictionary = DEFAULT_TUNING.duplicate()
	t.merge(TUNING.get(key, {}), true)
	if id != key:
		t.merge(TUNING.get(id, {}), true)
	return t


# --- catalogue ---------------------------------------------------------------

func rescan() -> void:
	groups.clear()
	group_folder.clear()
	_resolved.clear()
	for folder: String in FOLDER_BUS:
		for path: String in list_audio(ROOT + folder):
			var id: String = group_of(path)
			if not groups.has(id):
				groups[id] = []
				group_folder[id] = folder
			groups[id].append(path)
			_files[path.get_file().get_basename()] = path


## Exact group, then alias, then every non-loop group starting with "<id>_" pooled together.
func resolve(id: String, warn: bool = true) -> String:
	if _resolved.has(id):
		return _resolved[id]
	var found: String = id if groups.has(id) else ""
	if found == "":
		for alt: String in ALIASES.get(id, []):
			if groups.has(alt):
				found = alt
				break
	if found == "" and _files.has(id):  # one exact recording, such as "crowd_cheer_02"
		groups[id] = [_files[id]]
		group_folder[id] = (_files[id] as String).get_base_dir().get_file()
		found = id
	if found == "":
		var pooled: Array = []
		var folder: String = ""
		for g: String in groups.keys():
			if g.begins_with(id + "_") and not g.contains("loop") and folder in ["", group_folder[g]]:
				folder = group_folder[g]
				pooled.append_array(groups[g])
		if not pooled.is_empty():
			groups[id] = pooled
			group_folder[id] = folder
			found = id
	if found != "":
		_resolved[id] = found
	elif warn and not _warned.has(id):
		_warned[id] = true
		push_warning("Sfx: no recording for '%s'; staying silent" % id)
	return found


## "punch_01" -> punch, "car_horn_2_double" -> car_horn. Loops keep their whole name.
static func group_of(path: String) -> String:
	var base: String = path.get_file().get_basename()
	if base.contains("_loop"):
		return base
	var parts: PackedStringArray = base.split("_")
	for i: int in range(1, parts.size()):
		if parts[i].is_valid_int():
			return "_".join(parts.slice(0, i))
	return base


## Lists audio in a folder, in the editor and in an exported pack (where only *.import remains).
static func list_audio(dir: String) -> Array[String]:
	var out: Array[String] = []
	if not DirAccess.dir_exists_absolute(dir):
		return out
	for f: String in DirAccess.get_files_at(dir):
		var path: String = dir.path_join(f.trim_suffix(".import").trim_suffix(".remap"))
		if path.contains(".part."):  # still being written
			continue
		if path.get_extension().to_lower() in EXTENSIONS and not out.has(path):
			out.append(path)
	out.sort()
	return out


## Imported resource if there is one, else the raw file, else null with a warning.
static func load_stream(path: String) -> AudioStream:
	if ResourceLoader.exists(path):
		var res: AudioStream = load(path) as AudioStream
		if res != null:
			return res
	if FileAccess.file_exists(path):
		match path.get_extension().to_lower():
			"wav":
				return AudioStreamWAV.load_from_file(path)
			"ogg":
				return AudioStreamOggVorbis.load_from_file(path)
			"mp3":
				return AudioStreamMP3.load_from_file(path)
	push_warning("Audio file missing or unreadable: " + path)
	return null


static func as_loop(stream: AudioStream) -> AudioStream:
	if stream == null:
		return null
	var s: AudioStream = stream.duplicate() as AudioStream
	if s is AudioStreamWAV:
		var w: AudioStreamWAV = s
		var frames: int = int(round(w.get_length() * w.mix_rate))
		if w.format == AudioStreamWAV.FORMAT_QOA or w.format == AudioStreamWAV.FORMAT_IMA_ADPCM:
			_decode(w, frames)
		# The mixer interpolates a few frames past loop_end, which ticks on every lap unless those
		# frames are the start of the loop again. So wrap some round and loop inside them.
		var guard: int = mini(16, frames / 4)
		var frame_size: int = (2 if w.stereo else 1) * (2 if w.format == AudioStreamWAV.FORMAT_16_BITS else 1)
		var bytes: PackedByteArray = w.data.slice(0, frames * frame_size)
		bytes.append_array(bytes.slice(0, guard * 2 * frame_size))
		w.data = bytes
		w.loop_begin = guard
		w.loop_end = frames + guard
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	else:
		s.set("loop", true)
	return s


## Turns a compressed WAV (Godot's import default) into plain 16-bit data at its own sample rate.
## The mixer delivers 2 frames late and stops a few short, so the last frames (0.14 ms) are drawn as a
## smooth curve into the loop's first frame.
static func _decode(w: AudioStreamWAV, frames: int) -> void:
	const DELAY := 2
	var playback: AudioStreamPlayback = w.instantiate_playback()
	playback.start()
	var mixed: PackedVector2Array = playback.mix_audio(AudioServer.get_mix_rate() / w.mix_rate, frames)
	playback.stop()
	var got: PackedVector2Array = mixed.slice(DELAY, mini(mixed.size(), frames - 4))
	var missing: int = frames - got.size()
	if missing > 0 and got.size() > 8:
		var a: Vector2 = got[got.size() - 1]
		var a_slope: Vector2 = a - got[got.size() - 2]
		var b: Vector2 = got[0]
		var b_slope: Vector2 = got[1] - b
		var span: float = float(missing + 1)
		for i: int in missing:
			var u: float = float(i + 1) / span
			got.append(a * (2.0 * u * u * u - 3.0 * u * u + 1.0) + a_slope * span * (u * u * u - 2.0 * u * u + u)
				+ b * (3.0 * u * u - 2.0 * u * u * u) + b_slope * span * (u * u * u - u * u))
	var bytes := PackedByteArray()
	bytes.resize(got.size() * (4 if w.stereo else 2))
	for i: int in got.size():
		if w.stereo:
			bytes.encode_s16(i * 4, clampi(roundi(got[i].x * 32767.0), -32768, 32767))
			bytes.encode_s16(i * 4 + 2, clampi(roundi(got[i].y * 32767.0), -32768, 32767))
		else:
			bytes.encode_s16(i * 2, clampi(roundi(got[i].x * 32767.0), -32768, 32767))
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.data = bytes


static func bus_or_master(bus_name: StringName) -> StringName:
	return bus_name if AudioServer.get_bus_index(bus_name) >= 0 else &"Master"


# --- loops in the world --------------------------------------------------------

## Attaches a looping 3D sound to a node. Returns null when there is no recording.
func attach_loop(id: String, parent: Node, volume_db: float = 0.0, unit_size: float = 9.0) -> Emitter:
	var key: String = resolve(id)
	if key == "" or parent == null:
		return null
	var s: AudioStream = as_loop(load_stream(_pick(key)))
	if s == null:
		return null
	var e := Emitter.new()
	e.stream = s
	e.bus = bus_or_master(FOLDER_BUS[group_folder[key]])
	e.base_db = volume_db + float(tuning(id, key)["db"])
	e.volume_db = -80.0
	e.unit_size = unit_size
	e.max_distance = 400.0
	e.attenuation_filter_cutoff_hz = 9000.0
	parent.add_child(e)
	if e.is_inside_tree():
		e.play(randf() * s.get_length() * 0.9)
	else:
		e.autoplay = true
	return e


## Police siren with Doppler. Use set_on(bool) on the result, or release() to fade and free it.
func attach_siren(parent: Node3D, volume_db: float = 0.0) -> Emitter:
	var e: Emitter = attach_loop("siren", parent, volume_db, 16.0)
	if e != null:
		play("radio_squelch", Vector3.INF, -8.0)
	return e


# --- ambience --------------------------------------------------------------

func play_ambience(venue_id: String, fade: float = 2.0) -> void:
	if venue_id == _venue:
		return
	stop_ambience(fade)
	_venue = venue_id
	for id: String in VENUE_AMBIENCE.get(venue_id, []):
		add_ambience(id, fade)
	if _ambience.is_empty() and not _warned.has("ambience " + venue_id):
		_warned["ambience " + venue_id] = true
		push_warning("Sfx: no ambience recording for venue '%s'" % venue_id)


## Layers one more recording over the venue, for example "amb_rain_loop" in wet weather.
func add_ambience(id: String, fade: float = 2.0) -> void:
	var key: String = resolve(id)
	var s: AudioStream = load_stream(_pick(key)) if key != "" else null
	if s == null:
		return
	var l := OverlapLoop.new()
	_world.add_child(l)
	l.start(s, bus_or_master(&"Ambience"), float(tuning(id, key)["db"]), fade)
	_ambience.append(l)


func stop_ambience(fade: float = 1.5) -> void:
	_venue = ""
	for l: OverlapLoop in _ambience:
		if is_instance_valid(l):
			l.fade_out(fade)
	_ambience.clear()


# --- settings ----------------------------------------------------------------

## Save owns the Master, SFX, Engine and Music volumes. The other buses follow the "sfx" setting here.
func _connect_settings() -> void:
	var save: Node = get_node_or_null("/root/Save")
	if save == null:
		return
	if save.has_signal("settings_changed"):
		save.connect("settings_changed", apply_settings)
	if save.get("settings") is Dictionary:
		apply_settings(save.get("settings"))


func apply_settings(settings: Dictionary) -> void:
	var level: float = clampf(float(settings.get("sfx", 1.0)), 0.0, 1.0)
	for b: StringName in [&"Voice", &"Ambience", &"UI"]:
		var i: int = AudioServer.get_bus_index(b)
		if i >= 0:
			AudioServer.set_bus_volume_db(i, linear_to_db(maxf(level, 0.0001)))
