#!/usr/bin/env python3
"""Connects ImpactModel, ImpactWorld and CrashRig to the game.

    python3 tools/crash_patch.py            check only: says whether every edit matches
    python3 tools/crash_patch.py --apply    writes, but only if every edit matches exactly once

Optional: --root <project>. Run from anywhere. Files that already carry an edit are reported as such.
"""
import pathlib, sys

EDITS = {
"project.godot": [
('''common/physics_ticks_per_second=120
''', '''common/physics_ticks_per_second=120
3d/physics_engine="Jolt Physics"
'''),
],
"scripts/bike/bike_base.gd": [
('''var make_visual := true
''', '''var make_visual := true
var rig: CrashRig              ## rigid-body crash in progress, null when riding or on the simple tumble
var crash_hit: Dictionary = {} ## ImpactModel result, set just before crash() when there is one
'''),
('''var _remount_len := REMOUNT_TIME
''', '''var _remount_len := REMOUNT_TIME
var _park_from := Vector2.ZERO # (s, x) where the bike lay, and the roadside spot it is taken to
var _park_to := Vector2.INF
'''),
('''	crash_cause = cause
	var side := lateral_v''', '''	crash_cause = cause
	_drop_rig()
	_park_to = Vector2.INF
	if ImpactWorld.current != null:
		rig = ImpactWorld.current.begin(self, impulse, crash_hit, visual.joint_pose() if visual != null else {})
	crash_hit = {}
	var side := lateral_v'''),
('''func bust() -> void:
''', '''func _drop_rig() -> void:
	if rig != null:
		rig.release()
		rig = null


func bust() -> void:
'''),
('''func _tumble(dt: float) -> void:
''', '''func _tumble(dt: float) -> void:
	if rig != null:
		rig.write_to(self)
		rpm01 = lerpf(rpm01, 0.0, 1.0 - exp(-3.0 * dt))
		if rig.phase == CrashRig.Phase.SETTLED:
			_still += dt
			if _still >= LIE_TIME + GET_UP_TIME:
				_park_to = Vector2(rig.result["s"], rig.result["x"])
				foot_dir = 1.0 if s > rider_s else -1.0
				slip = 0.0
				if state == State.BUSTED:
					_ended_body = State.ON_FOOT
				else:
					_set_state(State.ON_FOOT)
		return
'''),
('''	rider_s = s
	rider_x = x
	_set_state(State.REMOUNTING)
''', '''	rider_s = s
	rider_x = x
	_park_from = Vector2(s, x)
	_drop_rig()
	_set_state(State.REMOUNTING)
'''),
('''	rpm01 = lerpf(0.0, 0.25, p)
''', '''	rpm01 = lerpf(0.0, 0.25, p)
	if _park_to.is_finite():       # wheel it out of the lane while climbing on
		var at := _park_from.lerp(_park_to, smoothstep(0.2, 1.0, p))
		s = at.x
		x = at.y
		rider_s = s
		rider_x = x
'''),
('''	var side := 1.0 if x >= 0.0 else -1.0
	var limit: float = float(track.half_width(s)) + float(track.shoulder(s))
	var bike_to''', '''	_drop_rig()
	var side := 1.0 if x >= 0.0 else -1.0
	var limit: float = float(track.half_width(s)) + float(track.shoulder(s))
	var bike_to'''),
],
"scripts/bike/bike_visual.gd": [
('''func _animate_rider(dt: float) -> void:
''', '''## Drawn pose as world transforms, for CrashRig to start from.
func joint_pose() -> Dictionary:
	var out := {}
	if not _fresh:
		for n: String in _joint:
			out[n] = rider_root.global_transform * (_joint[n] as Transform3D)
	return out


## The rider follows the ragdoll, then stands up out of the pose it came to rest in.
func _follow_rig() -> void:
	_run_pose(0.0)
	_pose.toward(_want, 1.0)
	_solve(_pose)
	var root := bike.rider_transform()
	rider_root.global_transform = root
	_last_root = root
	_root_w = 0.0
	var target := {}
	for n: String in _joint:
		target[n] = root * (_joint[n] as Transform3D)
	var world: Dictionary = bike.rig.rise_pose(target, smoothstep(0.0, 1.0, bike.get_up01()))
	var inv := root.affine_inverse()
	for n: String in world:
		_joint[n] = inv * (world[n] as Transform3D)
	if using_glb_rider:
		_drive_skeleton(false)
	else:
		for n: String in _seg:
			(_seg[n] as MeshInstance3D).transform = _joint[n]


func _animate_rider(dt: float) -> void:
	if bike.rig != null and bike.body_state() == BikeBase.State.CRASHED:
		_follow_rig()
		return
'''),
('''		Vector3(0, 0.20 * fall, 0))
''', '''		Vector3(0, 0.20 * fall, 0))
	if down and bike.rig != null and bike.body_state() != BikeBase.State.REMOUNTING:
		_lean.global_transform = bike.rig.bike_transform()   # bodywork, flag pole and lamp all hang from here
'''),
('''func _drive_skeleton() -> void:''', '''func _drive_skeleton(ik := true) -> void:'''),
('''		_solve_arm(i, sh, _pose)
''', '''		if ik:
			_solve_arm(i, sh, _pose)
'''),
('''		_solve_leg(i, hip, _pose)
''', '''		if ik:
			_solve_leg(i, hip, _pose)
'''),
],
"scripts/combat/crash.gd": [
('''func resolve(contact: Dictionary) -> String:
	var closing: float = contact["closing"]
	var overlap: float = contact["overlap"]
	match contact["with"]:
		"vehicle":
			if contact["end_on"] and overlap > 0.22:
				return "crash" if closing > VEHICLE_CRASH else "wobble"
			return "crash" if float(contact["into"]) > 5.5 else "glance"
		"solid":
			return "crash" if closing > SOLID_CRASH and overlap > 0.18 else "glance"
	return "crash" if closing > BIKE_CRASH else "wobble"
''', '''## A knock that is not a crash still unsettles the bike when the contact names it as "bike".
func resolve(contact: Dictionary) -> String:
	var hit: Dictionary = ImpactModel.judge(contact)
	var outcome: String = hit["outcome"]
	_hit = hit if outcome == "crash" else {}
	var b: BikeBase = contact.get("bike")
	if b != null and outcome == "wobble":
		b.wobble = clampf(b.wobble + float(hit["wobble"]) * 0.5, 0.0, 1.2)
	return outcome
'''),
('''	b.crash(impulse, cause)
''', '''	if not _hit.is_empty():
		b.crash_hit = ImpactModel.mirrored(_hit) if impulse.x < 0.0 else _hit
		_hit = {}
	b.crash(impulse, cause)
'''),
('''var _smashed: Dictionary = {}   # broken post key -> true
''', '''var _smashed: Dictionary = {}   # broken post key -> true
var _hit: Dictionary = {}       # what resolve() found, until start_crash() uses it
'''),
('''		var outcome: String = resolve({"with": "vehicle", "end_on": end_on,''',
 '''		var outcome: String = resolve({"with": "vehicle", "bike": b, "ahead": signf(ds) if ds != 0.0 else 1.0, "end_on": end_on,'''),
('''		if resolve({"with": "solid", "end_on": true,''', '''		if resolve({"with": "solid", "bike": b, "end_on": true,'''),
('''		if resolve({"with": "bike", "end_on": true,''', '''		if resolve({"with": "bike", "bike": rear, "end_on": true,'''),
('''			_smashed[key] = true
			b.speed *= 0.86
''', '''			_smashed[key] = true
			var iw: ImpactWorld = ImpactWorld.current
			if iw != null and not iw.smash(o, frame.basis * Vector3(b.lateral_v, 0.0, -b.speed)):
				continue            # a sliding bike already knocked it down
			var snap: Dictionary = ImpactModel.resolve(ImpactModel.bike(b.speed, b.lateral_v, 0.0, float(b.stats.get("mass", 180.0))),
					ImpactModel.prop(o), {"normal": Vector3(side * 0.2, 0.0, 1.0)})
			b.speed = maxf(0.0, b.speed - (snap["dv_a"] as Vector3).z)
			b.wobble = clampf(b.wobble + float(snap["wobble"]) * 0.6, 0.0, 1.2)
'''),
],
"scripts/combat/combat.gd": [
('''	# A heavier bike hits harder and is moved less.
	var mass: float = clampf(float(a.stats.get("mass", 180.0)) / float(v.stats.get("mass", 180.0)), 0.75, 1.35)
''', ''),
('''	v.hit(dmg, dir * float(m["push"]) * mass, a, w.kind)
''', '''	# A heavier bike hits harder and is moved less; the attacker feels some of it back.
	var shove: Dictionary = ImpactModel.hit_push(w.kind, dir, float(a.stats.get("mass", 180.0)),
			float(v.stats.get("mass", 180.0)), 1.0 - absf(v.s - a.s) / REACH_S, v.state == BikeBase.State.AIRBORNE)
	v.wobble = minf(1.2, v.wobble + float(shove["wobble"]))
	v.hit(dmg, shove["push"], a, w.kind)
	a.lateral_v += float(shove["recoil"])
'''),
],
"scripts/race/race.gd": [
('''var police: Police
''', '''var police: Police
var impacts: ImpactWorld
'''),
('''	crashes.setup(track, bikes, traffic, combat)
''', '''	crashes.setup(track, bikes, traffic, combat)
	impacts = ImpactWorld.new()
	add_child(impacts)
	impacts.setup(track, traffic)
	impacts.contact.connect(func(kind: String, pos: Vector3, normal: Vector3, strength: float, velocity: Vector3) -> void:
		Fx.spawn(StringName(kind), pos, normal, strength, velocity)
		if kind == "scrape" and strength > 0.25:
			Fx.scrape_mark(pos, normal, velocity, 0.6, strength))
'''),
],
}


def main() -> int:
    args = sys.argv[1:]
    root = pathlib.Path(args[args.index("--root") + 1]) if "--root" in args else pathlib.Path(__file__).resolve().parent.parent
    out, bad = {}, 0
    for name, edits in EDITS.items():
        path = root / name
        if not path.exists():
            print(f"MISSING {name}"); bad += 1; continue
        text = path.read_text()
        for i, (old, new) in enumerate(edits, 1):
            n = text.count(old)
            if new and new in text:
                print(f"ALREADY {name} edit {i}"); bad += 1
            elif n != 1:
                print(f"NO MATCH {name} edit {i}: found {n} times: {old.strip().splitlines()[0][:90]!r}"); bad += 1
            else:
                text = text.replace(old, new)
        out[path] = text
    if bad:
        print(f"{bad} problem(s): nothing written."); return 1
    if "--apply" not in args:
        print("Every edit matches. Nothing written; add --apply to write."); return 0
    for path, text in out.items():
        path.write_text(text)
    print(f"Wrote {len(out)} files."); return 0


sys.exit(main())
