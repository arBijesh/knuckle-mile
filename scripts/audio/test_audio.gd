extends Node3D
## Audio self-test. Runs headless too, but for clean recordings use movie mode:
##   godot --path . --resolution 160x90 --rendering-method gl_compatibility --fixed-fps 60 --write-movie /tmp/km_audio/m.avi res://scenes/test_audio.tscn -- --out=/tmp/km_audio
## Movie mode mixes audio in step with frames; without it a busy machine leaves gaps in the recordings.
## Prints PASS/FAIL lines and records WAVs for analysis. Exits 1 if a check failed.

const SfxScript := preload("res://scripts/audio/sfx.gd")
const MusicScript := preload("res://scripts/audio/music.gd")
const VENUES: Array[String] = ["saltpan", "cutter", "pinehollow", "gullcoast", "ironside"]
const IDS: Array[String] = ["countdown", "go", "finish", "whoosh", "whoosh_pass", "punch", "kick", "pipe",
	"chain", "metal_hit", "grunt", "grunt_male", "grunt_female", "crash", "metal_debris", "body_fall", "slide", "skid",
	"car_horn", "truck_horn", "car_pass", "truck_pass", "bike_pass", "gear_shift", "siren", "siren_yelp",
	"ui_move", "ui_select", "ui_back", "ui_cash", "ui_error"]

var out_dir: String = "user://audio_test"
var failures: int = 0
var sfx: Node
var music: Node


class FakeBike extends Node3D:
	signal gear_changed(gear: int)
	var stats: Dictionary = {"engine": "four"}
	var state: int = 0
	var speed: float = 0.0
	var rpm01: float = 0.0
	var throttle: float = 0.0
	var brake: float = 0.0
	var bike_health: float = 100.0


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(out_dir)
	sfx = await _autoload("Sfx", SfxScript)
	music = await _autoload("Music", MusicScript)
	var cam := Camera3D.new()
	add_child(cam)
	cam.current = true
	_test_buses()
	await _test_one_shots()
	for type: String in EngineAudio.engine_map().get("engines", {}):
		await _record_sweep(type)
	await _test_bike()
	await _record_pass()
	await _test_traffic()
	await _record_mix()
	print("RESULT %s (%d failed)" % ["PASS" if failures == 0 else "FAIL", failures])
	get_tree().quit(0 if failures == 0 else 1)


func _autoload(node_name: String, script: GDScript) -> Node:
	var n: Node = get_node_or_null("/root/" + node_name)
	if n == null:
		n = script.new()
		n.name = node_name
		get_tree().root.add_child.call_deferred(n)
		await n.ready
	return n


func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		failures += 1


func wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _test_buses() -> void:
	for b: StringName in [&"Master", &"Music", &"SFX", &"Engine", &"Voice", &"Ambience", &"UI", &"EnginePlayer"]:
		check(AudioServer.get_bus_index(b) >= 0, "bus %s" % b)
	check(AudioServer.get_bus_effect(0, 0) is AudioEffectHardLimiter, "limiter on Master")


func _test_one_shots() -> void:
	print("GROUPS")
	for id: String in sfx.call("ids"):
		print("  %s x%d [%s]" % [id, (sfx.get("groups")[id] as Array).size(), sfx.get("group_folder")[id]])
	for id: String in IDS:
		print("  id %-12s -> %s" % [id, sfx.call("resolve", id, false)])
	check(sfx.call("play", "no_such_sound") == null, "missing id is silent")
	var multi: String = ""
	for id: String in sfx.call("ids"):
		if (sfx.get("groups")[id] as Array).size() > 1 and sfx.get("group_folder")[id] == "combat":
			multi = id
	if multi != "":
		var last: String = ""
		var repeats: int = 0
		for i: int in 200:
			var p: String = sfx.call("_pick", multi)
			repeats += 1 if p == last else 0
			last = p
		check(repeats == 0, "no immediate repeats in '%s'" % multi)
		for i: int in 40:
			sfx.call("play", multi, Vector3(randf() * 10.0, 0, -5))
			await wait(0.05)
		var same: int = 0
		for v: Variant in sfx.get("_v3"):
			same += 1 if v.player.playing else 0
		check(same <= int(sfx.call("tuning", multi, multi)["max"]), "voice limit held (%d playing)" % same)
	for v: String in VENUES:
		sfx.call("play_ambience", v, 0.1)
		check(not (sfx.get("_ambience") as Array).is_empty(), "ambience " + v)
		music.call("play_race", v)
		check(music.get("current") != "", "music %s: %s" % [v, str(music.get("current")).get_file()])
	music.call("play_menu")
	check(music.get("current") != "", "menu music: %s" % str(music.get("current")).get_file())
	sfx.call("stop_ambience", 0.1)
	music.call("stop", 0.1)
	await wait(1.5)


func _start(bus_name: StringName) -> AudioEffectRecord:
	var rec := AudioEffectRecord.new()
	rec.format = AudioStreamWAV.FORMAT_16_BITS
	AudioServer.add_bus_effect(AudioServer.get_bus_index(bus_name), rec)
	rec.set_recording_active(true)
	return rec


func _stop(rec: AudioEffectRecord, bus_name: StringName, file: String) -> void:
	rec.set_recording_active(false)
	var wav: AudioStreamWAV = rec.get_recording()
	var bus: int = AudioServer.get_bus_index(bus_name)
	AudioServer.remove_bus_effect(bus, AudioServer.get_bus_effect_count(bus) - 1)
	check(wav != null and wav.save_to_wav(out_dir.path_join(file)) == OK, "recorded " + file)


func _record_sweep(type: String) -> void:
	var e := EngineAudio.new()
	add_child(e)
	e.setup(null, type)
	e.drive(0.0, 1.0, 0.0)
	await wait(1.0)
	var rec: AudioEffectRecord = _start(&"Engine")
	var t: float = 0.0
	while t < 14.0:  # 1 s idle, 6 s up, 1 s hold, 6 s down with closed throttle after the hold
		var r: float = clampf((t - 1.0) / 6.0, 0.0, 1.0) if t < 8.0 else clampf(1.0 - (t - 8.0) / 6.0, 0.0, 1.0)
		e.drive(r, 1.0 if t < 8.0 else 0.0, 0.0)
		await get_tree().process_frame
		t += get_process_delta_time()
	_stop(rec, &"Engine", "sweep_%s.wav" % type)
	# Run through the gears.
	rec = _start(&"Engine")
	for gear: int in 5:
		t = 0.0
		var span: float = 1.2 + gear * 0.5
		while t < span:
			e.drive(lerpf(0.2 if gear == 0 else 0.6, 0.97, t / span), 1.0, 10.0 + gear * 12.0)
			await get_tree().process_frame
			t += get_process_delta_time()
		e.shift()
	_stop(rec, &"Engine", "gears_%s.wav" % type)
	e.queue_free()


func _test_bike() -> void:
	var b := FakeBike.new()
	add_child(b)
	var e := EngineAudio.new()
	b.add_child(e)
	e.setup(b)
	b.rpm01 = 0.7
	b.throttle = 1.0
	b.speed = 50.0
	await wait(1.0)
	b.gear_changed.emit(3)
	check(e._shift > 0.0, "gear_changed signal reaches the engine")
	check(e._level > 0.9 and e.rpm > e._rpm_idle, "engine follows the bike")
	b.state = 2
	await wait(1.0)
	check(e.rpm < e._rpm_idle * 1.1 and e._level < 0.5, "crashed bike drops to idle")
	b.queue_free()
	var pack: Array[Node3D] = []
	for i: int in 7:
		var r := FakeBike.new()
		r.position = Vector3(3, 0, -8.0 * (i + 1))
		r.rpm01 = 0.5
		add_child(r)
		var re := EngineAudio.new()
		r.add_child(re)
		re.setup(r, "", false)
		pack.append(r)
	await wait(1.0)
	var playing: int = 0
	for r: Node3D in pack:
		for p: Node in r.get_child(0).get_children():
			playing += 1 if p.get("playing") else 0
	check(playing <= EngineAudio.FULL_RIVALS * 2 + 2, "rival engines limited (%d loops playing)" % playing)
	for r: Node3D in pack:
		r.queue_free()
	await wait(0.2)


## Siren passing the camera at 60 m/s: pitch must fall as it goes by.
func _record_pass() -> void:
	var car := Node3D.new()
	add_child(car)
	car.position = Vector3(4, 0, -200)
	var siren: AudioStreamPlayer3D = sfx.call("attach_siren", car)
	if siren == null:
		car.queue_free()
		return
	var rec: AudioEffectRecord = _start(&"SFX")
	var before: float = 1.0
	var after: float = 1.0
	while car.position.z < 200.0:
		car.position.z += 60.0 * get_process_delta_time()
		await get_tree().process_frame
		if absf(car.position.z + 100.0) < 5.0:
			before = siren.pitch_scale
		if absf(car.position.z - 100.0) < 5.0:
			after = siren.pitch_scale
	_stop(rec, &"SFX", "siren_pass.wav")
	check(before > 1.1 and after < 0.9, "siren Doppler %.2f -> %.2f" % [before, after])
	car.queue_free()


class FakeTrack extends Node:
	func sample(s: float) -> Transform3D:
		return Transform3D(Basis.IDENTITY, Vector3(0, 0, -s))


class FakeCar extends RefCounted:
	var s: float = 120.0
	var x: float = -2.0
	var mass_kg: float = 1500.0
	func vel() -> float:
		return -20.0


class FakeRider extends Node3D:
	var s: float = 0.0
	var speed: float = 50.0
	var track: Node


class FakeTraffic extends Node:
	var vehicles: Array = []


## One oncoming car must give exactly one pass-by.
func _test_traffic() -> void:
	var rider := FakeRider.new()
	rider.track = FakeTrack.new()
	rider.add_child(rider.track)
	var traffic := FakeTraffic.new()
	var car := FakeCar.new()
	traffic.vehicles.append(car)
	add_child(rider)
	add_child(traffic)
	sfx.call("watch_traffic", traffic, rider)
	var starts: int = 0
	var last: float = -1.0
	for i: int in 180:
		var dt: float = get_process_delta_time()
		rider.s += rider.speed * dt
		car.s += car.vel() * dt
		await get_tree().process_frame
		var at: float = float((sfx.get("_last_start") as Dictionary).get("car_pass", -1.0))
		if at != last:
			starts += 1
			last = at
	check(starts == 1, "one pass-by per car (%d)" % starts)
	rider.queue_free()
	traffic.queue_free()


## Ten seconds of everything at once, to see what reaches the limiter.
func _record_mix() -> void:
	sfx.call("play_ambience", VENUES[0], 0.5)
	music.call("play_race", VENUES[0])
	var e := EngineAudio.new()
	add_child(e)
	e.setup(null, "four")
	var rec: AudioEffectRecord = _start(&"Master")
	var t: float = 0.0
	var hit: float = 1.0
	while t < 12.0:
		e.drive(0.5 + 0.45 * sin(t), 1.0, 30.0 + 3.0 * t, 1.0 if t > 9.0 else 0.0, 1.0 if t > 6.0 and t < 9.0 else 0.0)
		if t > hit:
			hit += 0.8
			sfx.call("play", ["punch", "kick", "pipe", "chain", "crash", "grunt"][randi() % 6], Vector3(2, 0, -4))
		await get_tree().process_frame
		t += get_process_delta_time()
	_stop(rec, &"Master", "mix.wav")
	e.queue_free()
	sfx.call("stop_ambience", 0.1)
	music.call("stop", 0.1)
	await wait(0.5)
