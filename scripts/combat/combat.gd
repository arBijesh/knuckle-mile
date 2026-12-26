class_name Combat
extends Node
## Melee between riders: swings, reach, side choice, steals and weapon pickups.
## Race calls setup() once, then tick(dt) every fixed step after the bikes have moved.

signal landed(attacker: BikeBase, victim: BikeBase, kind: String, pos: Vector3)
signal swung(attacker: BikeBase, kind: String, side: int)
## A rival starts a blow at the player. windup: seconds until it can land.
signal threat(attacker: BikeBase, kind: String, windup: float, active: float)
signal missed(attacker: BikeBase, kind: String)
signal weapon_stolen(thief: BikeBase, from: BikeBase, weapon: String)
signal weapon_picked(bike: BikeBase, weapon: String)
signal weapon_dropped(bike: BikeBase, weapon: String, pos: Vector3)
signal hit_stop(seconds: float, pos: Vector3)
signal shake(strength: float, pos: Vector3)
## Fed to Fx.spawn(kind, pos, normal, strength).
signal impact(kind: String, pos: Vector3, normal: Vector3, strength: float)

## Windup, active, cooldown in seconds. reach is centre to centre across the road.
const MOVES := {
	"punch": {"windup": 0.10, "active": 0.12, "cool": 0.35, "reach": 1.5, "damage": 8.0, "push": 0.6, "heavy": false},
	"kick": {"windup": 0.18, "active": 0.12, "cool": 0.60, "reach": 1.8, "damage": 6.0, "push": 1.3, "heavy": false},
	"pipe": {"windup": 0.22, "active": 0.15, "cool": 0.70, "reach": 2.1, "damage": 16.0, "push": 1.0, "heavy": true},
	"chain": {"windup": 0.22, "active": 0.15, "cool": 0.70, "reach": 2.1, "damage": 16.0, "push": 0.9, "heavy": true},
}
const REACH_S := 1.9            ## along the road, centre to centre
const RIVAL_WINDUP := 0.45       ## long enough to see it coming; same number in bike_visual.gd
const MAX_ON_PLAYER := 2        ## rivals allowed to swing at the player together
const GRAB_RADIUS := 1.3
const MAX_PICKUPS := 14
const REGEN_DELAY := 4.0
const REGEN_RATE := 6.0
const LIGHT_STOP := 0.06
## The player's blows are more forgiving. The extra time comes out of the cooldown, so the animation still fits.
const PLAYER_REACH := 0.35
const PLAYER_REACH_S := 0.6
const PLAYER_ACTIVE := 0.10
const PLAYER_KICK_PUSH := 1.2
const HEAVY_STOP := 0.11
const ALONGSIDE_BLEND := 0.25
## A kick throws the whole bike over and back. Only the lean: how far he is pushed stays with MOVES.
const ROCK := 10.5              ## rad/s at the moment of the kick
const ROCK_PLAYER := 0.6        ## share for the player, who has to look at the road
const ROCK_SWING := 0.75        ## seconds for one swing over and back
const ROCK_FADE := 0.32
const ROCK_WOBBLE := 0.80      ## a boot hardly moves 250 kg sideways, but it makes the bike shake: he cannot steer or pull well
const SHAKEN := 0.40           ## a rival who still shakes this much from the last kicks is kicked off by the next
const ROCK_MAX := 0.95

class Swing:
	var kind: String
	var side: int
	var t: float = 0.0
	var windup: float
	var active: float
	var cool: float
	var hit: bool = false
	var reported: bool = false
	var target: BikeBase
	func total() -> float:
		return windup + active + cool

class Pickup:
	var s: float
	var x: float
	var weapon: String
	var node: Node3D
	var age: float = 0.0
	var from: BikeBase

var bikes: Array[BikeBase] = []
var track: Node3D
var rival_damage: float = 1.0   ## 0.6 in the first race
var pickups: Array[Pickup] = []
var stats: Dictionary = {"swings": 0, "hits": 0, "steals": 0, "pickups": 0}
var _swings: Dictionary = {}    # BikeBase -> Swing
var _rocked: Dictionary = {}    # BikeBase -> [seconds, signed strength]
var _since_hit: Dictionary = {} # BikeBase -> seconds


func setup(new_bikes: Array[BikeBase], new_track: Node3D, first_race: bool = false) -> void:
	bikes = new_bikes.duplicate()   # officers join this list but not the race order
	track = new_track
	rival_damage = 0.6 if first_race else 1.0


func add_bike(b: BikeBase) -> void:
	if not bikes.has(b):
		bikes.append(b)


## Lay weapons on the road, one every gap metres. rng keeps a race repeatable.
func scatter_pickups(length_m: float, rng: RandomNumberGenerator, gap: float = 900.0) -> void:
	var s: float = 500.0
	while s < length_m - 500.0:
		_spawn_pickup("pipe" if rng.randf() < 0.55 else "chain", s, rng.randf_range(0.8, 4.8) * RoadTrack.KEEP, null)
		s += gap * rng.randf_range(0.75, 1.25)


func is_attacking(b: BikeBase) -> bool:
	return _swings.has(b)


## True while the swing can still be answered (windup or active part).
func is_threatening(b: BikeBase) -> bool:
	if not _swings.has(b):
		return false
	var w: Swing = _swings[b]
	return w.t < w.windup + w.active


func attackers_on(victim: BikeBase) -> int:
	var n: int = 0
	for b: BikeBase in _swings:
		if (_swings[b] as Swing).target == victim:
			n += 1
	return n


func reach_of(kind: String) -> float:
	return float(MOVES[kind]["reach"]) if MOVES.has(kind) else 0.0


## Would a punch thrown now take this rider's weapon before his blow is over?
func can_grab(b: BikeBase, from: BikeBase) -> bool:
	return b.weapon == "" and not _swings.has(b) and from.weapon != "" and is_threatening(from) \
			and (_swings[from] as Swing).kind == from.weapon and absf(from.x - b.x) <= float(MOVES["punch"]["reach"]) + PLAYER_REACH


## kind is "punch", "kick", "pipe", "chain" or "weapon" (whatever is in hand, else a punch).
func try_attack(attacker: BikeBase, kind: String, side: int = 0) -> bool:
	if attacker == null or _swings.has(attacker):
		return false
	if attacker.state != BikeBase.State.RIDING and attacker.state != BikeBase.State.AIRBORNE:
		return false
	if kind == "weapon":
		kind = attacker.weapon if attacker.weapon != "" else "punch"
	if not MOVES.has(kind):
		return false
	if (kind == "pipe" or kind == "chain") and attacker.weapon != kind:
		return false
	# Somebody who can be hit always comes before somebody who is merely close.
	var target: BikeBase = _nearest(attacker, side, MOVES[kind]["reach"], REACH_S)
	if target == null:
		target = _nearest(attacker, side, 3.4, 5.0)
	if side == 0:
		side = int(RoadTrack.KEEP)       # nobody near: toward the edge of the road
		if target != null:
			side = 1 if target.x >= attacker.x else -1
		elif absf(attacker.steer) > 0.1:
			side = 1 if attacker.steer > 0.0 else -1
	if target != null and target.is_player and not attacker.is_player \
			and attackers_on(target) >= MAX_ON_PLAYER:
		return false
	var m: Dictionary = MOVES[kind]
	var w := Swing.new()
	w.kind = kind
	w.side = side
	w.windup = m["windup"] if attacker.is_player else maxf(m["windup"], RIVAL_WINDUP)
	w.active = m["active"]
	w.cool = m["cool"]
	w.target = target
	_swings[attacker] = w
	attacker.attack_anim = kind
	attacker.attack_side = side
	attacker.attack_t = 0.0
	stats["swings"] += 1
	swung.emit(attacker, kind, side)
	if target != null and target.is_player and not attacker.is_player:
		threat.emit(attacker, kind, w.windup, w.active)
	return true


func tick(dt: float) -> void:
	for b: BikeBase in _swings.keys():
		if not _swings.has(b):
			continue    # disarmed or knocked down earlier in this loop
		var w: Swing = _swings[b]
		if not is_instance_valid(b) or not _riding(b):
			_end_swing(b)
			continue
		w.t += dt
		b.attack_t = clampf(w.t / w.total(), 0.0, 1.0)
		var until: float = w.windup + w.active + (PLAYER_ACTIVE if b.is_player else 0.0)
		if not w.hit and w.t >= w.windup and w.t < until:
			_resolve(b, w)
		elif not w.hit and not w.reported and w.t >= until:
			w.reported = true
			missed.emit(b, w.kind)
		if w.t >= w.total():
			_end_swing(b)
	_tick_rock(dt)
	_tick_health(dt)
	_tick_alongside(dt)
	_tick_pickups(dt)


## Call when a rider goes down: an armed rider lets go of the weapon.
func drop_weapon(b: BikeBase) -> void:
	_end_swing(b)
	if b.weapon == "":
		return
	var w: String = b.weapon
	b.weapon = ""
	_spawn_pickup(w, b.s, b.x, b)
	weapon_dropped.emit(b, w, b.global_position)


func _riding(b: BikeBase) -> bool:
	return b.state == BikeBase.State.RIDING or b.state == BikeBase.State.AIRBORNE


func _end_swing(b: BikeBase) -> void:
	_swings.erase(b)
	if is_instance_valid(b):
		b.attack_anim = ""
		b.attack_t = 0.0


func _nearest(a: BikeBase, side: int, reach_x: float, reach_s: float) -> BikeBase:
	var best: BikeBase = null
	var best_d: float = INF
	for o: BikeBase in bikes:
		if o == a or not _riding(o) or o.protected:
			continue
		var ds: float = o.s - a.s
		var dx: float = o.x - a.x
		if absf(ds) > reach_s or absf(dx) > reach_x or absf(o.h - a.h) > 1.3:
			continue
		if side != 0 and dx * side < -0.25:
			continue
		var d: float = absf(dx) + absf(ds) * 0.7
		if d < best_d:
			best_d = d
			best = o
	return best


func _resolve(a: BikeBase, w: Swing) -> void:
	var m: Dictionary = MOVES[w.kind]
	var v: BikeBase = _nearest(a, w.side, float(m["reach"]) + (PLAYER_REACH if a.is_player else 0.0),
			REACH_S + (PLAYER_REACH_S if a.is_player else 0.0))
	if v == null:
		return
	w.hit = true
	# A punch that lands while the other rider is still swinging a weapon takes it from them.
	if w.kind == "punch" and a.weapon == "" and v.weapon != "" and is_threatening(v) \
			and (_swings[v] as Swing).kind == v.weapon and (v.x - a.x) * (_swings[v] as Swing).side <= 0.3:
		var got: String = v.weapon
		v.weapon = ""
		a.weapon = got
		_end_swing(v)
		stats["steals"] += 1
		weapon_stolen.emit(a, v, got)
		hit_stop.emit(LIGHT_STOP, (a.global_position + v.global_position) * 0.5)
		return
	var dmg: float = m["damage"]
	if not a.is_player:
		dmg *= rival_damage
		if v.is_player and a is Rival:
			dmg *= (a as Rival).damage_scale()
	var heavy: bool = m["heavy"]
	# A heavier bike hits harder and is moved less.
	var mass: float = clampf(float(a.stats.get("mass", 180.0)) / float(v.stats.get("mass", 180.0)), 0.75, 1.35)
	var dir: float = signf(v.x - a.x) if absf(v.x - a.x) > 0.05 else float(w.side)
	var pos: Vector3 = (a.global_position + v.global_position) * 0.5 + Vector3.UP * (0.8 if w.kind == "kick" else 1.1)
	var normal: Vector3 = (v.global_position - a.global_position).normalized()
	_since_hit[v] = 0.0
	stats["hits"] += 1
	# Announced first so that a knockdown caused by this hit is credited to it.
	landed.emit(a, v, w.kind, pos)
	var push: float = float(m["push"]) * (PLAYER_KICK_PUSH if a.is_player and w.kind == "kick" else 1.0)
	var shaking: bool = a.is_player and w.kind == "kick" and v.wobble > SHAKEN and v.off_road < 0.1
	v.hit(dmg, dir * push * mass, a, w.kind)
	if shaking:
		v.crash(Vector3(dir * 2.5, 1.5, 0.0), "knocked_off")
	if w.kind == "kick" and v.state == BikeBase.State.RIDING:
		v.wobble = minf(1.2, v.wobble + ROCK_WOBBLE * (ROCK_PLAYER if v.is_player else 1.0))
		_rocked[v] = [0.0, dir * ROCK * mass * (ROCK_PLAYER if v.is_player else 1.0)]
	impact.emit("bump" if heavy else "hit", pos, normal, clampf(dmg / 16.0, 0.2, 1.0))
	hit_stop.emit(HEAVY_STOP if heavy else LIGHT_STOP, pos)
	shake.emit(0.8 if heavy else 0.45, pos)


## The bike's own steering keeps pulling the lean back, so this only has to push.
func _tick_rock(dt: float) -> void:
	for b: Variant in _rocked.keys():
		var r: Array = _rocked[b]
		r[0] += dt
		if not is_instance_valid(b) or b.state != BikeBase.State.RIDING or r[0] > ROCK_SWING * 1.5:
			_rocked.erase(b)
			continue
		var push: float = r[1] * cos(TAU * r[0] / ROCK_SWING) * exp(-r[0] / ROCK_FADE)
		b.lean = clampf(b.lean + push * dt, minf(-ROCK_MAX, b.lean), maxf(ROCK_MAX, b.lean))


func _tick_health(dt: float) -> void:
	for b: BikeBase in bikes:
		var t: float = float(_since_hit.get(b, 99.0)) + dt
		_since_hit[b] = t
		if t > REGEN_DELAY and _riding(b) and b.health < 100.0:
			b.health = minf(100.0, b.health + REGEN_RATE * dt)


## Riders side by side drift toward the same speed so that a fight can happen.
## Any throttle or brake from the player breaks it at once.
func _tick_alongside(dt: float) -> void:
	for a: BikeBase in bikes:
		if a.state != BikeBase.State.RIDING:
			continue
		# Until his blow has landed the player stays level with his man, even on the throttle.
		var reaching: bool = a.is_player and _swings.has(a) and not (_swings[a] as Swing).hit and not (_swings[a] as Swing).reported
		if a.is_player and (a.brake > 0.1 or (a.throttle > 0.1 and not reaching)):
			continue
		if not a.is_player and not _swings.has(a):
			continue
		var o: BikeBase = _nearest(a, 0, 2.6, 2.5)
		if o != null and absf(o.speed - a.speed) < 8.0:
			a.speed += (o.speed - a.speed) * (1.0 - pow(1.0 - (0.6 if reaching else ALONGSIDE_BLEND), dt * 10.0))


func _tick_pickups(dt: float) -> void:
	for i: int in range(pickups.size() - 1, -1, -1):
		var p: Pickup = pickups[i]
		p.age += dt
		for b: BikeBase in bikes:
			if b.weapon != "" or b.state != BikeBase.State.RIDING or (b == p.from and p.age < 8.0):
				continue
			# The window along the road covers one step of travel at top speed.
			if absf(b.s - p.s) < GRAB_RADIUS + b.speed * dt and absf(b.x - p.x) < GRAB_RADIUS:
				b.weapon = p.weapon
				stats["pickups"] += 1
				weapon_picked.emit(b, p.weapon)
				_remove_pickup(i)
				break


func _remove_pickup(i: int) -> void:
	if is_instance_valid(pickups[i].node):
		pickups[i].node.queue_free()
	pickups.remove_at(i)


func _spawn_pickup(weapon: String, s: float, x: float, from: BikeBase) -> void:
	if pickups.size() >= MAX_PICKUPS:
		_remove_pickup(0)
	var p := Pickup.new()
	p.weapon = weapon
	p.s = s
	p.x = x
	p.from = from
	p.node = _pickup_mesh(weapon)
	add_child(p.node)
	if track != null:
		var f: Transform3D = track.sample(s)
		p.node.global_transform = f.translated_local(Vector3(x, 0.06, 0.0)).rotated_local(Vector3.UP, x * 1.7)
	pickups.append(p)


func _pickup_mesh(weapon: String) -> Node3D:
	var root := Node3D.new()
	var mat := StandardMaterial3D.new()
	mat.metallic = 0.9
	mat.roughness = 0.38
	mat.albedo_color = Color(0.62, 0.60, 0.56) if weapon == "pipe" else Color(0.42, 0.43, 0.46)
	mat.rim_enabled = true
	mat.rim = 0.6
	if weapon == "pipe":
		var c := CylinderMesh.new()
		c.top_radius = 0.028
		c.bottom_radius = 0.028
		c.height = 0.8
		c.material = mat
		var mi := MeshInstance3D.new()
		mi.mesh = c
		mi.rotation.z = PI * 0.5
		root.add_child(mi)
		return root
	var link := TorusMesh.new()
	link.inner_radius = 0.018
	link.outer_radius = 0.034
	link.rings = 12
	link.ring_segments = 6
	link.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = link
	mm.instance_count = 18
	for i: int in 18:
		var b := Basis(Vector3.RIGHT, PI * 0.5 if i % 2 == 0 else 0.0)
		mm.set_instance_transform(i, Transform3D(b, Vector3((i - 9) * 0.045, 0.0, sin(i * 0.7) * 0.09)))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	root.add_child(mmi)
	return root
