class_name EngineAudio
extends Node3D
## Motorcycle engine from recorded steady-RPM loops. Add as a child of a bike and call setup().
## It then reads the bike every frame; drive() can feed it by hand instead (tests, garage revving).
## Player: crossfaded loops plus wind, road, skid and off-road layers and post whooshes.
## Rivals: positional with Doppler. The nearest 3 crossfade their loops, 2 more use one loop.

const SfxScript := preload("res://scripts/audio/sfx.gd")
const MAP_PATH := "res://assets/audio/vehicle/engine_map.json"
const FULL_RIVALS := 3
const MAX_RIVALS := 5
const RIVAL_RANGE := 140.0
const RPM_SMOOTH := 0.05
const SHIFT_TIME := 0.12
const BLEND_WIDTH := 0.6  # share of the gap between two loops over which they crossfade
const LAYER_IDS := {
	"wind": ["wind_rush_loop", "wind_loop", "wind"],
	"buffet": ["wind_buffet_loop"],
	"road": ["tyre_road_loop", "tire_road_loop", "road_loop", "tyre_roll"],
	"skid": ["tyre_skid_loop", "skid_loop", "tyre_skid", "tire_skid", "skid"],
	"offroad": ["tyre_gravel_loop", "gravel_loop", "offroad_loop", "gravel", "dirt"],
}

class Loop:
	var player: Node  # AudioStreamPlayer or AudioStreamPlayer3D
	var rpm: float = 1000.0
	var gain_db: float = 0.0
	var idle_for: float = 0.0

static var _map: Dictionary = {}
static var _map_loaded: bool = false
static var _streams: Dictionary = {}  # path -> looped AudioStream, shared by all bikes
static var _rivals: Array[EngineAudio] = []
static var _warned_layers: Dictionary = {}
static var _rank_frame: int = -1

var bike: Node
var engine_type: String = "twin"
var detailed: bool = true
var volume_db: float = 0.0
var pitch_trim: float = 1.0
## Optional overrides: set to 0..1 to force, leave at -1 to derive from the bike.
var skid_override: float = -1.0
var offroad_override: float = -1.0
var rpm: float = 1000.0

var _rpm_idle: float = 1000.0
var _rpm_max: float = 9000.0
var _loops: Array[Loop] = []
var _single: int = 0
var _layers: Dictionary = {}  # name -> AudioStreamPlayer
var _layer_level: Dictionary = {}
var _layer_trim: Dictionary = {}
var _dop: SfxScript.Doppler = SfxScript.Doppler.new()
var _load: float = 0.0
var _level: float = 0.0
var _shift: float = 0.0
var _rank: int = MAX_RIVALS
var _distance: float = 0.0
var _prev_s: float = NAN
var _manual: bool = false
var _in: Dictionary = {}
var _lpf: AudioEffectLowPassFilter


func setup(for_bike: Node, type: String = "", is_detailed: bool = true) -> void:
	bike = for_bike
	detailed = is_detailed
	var stats: Variant = bike.get("stats") if bike != null else null
	if type != "":
		engine_type = type
	elif stats is Dictionary:
		engine_type = str((stats as Dictionary).get("engine", "twin"))
	if bike != null and bike.has_signal("gear_changed") and not bike.is_connected("gear_changed", _on_gear_changed):
		bike.connect("gear_changed", _on_gear_changed)
	_build()


## Feed values by hand. Stops reading the bike until setup() is called again.
func drive(rpm01: float, throttle: float, speed: float, skid: float = 0.0, offroad: float = 0.0) -> void:
	_manual = true
	_in = {"rpm01": rpm01, "throttle": throttle, "speed": speed, "skid": skid, "offroad": offroad,
		"level": 1.0, "ground": 1.0}


func shift() -> void:
	_shift = SHIFT_TIME


func _on_gear_changed(_gear: int) -> void:
	shift()
	var sfx: Node = get_node_or_null("/root/Sfx")
	if detailed and sfx != null and sfx.call("has_sound", "gear_shift"):
		sfx.call("play", "gear_shift", Vector3.INF, -8.0)


func _exit_tree() -> void:
	_rivals.erase(self)


func _enter_tree() -> void:
	if not detailed and not _loops.is_empty() and not _rivals.has(self):
		_rivals.append(self)


# --- building ------------------------------------------------------------------

static func engine_map() -> Dictionary:
	if not _map_loaded:
		_map_loaded = true
		if FileAccess.file_exists(MAP_PATH):
			var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MAP_PATH))
			if parsed is Dictionary:
				_map = parsed
			else:
				push_warning("EngineAudio: %s is not valid JSON" % MAP_PATH)
	return _map


func _build() -> void:
	for c: Node in get_children():
		c.queue_free()
	_loops.clear()
	_layers.clear()
	_manual = false
	_in = {"rpm01": 0.0, "throttle": 0.0, "speed": 0.0, "skid": 0.0, "offroad": 0.0, "level": 1.0, "ground": 1.0}
	_rivals.erase(self)
	var types: Dictionary = engine_map().get("engines", {})
	if not types.has(engine_type) and not types.is_empty():
		push_warning("EngineAudio: no '%s' engine loops; using another recorded engine" % engine_type)
		engine_type = types.keys()[0]
	var cfg: Dictionary = types.get(engine_type, {})
	_rpm_idle = float(cfg.get("rpm_idle", 1000.0))
	_rpm_max = float(cfg.get("rpm_max", 9000.0))
	rpm = _rpm_idle
	for e: Dictionary in cfg.get("loops", []):
		var s: AudioStream = _looped("res://assets/audio/vehicle/" + str(e["file"]))
		if s == null:
			continue
		var l := Loop.new()
		l.rpm = float(e["rpm"])
		l.gain_db = float(e.get("gain_db", 0.0))
		l.player = _make_player(s)
		_loops.append(l)
	_loops.sort_custom(func(a: Loop, b: Loop) -> bool: return a.rpm < b.rpm)
	_single = clampi(int(cfg.get("rival_loop", _loops.size() / 2)), 0, maxi(_loops.size() - 1, 0))
	if _loops.is_empty():
		push_warning("EngineAudio: no recorded loops for '%s'; engine is silent" % engine_type)
	if detailed:
		_build_layers()
		var bus: int = AudioServer.get_bus_index(&"EnginePlayer")
		if bus >= 0 and AudioServer.get_bus_effect_count(bus) > 0:
			_lpf = AudioServer.get_bus_effect(bus, 0) as AudioEffectLowPassFilter
	else:
		_rivals.append(self)


func _make_player(s: AudioStream) -> Node:
	if detailed:
		var p := AudioStreamPlayer.new()
		p.stream = s
		p.bus = SfxScript.bus_or_master(&"EnginePlayer")
		p.volume_db = -80.0
		add_child(p)
		return p
	var p3 := AudioStreamPlayer3D.new()
	p3.stream = s
	p3.bus = SfxScript.bus_or_master(&"Engine")
	p3.volume_db = -80.0
	p3.unit_size = 6.0
	p3.max_distance = RIVAL_RANGE
	p3.attenuation_filter_cutoff_hz = 7000.0
	add_child(p3)
	return p3


static func _looped(path: String) -> AudioStream:
	if not _streams.has(path):
		_streams[path] = SfxScript.as_loop(SfxScript.load_stream(path))
	return _streams[path]


func _build_layers() -> void:
	var files: Array[String] = []
	for folder: String in ["vehicle", "ambience"]:
		files.append_array(SfxScript.list_audio(SfxScript.ROOT + folder))
	var custom: Dictionary = engine_map().get("layers", {})
	for layer: String in LAYER_IDS:
		var path: String = ""
		var entry: Dictionary = custom.get(layer, {})
		if entry.has("file"):
			path = SfxScript.ROOT + str(entry["file"])
		else:
			for id: String in LAYER_IDS[layer]:
				for f: String in files:
					if path == "" and SfxScript.group_of(f) == id:
						path = f
		if path == "":
			if not _warned_layers.has(layer):
				_warned_layers[layer] = true
				push_warning("EngineAudio: no recording for the '%s' layer; staying silent" % layer)
			continue
		var s: AudioStream = _looped(path)
		if s == null:
			continue
		var p := AudioStreamPlayer.new()
		p.stream = s
		p.bus = SfxScript.bus_or_master(&"SFX")
		p.volume_db = -80.0
		add_child(p)
		_layers[layer] = p
		_layer_level[layer] = 0.0
		_layer_trim[layer] = float(entry.get("gain_db", 0.0))


# --- running -------------------------------------------------------------------

func _process(dt: float) -> void:
	if _in.is_empty():
		return
	if not _manual:
		_read_bike()
	if not detailed:
		_rank_rivals()
	var shifting: float = clampf(_shift / SHIFT_TIME, 0.0, 1.0)
	_shift = maxf(_shift - dt, 0.0)
	var goal: float = lerpf(_rpm_idle, _rpm_max, clampf(float(_in["rpm01"]), 0.0, 1.05))
	rpm = lerpf(rpm, goal, 1.0 - exp(-dt / RPM_SMOOTH))
	_load = lerpf(_load, clampf(float(_in["throttle"]), 0.0, 1.0), 1.0 - exp(-dt / 0.07))
	_level = move_toward(_level, float(_in["level"]), dt * 3.0)
	var rev01: float = clampf((rpm - _rpm_idle) / (_rpm_max - _rpm_idle), 0.0, 1.0)
	# Closed throttle is quieter and duller; a shift cuts drive for a moment.
	var db: float = volume_db + lerpf(-6.0, 0.0, _load) + lerpf(-4.0, 0.0, rev01) - 8.0 * sin(shifting * PI)
	var pitch: float = pitch_trim
	if detailed:
		if _lpf != null:
			_lpf.cutoff_hz = lerpf(lerpf(2500.0, 5000.0, rev01), 16000.0, _load * (1.0 - 0.6 * shifting))
		_mix_layers(dt)
	else:
		db -= 2.0
		pitch *= _dop.update(self, dt)
	var gains: PackedFloat32Array = blend_gains(rpm)
	if not detailed and _rank >= FULL_RIVALS:
		gains.fill(0.0)
		if _rank < MAX_RIVALS and not _loops.is_empty():
			gains[_single] = 1.0
	for i: int in _loops.size():
		_apply(_loops[i], gains[i], db, clampf(rpm / _loops[i].rpm, 0.35, 2.5) * pitch, dt)


## Equal-power gain per loop; at most two are non-zero.
func blend_gains(at_rpm: float) -> PackedFloat32Array:
	var g := PackedFloat32Array()
	g.resize(_loops.size())
	if _loops.is_empty():
		return g
	if at_rpm <= _loops[0].rpm:
		g[0] = 1.0
		return g
	for i: int in _loops.size() - 1:
		var a: float = _loops[i].rpm
		var b: float = _loops[i + 1].rpm
		if at_rpm <= b:
			var t: float = log(at_rpm / a) / log(b / a)
			t = clampf((t - 0.5) / BLEND_WIDTH + 0.5, 0.0, 1.0)
			g[i] = cos(t * PI * 0.5)
			g[i + 1] = sin(t * PI * 0.5)
			return g
	g[_loops.size() - 1] = 1.0
	return g


## Volume changes are ramped by the mixer. A loop is stopped only after it has been silent for a while.
func _apply(l: Loop, gain: float, db: float, pitch: float, dt: float) -> void:
	var amount: float = gain * _level
	if amount < 0.002:
		l.player.set("volume_db", -80.0)
		l.idle_for += dt
		if l.idle_for > 0.5 and l.player.get("playing"):
			l.player.call("stop")
		return
	l.idle_for = 0.0
	l.player.set("volume_db", db + l.gain_db + linear_to_db(amount))
	l.player.set("pitch_scale", clampf(pitch, 0.1, 4.0))
	if not l.player.get("playing"):
		l.player.call("play", randf() * (l.player.get("stream") as AudioStream).get_length() * 0.9)


func _mix_layers(dt: float) -> void:
	var speed: float = absf(float(_in["speed"]))
	var v01: float = clampf(speed / 75.0, 0.0, 1.0)
	var rolling: float = clampf(speed / 6.0, 0.0, 1.0) * float(_in["ground"])  # quiet in the air
	var off: float = clampf(float(_in["offroad"]), 0.0, 1.0)
	_layer("wind", v01 * v01, 0.8 + 0.5 * v01, dt, 0.25)
	_layer("buffet", v01 * v01 * v01, 0.9 + 0.2 * v01, dt, 0.3)
	_layer("road", (1.0 - off) * rolling * (0.15 + 0.5 * v01), 0.75 + 0.5 * v01, dt, 0.12)
	_layer("offroad", off * rolling * (0.4 + 0.6 * v01), 0.8 + 0.4 * v01, dt, 0.08)
	_layer("skid", clampf(float(_in["skid"]), 0.0, 1.0) * rolling * (1.0 - 0.7 * off), 0.92 + 0.16 * v01, dt, 0.05)


func _layer(layer: String, target: float, pitch: float, dt: float, time: float) -> void:
	var p: AudioStreamPlayer = _layers.get(layer)
	if p == null:
		return
	var level: float = lerpf(float(_layer_level[layer]), target, 1.0 - exp(-dt / time))
	_layer_level[layer] = level
	if level < 0.003:
		p.volume_db = -80.0
		if target == 0.0 and level < 0.0005 and p.playing:
			p.stop()
		return
	p.volume_db = float(_layer_trim[layer]) + linear_to_db(level)
	p.pitch_scale = pitch
	if not p.playing:
		p.play(randf() * p.stream.get_length() * 0.9)


func _num(key: String, fallback: float) -> float:
	var v: Variant = bike.get(key)
	return float(v) if v is float or v is int else fallback


func _read_bike() -> void:
	if not is_instance_valid(bike):
		_in["level"] = 0.0
		return
	var state: int = int(_num("state", 0.0))  # BikeBase.State
	var rolling: bool = state in [0, 1, 6]    # riding, airborne, finished
	var down: bool = state in [2, 3, 4]       # crashed, on foot, remounting: it idles where it lies
	var speed: float = _num("speed", 0.0)
	_in["speed"] = speed if rolling else 0.0
	_in["rpm01"] = _num("rpm01", 0.0) if rolling else 0.0
	_in["throttle"] = _num("throttle", 0.0) if rolling else 0.0
	_in["level"] = 1.0 if rolling else (0.45 if down else 0.0)
	if _num("bike_health", 100.0) <= 0.0:
		_in["level"] = 0.0
	if not detailed:
		return
	_in["ground"] = 1.0 if state == 0 or state == 6 else 0.0
	var track: Object = bike.get("track") as Object
	var off: float = offroad_override
	if off < 0.0:
		off = _num("off_road", -1.0)
	if off < 0.0:  # bike does not report it: work it out from the road edge
		off = 0.0
		if is_instance_valid(track) and track.has_method("half_width"):
			var edge: float = float(track.call("half_width", _num("s", 0.0)))
			off = smoothstep(edge - 0.2, edge + 0.6, absf(_num("x", 0.0)))
	_in["offroad"] = off
	var skid: float = skid_override
	if skid < 0.0:
		skid = _num("slip", -1.0)
	if skid < 0.0:
		skid = smoothstep(0.75, 1.0, _num("brake", 0.0)) * clampf((speed - 6.0) / 14.0, 0.0, 1.0)
	_in["skid"] = skid
	if rolling:
		_pass_posts(track, speed)


## A whoosh for each roadside object the player has just gone past at speed.
func _pass_posts(track: Object, speed: float) -> void:
	var s: float = _num("s", 0.0)
	var from: float = _prev_s
	_prev_s = s
	if is_nan(from) or s <= from or s - from > 20.0 or speed < 25.0:
		return
	if not is_instance_valid(track) or not track.has_method("obstacles_near"):
		return
	var sfx: Node = get_node_or_null("/root/Sfx")
	if sfx == null:
		return
	var x: float = _num("x", 0.0)
	for o: Dictionary in track.call("obstacles_near", (s + from) * 0.5, (s - from) * 0.5 + 0.5):
		var at: float = float(o.get("s", -1.0))
		var dx: float = float(o.get("x", 99.0)) - x
		if at > from and at <= s and absf(dx) < 5.0:
			sfx.call("whoosh", global_position + global_transform.basis.x.normalized() * dx, speed, -6.0 - absf(dx))


## Once a frame, order rivals by distance so only the nearest ones play.
func _rank_rivals() -> void:
	var frame: int = Engine.get_process_frames()
	if frame == _rank_frame:
		return
	_rank_frame = frame
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	for r: EngineAudio in _rivals:
		r._distance = cam.global_position.distance_to(r.global_position)
	_rivals.sort_custom(func(a: EngineAudio, b: EngineAudio) -> bool: return a._distance < b._distance)
	for i: int in _rivals.size():
		_rivals[i]._rank = i if _rivals[i]._distance < RIVAL_RANGE else MAX_RIVALS
