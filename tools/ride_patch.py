#!/usr/bin/env python3
"""Moves bike_base.gd and rival.gd onto RideModel (scripts/physics/ride_model.gd).

  python3 tools/ride_patch.py --check <project root>    only report whether it fits
  python3 tools/ride_patch.py <project root>            apply

Every match is checked before anything is written. If one fails, neither file changes.
"""
import os
import shutil
import sys

BIKE = "scripts/bike/bike_base.gd"
RIVAL = "scripts/ai/rival.gd"

FIELDS = """var make_visual := true
## Riding model, and what it reports for the bike, camera, sound and HUD.
var ride := RideModel.new()
var ride_state := RideModel.new_state()
var road_view: RideRoad
var ride_detail := true        ## false for riders too far away to see
var bars := 0.0                ## handlebar angle, radians, + right
var slide := 0.0               ## how far the rear has stepped out, radians
var warn := 0.0                ## 0..1, rises before the tyres let go
var bend_warn := 0.0           ## 0..1, too fast for the bend ahead
"""

SETUP = """	rider_name = p_name
	s = p_s
	x = p_x
	ride.setup(stats, ride_detail)
	ride_state = RideModel.new_state(s, x)
	road_view = RideRoad.new(track)
	if track.get("venue") is Dictionary:
		road_view.use_venue(track.get("venue"))
"""

RIDING = '''## The only place riding physics happens, on the ground and in the air. RideModel does the work;
## this copies the bike in, steps it, copies it out and turns events into states and signals.
func integrate(dt: float, thr: float, brk: float, str_in: float) -> void:
	if road_view == null or road_view.track != track:
		road_view = RideRoad.new(track)
	# Combat, traffic and pickups change these between steps.
	var st := ride_state
	st["s"] = s
	st["x"] = x
	st["h"] = h
	st["speed"] = speed
	st["lateral_v"] = lateral_v
	st["lean"] = lean
	st["wobble"] = wobble
	st["shove"] = _shove
	var input := {"throttle": thr, "brake": brk, "steer": str_in, "slipstream": slipstream}
	st = ride.step(st, input, road_view.sample(s, speed), stats, dt)
	ride_state = st
	s = st["s"]
	x = st["x"]
	h = st["h"]
	vh = st["vh"]
	speed = st["speed"]
	lateral_v = st["lateral_v"]
	lean = st["lean"]
	wobble = st["wobble"]
	_shove = st["shove"]
	slip = st["slip"]
	off_road = st["off_road"]
	accel_g = st["accel"]
	rpm01 = st["rpm01"]
	air_time = st["air_time"]
	pitch = st["pitch"]
	bars = st["bars"]
	slide = st["slide"]
	warn = st["warn"]
	bend_warn = st["bend_warn"]
	fork = st["fork"]
	shock = st["shock"]
	slip_front = st["slip_front"]
	slip_rear = st["slip_rear"]
	load_front = st["load_front"]
	gear = st["gear"]
	slipstream = move_toward(slipstream, 0.0, dt * 1.5)
	if st["shifted"]:
		gear_changed.emit(gear)
	if st["launched"] and state == State.RIDING:
		_set_state(State.AIRBORNE)
	if float(st["landed"]) > 0.0:
		if state == State.AIRBORNE:
			_set_state(State.RIDING)
		landed.emit(float(st["landed"]))


'''
RIDING_FROM = "## The only place riding physics happens"
RIDING_TO = "## ---- off the bike"
# What the replaced stretch must still hold, so nothing new is thrown away unnoticed.
RIDING_FUNCS = ["integrate", "_suspend", "_ride", "_update_gearbox", "_check_launch", "_fly"]

REMOUNT = """	bike_spin = 0.0
	gear = 1
	h = 0.0
	vh = 0.0
	ride_state = RideModel.new_state(s, x, speed)
"""

BIKE_EDITS = [
	("var make_visual := true\n", FIELDS),
	("	rider_name = p_name\n	s = p_s\n	x = p_x\n", SETUP),
	("	bike_spin = 0.0\n	gear = 1\n", REMOUNT),
	("var _vy := 0.0                 # vertical world velocity while airborne\n", ""),
	("var _shift := 0.0\n", ""),
	("var _wobble_phase := 0.0\n", ""),
	("var _fork_v := 0.0\n", ""),
	("var _shock_v := 0.0\n", ""),
	("const LAUNCH_G := 9.0          ## crest acceleration (m/s^2) at which the tyres leave the road\n", ""),
	("const MAX_AIR := 0.65          ## after this long the bike is pulled down harder\n", ""),
	("const MAX_SINK := 15.0         ## m/s toward the road, keeps landings on steep hills fair\n", ""),
	("const GEAR_TOP: Array[float] = [0.24, 0.38, 0.53, 0.69, 0.85, 1.04]\n", ""),
	("const GEAR_PULL: Array[float] = [1.12, 1.02, 0.86, 0.71, 0.58, 0.47]\n", ""),
	("const DRIFT := 0.30            ## drift speed = curvature * speed^2 * DRIFT\n", ""),
	("const LEAN_TAU := 0.15\n", ""),
	("const OFF_ROAD_CAP := 0.45     ## of top speed\n", ""),
]
RIVAL_EDITS = [
	# Balance for the new riding: a new career is winnable, and wins are shared around.
	("TIER_EASE: Array[float] = [0.975, 0.99, 1.0]", "TIER_EASE: Array[float] = [0.937, 0.99, 1.0]"),
	('"easy": [0.97, 0.7]', '"easy": [0.945, 0.7]'),
	('"Dutch Marrow", "pace": 0.963', '"Dutch Marrow", "pace": 0.974'),
	('"Sister Voltage", "pace": 0.972', '"Sister Voltage", "pace": 0.946'),
	('"Pike Odom", "pace": 0.960', '"Pike Odom", "pace": 0.980'),
	('"Big Tamsin", "pace": 0.962', '"Big Tamsin", "pace": 0.958'),
	('"Hollis Crane", "pace": 0.966', '"Hollis Crane", "pace": 0.970'),
	('"Juno Rask", "pace": 0.965', '"Juno Rask", "pace": 0.969'),
	("_rng.randf_range(0.985, 1.015)", "_rng.randf_range(0.98, 1.02)"),
	("speed * speed * DRIFT\n", "speed * speed * RideModel.DRIFT\n"),
	('	var brk: float = float(stats.get("brake", 11.0)) * lerpf(0.55, 0.75, skill)\n'
	 '	var grip: float = 10.0 * float(stats.get("handling", 1.0)) * lerpf(0.66, 0.84, skill)\n',
	 '	var wet: float = road_view.wet if road_view != null else 0.0\n'
	 '	var brk: float = ride.brake_accel("asphalt", wet) * lerpf(0.70, 0.88, skill)\n'
	 '	var grip: float = ride.corner_accel("asphalt", wet) * lerpf(0.76, 0.92, skill)\n'),
	("grip / (DRIFT * k)", "grip / k"),
	("sqrt(corner + 2.0 * brk * d))", "sqrt(corner + 2.0 * brk * maxf(0.0, d - speed * 0.30)))"),
	("	var slide: float = maxf(2.5, minf(speed * 0.55, 8.0))\n",
	 "	var across: float = maxf(2.5, ride.steer_reach(speed) * 0.7)\n"),
	("absf(c - x) / slide + 0.25", "absf(c - x) / across + 0.35"),
	('	var v01: float = clampf(speed / float(stats.get("top_speed", 52.0)), 0.0, 1.2)\n'
	 '	var reach: float = maxf(1.0, minf(speed * 0.55, lerpf(13.0, 10.0, v01)) * float(stats.get("handling", 1.0)))\n',
	 '	var reach: float = maxf(1.0, ride.steer_reach(speed))\n'),
]
GONE = ["LAUNCH_G", "MAX_AIR", "MAX_SINK", "GEAR_TOP", "GEAR_PULL", "DRIFT", "LEAN_TAU", "OFF_ROAD_CAP", "_vy", "_shift", "_wobble_phase", "_fork_v", "_shock_v", "_suspend(", "_ride(", "_update_gearbox(",
	"_check_launch(", "_fly("]


def edit(name, text, edits, problems):
	for old, new in edits:
		n = text.count(old)
		if n == 1:
			text = text.replace(old, new)
		else:
			problems.append("%s: found %d times, expected once: %r" % (name, n, old[:90]))
	return text


def patch_bike(text, problems):
	a, b = text.find(RIDING_FROM), text.find(RIDING_TO)
	if text.count(RIDING_FROM) != 1 or text.count(RIDING_TO) != 1 or a > b:
		problems.append("%s: riding section not found" % BIKE)
		return text
	funcs = [l[5:l.index("(")] for l in text[a:b].splitlines() if l.startswith("func ")]
	if funcs != RIDING_FUNCS:
		problems.append("%s: riding section now holds %s, expected %s" % (BIKE, funcs, RIDING_FUNCS))
	text = text[:a] + RIDING + text[b:]
	text = edit(BIKE, text, BIKE_EDITS, problems)
	import re
	for word in GONE:
		if re.search(r"(?<!\w)" + re.escape(word) + ("" if word.endswith("(") else r"\b"), text):
			problems.append("%s: %s is still used outside the riding section" % (BIKE, word))
	return text


def main():
	args = [a for a in sys.argv[1:] if a != "--check"]
	if len(args) != 1:
		sys.exit(__doc__)
	paths = [os.path.join(args[0], BIKE), os.path.join(args[0], RIVAL)]
	before = []
	for p in paths:
		with open(p, encoding="utf-8", newline="") as f:
			before.append(f.read())
	if "RideModel.new(" in before[0]:
		if "ride.corner_accel" in before[1]:
			print("Already applied, nothing to do.")
			return
		sys.exit("bike_base.gd uses RideModel already but rival.gd does not. Nothing written.")
	problems = []
	after = [patch_bike(before[0], problems), edit(RIVAL, before[1], RIVAL_EDITS, problems)]
	if problems:
		sys.exit("Does not fit, nothing written:\n  " + "\n  ".join(problems))
	if "--check" in sys.argv:
		print("Fits both files. Nothing written.")
		return
	temps = [p + ".ride_tmp" for p in paths]
	try:
		for p, t, text in zip(paths, temps, after):
			with open(t, "w", encoding="utf-8", newline="") as f:
				f.write(text)
				f.flush()
				os.fsync(f.fileno())
			shutil.copymode(p, t)
		for p, old in zip(paths, before):        # somebody saved meanwhile: leave their work alone
			with open(p, encoding="utf-8", newline="") as f:
				if f.read() != old:
					sys.exit("%s changed while patching. Nothing written, run it again." % p)
		os.replace(temps[0], paths[0])
		try:
			os.replace(temps[1], paths[1])
		except OSError:
			with open(temps[0], "w", encoding="utf-8", newline="") as f:
				f.write(before[0])
			os.replace(temps[0], paths[0])
			raise
	finally:
		for t in temps:
			if os.path.exists(t):
				os.remove(t)
	print("Applied to:\n  " + "\n  ".join(paths))


main()
