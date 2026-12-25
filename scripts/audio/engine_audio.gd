class_name EngineAudio
extends Node3D
## Motorcycle engine made from real rides. Every band under assets/audio/vehicle/engine/ is a string of
## recorded engine cycles near one rpm, either pulling ("on") or on the overrun ("off"). All bands share
## one crank phase, so voices start in step and crossfade without beating. Mixing happens on the audio
## thread: a slow frame cannot cause a gap.
## Add as a child of a bike and call setup(). drive() can feed it by hand instead (tests, garage).

const SfxScript := preload("res://scripts/audio/sfx.gd")
const MAP_PATH := "res://assets/audio/vehicle/engine_map.json"
const BANK_DIR := "res://assets/audio/vehicle/engine/"
const FULL_RIVALS := 3
const MAX_RIVALS := 5
const RIVAL_RANGE := 140.0
const SIGNAL_LAG := 0.03       ## s, part of the lag in the revs that is taken back out
const TAU_UP := 0.045          ## crank inertia, s: pulling
const TAU_DOWN := 0.10         ## falling on a closed throttle
const TAU_CUT := 0.030         ## falling into the next gear
const CUT_TIME := 0.075        ## ignition cut on an upshift
const BLIP_TIME := 0.15        ## throttle blip on a downshift
const SHIFT_GAP := 0.35        ## no two shift sounds closer than this
const FADE := 0.07             ## s, voice crossfade
const LAYER_IDS := {
	"wind": ["wind_rush_loop"], "buffet": ["wind_buffet_loop"],
	"skid": ["tyre_skid_loop"], "offroad": ["tyre_gravel_loop"],
	"load": ["tyre_skid_loop"],      # the same rubber, slower and far quieter: working, not yet sliding
}


class Voice:
	var player: Node  # AudioStreamPlayer or AudioStreamPlayer3D
	var key: int = -1        ## band index, +1000 for off-load; -1 = free
	var rpm: float = 1000.0  ## recorded rpm of the band
	var fade: float = 0.0
	var ending: bool = false
	var left: float = 0.0    ## s until it is swapped for a fresh stretch of the same band


static var _map: Dictionary = {}
static var _streams: Dictionary = {}
static var _rivals: Array[EngineAudio] = []
static var _rank_frame: int = -1
static var _warned: Dictionary = {}

var bike: Node
var engine_type: String = "twin"
var detailed: bool = true
var volume_db: float = 0.0
## Optional overrides: set to 0..1 to force, leave at -1 to derive from the bike.
var skid_override: float = -1.0
var offroad_override: float = -1.0
var rpm: float = 1000.0        ## what the engine is doing now
var engine_load: float = 0.0   ## 0 overrun .. 1 full pull

var _rpm_idle: float = 1300.0
var _rpm_max: float = 7000.0
var _trim: float = 1.0
var _gain_db: float = 0.0
var _eq_base: Array = []
var _on: Array = []            # [{stream, rpm}], rising rpm
var _off: Array = []
var _voices: Array[Voice] = []
var _fx: Array[AudioStreamPlayer] = []
var _clicks: Array[AudioStream] = []
var _pops: Array[AudioStream] = []
var _last_click: int = -1
var _layers: Dictionary = {}
var _layer_level: Dictionary = {}
var _layer_trim: Dictionary = {}
var _dop: SfxScript.Doppler = SfxScript.Doppler.new()
var _level: float = 0.0
var _cut: float = 0.0
var _blip: float = 0.0
var _since_shift: float = 9.0
var _raw_prev: float = 0.0
var _wander: float = 0.0
var _rank: int = MAX_RIVALS
var _distance: float = 0.0
var _prev_s: float = NAN
var _manual: bool = false
var _in: Dictionary = {}
var _lpf: AudioEffectLowPassFilter
var _eq: AudioEffectEQ10


func setup(for_bike: Node, type: String = "", is_detailed: bool = true) -> void:
	bike = for_bike
	detailed = is_detailed
	var stats: Dictionary = {}
	if bike != null and bike.get("stats") is Dictionary:
		stats = bike.get("stats")
	engine_type = type if type != "" else str(stats.get("engine", "twin"))
	if bike != null and bike.has_signal("gear_changed") and not bike.is_connected("gear_changed", _on_gear_changed):
		bike.connect("gear_changed", _on_gear_changed)
	_build("" if type != "" else str(stats.get("id", "")))


## Feed values by hand. Stops reading the bike until setup() is called again.
func drive(rpm01: float, throttle: float, speed: float, skid: float = 0.0, offroad: float = 0.0) -> void:
	_manual = true
	_in = {"rpm01": rpm01, "throttle": throttle, "speed": speed, "skid": skid, "offroad": offroad,
		"level": 1.0, "ground": 1.0}


## up = true: ignition cut. up = false: throttle blip.
func shift(up: bool = true) -> void:
	if _since_shift < SHIFT_GAP:
		return
	_since_shift = 0.0
	if up:
		_cut = CUT_TIME
	else:
		_blip = BLIP_TIME
	if not detailed:
		return
	var rev01: float = _rev01()
	if not _clicks.is_empty():
		_last_click = (_last_click + 1 + randi() % maxi(_clicks.size() - 1, 1)) % _clicks.size()
		_play_fx(0, _clicks[_last_click], -20.0 + 4.0 * rev01, randf_range(0.92, 1.08))
	if up and rev01 > 0.8 and engine_load > 0.85 and not _pops.is_empty() and randf() < 0.65:
		_play_fx(1, _pops[randi() % _pops.size()], randf_range(-16.0, -11.0), randf_range(0.9, 1.1))


var _gear: int = 1
func _on_gear_changed(gear: int) -> void:
	var up: bool = gear > _gear
	var from: int = _gear
	_gear = gear
	if gear != from and int(_num("state", 0.0)) == 0 and float(_in.get("speed", 0.0)) > 3.0:
		shift(up)


func _exit_tree() -> void:
	_rivals.erase(self)


func _enter_tree() -> void:
	if not detailed and not _on.is_empty() and not _rivals.has(self):
		_rivals.append(self)


func _rev01() -> float:
	return clampf((rpm - _rpm_idle) / (_rpm_max - _rpm_idle), 0.0, 1.0)


# --- building ------------------------------------------------------------------

static func engine_map() -> Dictionary:
	if _map.is_empty() and FileAccess.file_exists(MAP_PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MAP_PATH))
		if parsed is Dictionary:
			_map = parsed
		else:
			push_warning("EngineAudio: %s is not valid JSON" % MAP_PATH)
	return _map


static func _load(path: String) -> AudioStream:
	if not _streams.has(path):
		_streams[path] = load(path) as AudioStream if ResourceLoader.exists(path) else null
		if _streams[path] == null:
			_warn("missing recording " + path)
	return _streams[path]


static func _warn(text: String) -> void:
	if not _warned.has(text):
		_warned[text] = true
		push_warning("EngineAudio: " + text)


func _build(bike_id: String) -> void:
	for c: Node in get_children():
		c.queue_free()
	_voices.clear()
	_fx.clear()
	_layers.clear()
	_clicks.clear()
	_pops.clear()
	_on.clear()
	_off.clear()
	_manual = false
	_in = {"rpm01": 0.0, "throttle": 0.0, "speed": 0.0, "skid": 0.0, "offroad": 0.0, "level": 1.0, "ground": 1.0}
	_rivals.erase(self)
	var map: Dictionary = engine_map()
	var bikes: Dictionary = map.get("bikes", {})
	var cfg: Dictionary = bikes.get(bike_id, bikes.get("default_" + engine_type, {}))
	if cfg.is_empty():
		_warn("no engine set up for '%s'; silent" % engine_type)
		return
	_rpm_idle = float(cfg["rpm_idle"])
	_rpm_max = float(cfg["rpm_max"])
	_trim = float(cfg.get("trim", 1.0))
	_gain_db = float(cfg.get("gain_db", 0.0))
	_eq_base = cfg.get("eq", [])
	rpm = _rpm_idle
	var bank: Dictionary = (map.get("banks", {}) as Dictionary).get(cfg["bank"], {})
	for side: String in ["on", "off"]:
		var list: Array = _on if side == "on" else _off
		for band: Dictionary in bank.get(side, []):
			var s: AudioStream = _load(BANK_DIR + str(cfg["bank"]) + "/" + str(band["file"]))
			if s != null:
				list.append({"stream": s, "rpm": float(band["rpm"])})
	if detailed:
		for f: String in map.get("clicks", []):
			_clicks.append(_load(BANK_DIR + "extra/" + f))
		for f: String in map.get("pops", []):
			_pops.append(_load(BANK_DIR + "extra/" + f))
		for i: int in 2:
			_fx.append(_make_player() as AudioStreamPlayer)
		_build_layers(map.get("layers", {}))
		var bus: int = AudioServer.get_bus_index(&"EnginePlayer")
		for i: int in (AudioServer.get_bus_effect_count(bus) if bus >= 0 else 0):
			var fx: AudioEffect = AudioServer.get_bus_effect(bus, i)
			if fx is AudioEffectLowPassFilter:
				_lpf = fx
			elif fx is AudioEffectEQ10:
				_eq = fx
	else:
		_rivals.append(self)


func _make_player() -> Node:
	if detailed:
		var p := AudioStreamPlayer.new()
		p.bus = SfxScript.bus_or_master(&"EnginePlayer")
		p.volume_db = -80.0
		add_child(p)
		return p
	var p3 := AudioStreamPlayer3D.new()
	p3.bus = SfxScript.bus_or_master(&"Engine")
	p3.volume_db = -80.0
	p3.unit_size = 6.0
	p3.max_distance = RIVAL_RANGE
	p3.attenuation_filter_cutoff_hz = 8000.0
	add_child(p3)
	return p3


func _play_fx(slot: int, s: AudioStream, db: float, pitch: float) -> void:
	if s == null:
		return
	_fx[slot].stream = s
	_fx[slot].volume_db = db + volume_db + _gain_db
	_fx[slot].pitch_scale = pitch
	_fx[slot].play()


func _build_layers(custom: Dictionary) -> void:
	for layer: String in LAYER_IDS:
		var entry: Dictionary = custom.get(layer, {})
		if layer == "load":
			entry = {"file": (custom.get("skid", {}) as Dictionary).get("file", "vehicle/tyre_skid_loop.ogg"), "gain_db": -17.0}
		var path: String = SfxScript.ROOT + str(entry.get("file", "vehicle/%s.ogg" % LAYER_IDS[layer][0]))
		if not _streams.has(path):
			_streams[path] = SfxScript.as_loop(SfxScript.load_stream(path))
		if _streams[path] == null:
			continue
		var p := AudioStreamPlayer.new()
		p.stream = _streams[path]
		p.bus = SfxScript.bus_or_master(&"SFX")
		p.volume_db = -80.0
		add_child(p)
		_layers[layer] = p
		_layer_level[layer] = 0.0
		_layer_trim[layer] = float(entry.get("gain_db", 0.0))


# --- running -------------------------------------------------------------------

func _process(dt: float) -> void:
	if _in.is_empty() or dt <= 0.0:
		return
	if not _manual:
		_read_bike()
	if not detailed:
		_rank_rivals()
	_crank(dt)
	_level = move_toward(_level, float(_in["level"]), dt * 3.0)
	_mix(dt)
	if detailed:
		_tone(dt)
		_mix_layers(dt)


## The bike's rev signal turned into a crankshaft: inertia, ignition cuts, blips, wheelspin.
func _crank(dt: float) -> void:
	_since_shift += dt
	_cut = maxf(_cut - dt, 0.0)
	_blip = maxf(_blip - dt, 0.0)
	var raw: float = clampf(float(_in["rpm01"]), 0.0, 1.05)
	var lead: float = clampf((raw - _raw_prev) / dt * SIGNAL_LAG, -0.25, 0.25)
	_raw_prev = raw
	var thr: float = clampf(float(_in["throttle"]), 0.0, 1.0)
	var aim: float = clampf(raw + lead, 0.0, 1.05)
	aim += 0.07 * clampf(float(_in["skid"]), 0.0, 1.0) * thr  # the rear tyre lets go
	if _blip > 0.0:
		aim += 0.05
	_wander = lerpf(_wander, randf_range(-1.0, 1.0), 1.0 - exp(-dt / 0.12))
	var goal: float = lerpf(_rpm_idle, _rpm_max, aim) * (1.0 + 0.006 * _wander)
	var tau: float = TAU_CUT if _cut > 0.0 else (TAU_UP if goal > rpm else lerpf(TAU_DOWN, 0.05, thr))
	rpm = lerpf(rpm, goal, 1.0 - exp(-dt / tau))
	var pull: float = pow(thr, 0.6)
	if _cut > 0.0:
		pull = 0.0
	elif _blip > 0.04:
		pull = maxf(pull, 0.9)
	var load_tau: float = 0.010 if _cut > 0.0 else (0.030 if pull > engine_load else 0.060)
	engine_load = lerpf(engine_load, pull, 1.0 - exp(-dt / load_tau))


func _mix(dt: float) -> void:
	if _on.is_empty():
		return
	var db: float = volume_db + _gain_db
	if _cut > 0.0:
		db -= 7.0  # nothing is firing: only the overrun is left
	var pitch: float = _trim
	var want: Dictionary = {}  # key -> gain
	if detailed or _rank < FULL_RIVALS:
		var amount: float = clampf(engine_load, 0.0, 1.0)
		if not detailed:
			amount = 1.0 if amount > 0.45 else 0.0
		_want_side(want, _on, 0, sin(amount * PI * 0.5))
		_want_side(want, _off, 1000, cos(amount * PI * 0.5))
	elif _rank < MAX_RIVALS:
		var best: int = 0
		for i: int in _on.size():
			if absf(log(rpm / float(_on[i]["rpm"]))) < absf(log(rpm / float(_on[best]["rpm"]))):
				best = i
		want[best] = 1.0
	if _level < 0.002:
		want.clear()
	if not detailed:
		db -= 2.0
		pitch *= _dop.update(self, dt)
	AudioServer.lock()  # all voices change speed in the same mix, so they stay in step
	var lead: Voice = null
	for v: Voice in _voices:
		if v.key >= 0 and (lead == null or v.fade > lead.fade):
			lead = v
	var phase: float = randf()
	if lead != null:
		phase = fposmod(float(lead.player.call("get_playback_position")) * lead.rpm / 120.0, 1.0)
	var alive: Dictionary = {}
	for v: Voice in _voices:
		if v.key < 0:
			continue
		v.left -= dt
		if not v.ending and (not want.has(v.key) or v.left <= 0.0):
			v.ending = true
		if not v.ending:
			alive[v.key] = true
	for key: int in want:
		if not alive.has(key) and float(want[key]) > 0.03:
			_start_voice(key, phase, pitch)
	for v: Voice in _voices:
		if v.key < 0:
			continue
		v.fade = move_toward(v.fade, 0.0 if v.ending else 1.0, dt / FADE)
		if v.ending and v.fade <= 0.0:
			v.player.set("volume_db", -80.0)
			v.player.call("stop")
			v.key = -1
			continue
		var gain: float = float(want.get(v.key, 0.0)) if want.has(v.key) else 0.0
		if v.ending and not want.has(v.key):
			gain = 0.05
		gain *= sin(v.fade * PI * 0.5) * _level
		v.player.set("volume_db", db + linear_to_db(maxf(gain, 0.0001)))
		v.player.set("pitch_scale", clampf(rpm / v.rpm * pitch, 0.4, 2.5))
	AudioServer.unlock()


## The two bands either side of the current rpm, equal power.
func _want_side(want: Dictionary, bands: Array, base: int, gain: float) -> void:
	if gain < 0.02 or bands.is_empty():
		return
	var n: int = bands.size()
	var i: int = 0
	while i < n - 1 and rpm > float(bands[i + 1]["rpm"]):
		i += 1
	if i == n - 1 or rpm <= float(bands[0]["rpm"]):
		want[base + (i if i == n - 1 else 0)] = gain
		return
	var a: float = float(bands[i]["rpm"])
	var t: float = clampf(log(rpm / a) / log(float(bands[i + 1]["rpm"]) / a), 0.0, 1.0)
	t = smoothstep(0.12, 0.88, t)
	if t < 0.999:
		want[base + i] = gain * cos(t * PI * 0.5)
	if t > 0.001:
		want[base + i + 1] = gain * sin(t * PI * 0.5)


## Starts a band at the crank angle the others are at, on a random engine cycle.
func _start_voice(key: int, phase: float, pitch: float) -> void:
	var v: Voice = null
	for u: Voice in _voices:
		if u.key < 0:
			v = u
			break
	if v == null:
		if _voices.size() >= (12 if detailed else 5):
			return
		v = Voice.new()
		v.player = _make_player()
		_voices.append(v)
	var band: Dictionary = _off[key - 1000] if key >= 1000 else _on[key]
	var s: AudioStream = band["stream"]
	v.key = key
	v.rpm = float(band["rpm"])
	v.fade = 0.0
	v.ending = false
	v.left = randf_range(1.6, 3.2)
	var cycles: int = maxi(int(s.get_length() * v.rpm / 120.0) - 1, 1)
	v.player.set("stream", s)
	v.player.set("volume_db", -80.0)
	v.player.set("pitch_scale", clampf(rpm / v.rpm * pitch, 0.4, 2.5))
	v.player.call("play", (float(randi() % cycles) + phase) * 120.0 / v.rpm)


## Exhaust and airbox: each bike's own balance, with more intake bark when it pulls.
## The equaliser applies new gains in one step, so they glide: a jump of 1 dB or more is heard as a tick.
var _tone_load: float = 0.0
var _tone_rev: float = 0.0
func _tone(dt: float) -> void:
	_tone_load = move_toward(_tone_load, engine_load, dt * 2.5)
	_tone_rev = move_toward(_tone_rev, _rev01(), dt * 2.5)
	if _lpf != null:
		_lpf.cutoff_hz = lerpf(lerpf(5500.0, 9000.0, _tone_rev), 18000.0, _tone_load)
	if _eq != null:
		for b: int in 10:
			var g: float = float(_eq_base[b]) if b < _eq_base.size() else 0.0
			if b == 4 or b == 5:  # 500 Hz and 1 kHz: induction
				g += 3.5 * _tone_load * _tone_rev
			elif b == 1 or b == 2:  # 62 and 125 Hz: exhaust weight low down
				g += 2.0 * _tone_load * (1.0 - _tone_rev)
			_eq.set_band_gain_db(b, g)


func _mix_layers(dt: float) -> void:
	var speed: float = absf(float(_in["speed"]))
	var v01: float = clampf(speed / 75.0, 0.0, 1.0)
	var rolling: float = clampf(speed / 6.0, 0.0, 1.0) * float(_in["ground"])  # quiet in the air
	var off: float = clampf(float(_in["offroad"]), 0.0, 1.0)
	# Pressure of the air grows with the square of the speed. Flat behind the clocks it hisses past; sat up it batters him.
	# Behind somebody there is less rush and rougher air.
	var tow: float = _num("slipstream", 0.0) if is_instance_valid(bike) else 0.0
	var air: float = v01 * v01 * (1.0 - 0.35 * float(_in.get("shelter", 0.0)))
	var tuck: float = float(_in.get("tuck", 0.5))
	var sit: float = float(_in.get("sit", 0.0))
	_layer("wind", air * (1.0 - 0.55 * tow) * (1.12 - 0.24 * tuck + 0.12 * sit), 0.76 + 0.5 * v01 + 0.08 * tuck, dt, 0.18)
	_layer("buffet", minf(air * (1.0 - 0.60 * tuck + 0.45 * sit + 0.7 * tow), 1.3), 0.9 + 0.2 * v01 - 0.06 * sit, dt, 0.18)
	var use: float = float(_in.get("grip", 0.0))
	_layer("load", smoothstep(0.55, 1.0, use) * rolling * (1.0 - off) * (1.0 - 0.6 * clampf(float(_in["skid"]), 0.0, 1.0)), 0.60 + 0.12 * use, dt, 0.09)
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
	var revs: float = _num("rpm01", 0.0) if rolling else 0.0
	if rolling and bike is BikeBase:
		# Counted from zero instead of from idle, so a gear change drops the note by exactly the step between the gears.
		var low: float = (bike as BikeBase).chassis().idle
		revs = maxf(0.0, (_rpm_max * lerpf(low, 1.0, revs) - _rpm_idle) / (_rpm_max - _rpm_idle))
	_in["rpm01"] = revs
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
	if bike is BikeBase:
		var b := bike as BikeBase
		_in["shelter"] = b.slipstream
		_in["grip"] = GFeel.of(b).grip_use if rolling else 0.0
		if b.visual != null:
			var how := b.visual.posture()
			_in["tuck"] = how.x
			_in["sit"] = how.y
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
