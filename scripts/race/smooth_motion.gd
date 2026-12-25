class_name SmoothMotion
extends RefCounted
## Even movement on displays that 120 physics steps a second do not divide into (144, 100, 75 Hz,
## uncapped). There one frame shows two steps and the next only one, which looks like a stutter.
## Between steps this draws bikes, riders, traffic and camera part of the way from the last step to the
## newest, and puts the exact values back before the next step, so riding and crashes are unchanged.
## Off on 60 and 120 Hz, where every frame already shows the same number of steps.
## Order: before_step(), all steps, after_step(); then draw() once a frame, before anything reads the nodes.

const JUMP := 3.0              ## metres in one step: a reset, not movement
const BIKE: Array[StringName] = [&"s", &"x", &"h", &"lean", &"pitch", &"fork", &"shock", &"steer", &"bike_spin"]
const RIDER: Array[StringName] = [&"rider_s", &"rider_x", &"rider_h", &"rider_heading", &"rider_tumble", &"rider_twist"]
const BIKE_AND_RIDER: Array[StringName] = BIKE + RIDER
const NONE: Array[StringName] = []
const CAMERA: Array[StringName] = [&"fov", &"h_offset", &"v_offset"]

class Thing:
	var node: Node3D
	var keys: Array[StringName] = []
	var was := Transform3D.IDENTITY
	var now := Transform3D.IDENTITY
	var was_v: Array[float] = []
	var now_v: Array[float] = []
	var drawn_v: Array[float] = []
	var off := false             ## rider away from his bike
	var used := 0                ## how many of the keys are drawn: the rider's own only while he is off
	var step := -1

var _things: Dictionary = {}     # node -> Thing
var _step := 0
var _drawn := false


## Puts back what the last step left behind.
func before_step() -> void:
	if not _drawn:
		return
	_drawn = false
	for t: Thing in _things.values():
		if not is_instance_valid(t.node) or not t.node.is_inside_tree():
			continue
		t.node.global_transform = t.now
		for i in t.used:
			if t.node.get(t.keys[i]) == t.drawn_v[i]:      # someone may have moved him on purpose
				t.node.set(t.keys[i], t.now_v[i])


func after_step(bikes: Array, officers: Array, cars: Array, camera: Camera3D) -> void:
	_step += 1
	for group: Array in [bikes, officers]:
		for b: BikeBase in group:
			_note(b, BIKE_AND_RIDER, b.rider_is_off())
	for v: Object in cars:
		if v.node != null:
			_note(v.node, NONE, false)
	if camera != null:
		_note(camera, CAMERA, false)
	for key: Variant in _things.keys():
		if not is_instance_valid(key) or (_things[key] as Thing).step != _step:
			_things.erase(key)


func _note(node: Node3D, keys: Array[StringName], off: bool) -> void:
	var t: Thing = _things.get(node)
	var known := t != null
	if not known:
		t = Thing.new()
		t.node = node
		t.keys = keys
		t.was_v.resize(keys.size())
		t.now_v.resize(keys.size())
		t.drawn_v.resize(keys.size())
		_things[node] = t
	t.step = _step
	t.was = t.now
	t.now = node.global_transform
	for i in keys.size():
		t.was_v[i] = t.now_v[i]
		t.now_v[i] = node.get(keys[i])
	if not known or t.was.origin.distance_squared_to(t.now.origin) > JUMP * JUMP:
		t.was = t.now
		for i in keys.size():
			t.was_v[i] = t.now_v[i]
	elif off and not t.off:            # he leaves the saddle from where the bike was
		for i in RIDER.size():
			t.was_v[BIKE.size() + i] = t.was_v[i] if i < 3 else t.now_v[BIKE.size() + i]
	t.off = off
	t.used = keys.size() if off or keys.size() < BIKE.size() else BIKE.size()


func clear() -> void:
	_things.clear()


## part: how far the clock is between the last step and the next, 0..1.
func draw(part: float) -> void:
	_drawn = true
	for t: Thing in _things.values():
		if not is_instance_valid(t.node) or not t.node.is_inside_tree():
			continue
		t.node.global_transform = t.was.interpolate_with(t.now, part)
		for i in t.used:
			t.node.set(t.keys[i], lerpf(t.was_v[i], t.now_v[i], part) if absf(t.now_v[i] - t.was_v[i]) < JUMP else t.now_v[i])
			t.drawn_v[i] = t.node.get(t.keys[i])     # read back: a camera keeps fewer digits
