class_name Rival
extends BikeBase
## AI rider. Race calls think(dt) and then step(dt) every fixed tick. It uses the same controls and
## the same physics as the player: throttle, brake, steer and Combat.try_attack().

signal taunt(rival: Rival, line: String)
signal grudge_changed(rival: Rival, value: float)

## skill 0..1 trims mistakes, late braking and planning distance.
const ROSTER: Array[Dictionary] = [
	{"name": "Dutch Marrow", "pace": 0.963, "aggression": 0.70, "skill": 0.72, "weapon": "pipe", "likes": "weapon",
		"lines": ["I had this lane before you had a licence.", "Mind the ditch. It minds you.", "That one was on the house."]},
	{"name": "Sister Voltage", "pace": 0.972, "aggression": 0.45, "skill": 0.90, "weapon": "", "likes": "kick",
		"lines": ["Say something nice to the gravel.", "You blinked first.", "Forgiven. Not forgotten."]},
	{"name": "Pike Odom", "pace": 0.960, "aggression": 0.90, "skill": 0.55, "weapon": "chain", "likes": "weapon",
		"lines": ["Hold still, this is delicate work.", "I came for the money. You are extra.", "Your mirror's loose. So are you."]},
	{"name": "Lacey Quill", "pace": 0.963, "aggression": 0.35, "skill": 0.88, "weapon": "", "likes": "punch",
		"lines": ["I keep a list. You just moved up it.", "Neat trick. Do it slower next time.", "I'll send flowers to the bike."]},
	{"name": "Big Tamsin", "pace": 0.962, "aggression": 0.75, "skill": 0.68, "weapon": "", "likes": "kick",
		"lines": ["Road's wide. I'm wider.", "Lean on me. Go on.", "Was that you, or a bug?"]},
	{"name": "Hollis Crane", "pace": 0.966, "aggression": 0.25, "skill": 0.94, "weapon": "", "likes": "punch",
		"lines": ["Statistically, you should be braking.", "I did warn you. Quietly.", "Eyes on the road, friend."]},
	{"name": "Juno Rask", "pace": 0.965, "aggression": 0.60, "skill": 0.78, "weapon": "", "likes": "punch",
		"lines": ["Race you to the hospital!", "Ha! Again, again!", "You ride like it's a rental."]},
]
const TIER_BIKES: Array[Array] = [
	["plainsman", "pinwheel", "ditchdog"],
	["mudlark", "hairpin", "bellwether"],
	["bellwether", "suzhal", "lightkeeper", "nightjar"],
]
const TIER_SPEED: Array[float] = [52.0, 63.0, 73.0]  ## what a pace of 1.0 means, m/s
const TIER_EASE: Array[float] = [0.975, 0.99, 1.0]  ## rivals go easier on a new career
const PACE_HELP := 0.06
const HELP_RANGE := 150.0
const LANES := 13
const BRAKE_PLAN := 5.8          ## m/s^2 he counts on for traffic; leaning over leaves less than on a straight
## Pace and damage to the player for each setting.
const DIFFICULTY := {"easy": [0.97, 0.7], "normal": [1.0, 1.0], "hard": [1.025, 1.25]}
const COOL_OFF := 25.0           ## seconds for full anger to fade
const GRUDGE_KEPT := 0.85        ## share of a saved grudge that survives to the next race

var profile: Dictionary = {}
var pace: float = 0.95
var aggression: float = 0.5
var skill: float = 0.8
var grudge: float = 0.0          ## toward the player, 0..1; Race saves it
var tier: int = 1
var world_bikes: Array[BikeBase] = []
var traffic: Traffic
var combat: Combat
var player: BikeBase
var race_length: float = 5000.0
var target: BikeBase             ## the rider being fought, if any
var pace_scale: float = 1.0      ## Race sets about 0.96 for the very first race
var difficulty: String = "normal" ## "easy", "normal" or "hard", any case. Set it before setup_ai().
var use_help: bool = true
var may_fight: bool = true

var _rng := RandomNumberGenerator.new()
var _resent: Dictionary = {}     # BikeBase -> 0..1
var _aim_x: float = 2.5
var _aim_v: float = 40.0
var _think_wait: float = 0.0
var _react: float = 0.0          # seconds until he lets the clutch out at the start
var _attack_wait: float = 3.0
var _fight_left: float = 0.0
var _fight_rest: float = 6.0
var _daze: float = 0.0           # seconds of not paying attention
var _daze_in: float = 30.0
var _stuck: float = 0.0
var _bias: float = 0.0           # personal offset from the ideal line
var _solids: Array[Dictionary] = []
var _solids_wait: float = 0.0
var _say_wait: float = 0.0
var _missed: Dictionary = {}     # vehicle id -> true when read late
var _dodge: float = 0.0          # seconds left leaning away from a swing
var _dodge_dir: float = 0.0
var _judged: BikeBase            # the swing already reacted to


## Bike stats for one of the riders, by tier.
static func bike_for(index: int, race_tier: int) -> Dictionary:
	var list: Array = TIER_BIKES[clampi(race_tier - 1, 0, 2)]
	return Bikes.by_id(str(list[index % list.size()]))


## Call after BikeBase.setup() and before the race starts.
func setup_ai(new_profile: Dictionary, race_tier: int, new_grudge: float, seed_value: int) -> void:
	profile = new_profile
	tier = race_tier
	pace = profile.get("pace", 0.95)
	aggression = profile.get("aggression", 0.5)
	skill = profile.get("skill", 0.8)
	# Tempers cool between races. Race saves whatever is left at the end, so a grudge can fall.
	grudge = clampf(new_grudge * GRUDGE_KEPT, 0.0, 1.0)
	weapon = profile.get("weapon", "")
	_rng.seed = seed_value
	pace *= _rng.randf_range(0.985, 1.015)   # nobody has the same day twice
	pace *= float(_level()[0])
	if not is_player:
		pace *= TIER_EASE[clampi(tier - 1, 0, 2)]
	_bias = _rng.randf_range(-0.7, 0.7)
	_fight_rest = _rng.randf_range(6.0, 12.0)
	_daze_in = _rng.randf_range(12.0, 40.0)
	_think_wait = _rng.randf() * 0.1
	_react = 0.10 + 0.35 * fposmod(seed_value * 0.618, 1.0)
	if not was_hit.is_connected(_on_was_hit):
		was_hit.connect(_on_was_hit)


func _level() -> Array:
	return DIFFICULTY.get(difficulty.to_lower(), DIFFICULTY["normal"])


## What Combat multiplies this rider's hits on the player by.
func damage_scale() -> float:
	return float(_level()[1])


func set_world(new_bikes: Array[BikeBase], new_traffic: Traffic, new_combat: Combat, new_player: BikeBase) -> void:
	world_bikes = new_bikes
	traffic = new_traffic
	combat = new_combat
	player = new_player
	race_length = track.length


func think(dt: float) -> void:
	if state != State.RIDING and state != State.AIRBORNE:
		target = null
		throttle = 1.0 if state == State.ON_FOOT else 0.0
		brake = 0.0
		steer = 0.0
		return
	if _react > 0.0:
		_react -= dt
		throttle = 0.0
		return
	for o: BikeBase in _resent.keys():
		_resent[o] = float(_resent[o]) - dt / COOL_OFF
		if _resent[o] <= 0.0:
			_resent.erase(o)
	_attack_wait -= dt
	_fight_rest -= dt
	_say_wait -= dt
	_daze_in -= dt
	if _daze_in <= 0.0:
		_daze = _rng.randf_range(1.0, 2.6) * (1.35 - skill)
		_daze_in = _rng.randf_range(18.0, 45.0)
	_daze = maxf(0.0, _daze - dt)
	_think_wait -= dt
	if _think_wait <= 0.0 and _daze <= 0.0:
		_think_wait = 0.1
		_decide()
	_draft()
	_use_controls(dt)
	_dodge_swings(dt)
	if target != null and may_fight:
		_strike()


# --- Decisions ---------------------------------------------------------------------------------

func _decide() -> void:
	var v: float = _cruise_speed()
	v = minf(v, _bend_speed())
	if may_fight:
		_pick_target()
	var want_x: float = _racing_line()
	if target != null:
		var side: float = _fight_side(target)
		want_x = target.x + side * minf(1.25, _attack_reach() - 0.25)
		# Sit beside them rather than riding straight past.
		v = minf(v, maxf(10.0, target.speed + clampf((target.s - s) * 1.3, -5.0, 9.0)))
	var pick: Array = _choose_lane(want_x, v)
	_aim_x = pick[0]
	_aim_v = pick[1]


func _cruise_speed() -> float:
	var v: float = TIER_SPEED[clampi(tier - 1, 0, 2)] * pace * pace_scale
	if use_help and player != null and s < race_length * 0.8:
		v *= 1.0 + PACE_HELP * clampf((player.s - s) / HELP_RANGE, -1.0, 1.0)
	return minf(v, float(stats.get("top_speed", 52.0)) * (0.98 + 0.02 * slipstream))


## Fastest speed now that still lets the rider slow in time for every bend in view.
func _bend_speed() -> float:
	var brk: float = chassis().brake_hard * lerpf(0.55, 0.70, skill)
	var grip: float = 10.0 * float(stats.get("handling", 1.0)) * lerpf(0.67, 0.84, skill)
	var best: float = INF
	var d: float = 0.0
	var view: float = speed * speed / (2.0 * brk) + 25.0
	while d <= view:
		var k: float = absf(track.curvature(s + d))
		if k > 0.0008:
			var corner: float = grip / (DRIFT * k)
			best = minf(best, sqrt(corner + 2.0 * brk * d))
		d += 8.0
	return best


## Out, in, out, on our own half of the road.
func _racing_line() -> float:
	var hw: float = track.half_width(s)
	var here: float = track.curvature(s + speed * 0.5)
	var later: float = track.curvature(s + speed * 2.6)
	var x_line: float = hw * 0.42 + _bias + here * 330.0 - later * 110.0
	return clampf(x_line, 0.7, hw - 0.8)


func _pick_target() -> void:
	if target != null:
		_fight_left -= 0.1
		var gone: bool = _fight_left <= 0.0 or not target.is_riding() or target.protected \
				or absf(target.s - s) > 18.0 or health < 22.0
		if gone:
			target = null
			_fight_rest = _rng.randf_range(9.0, 18.0) * (1.6 - aggression)
		return
	if health < 40.0 or absf(track.curvature(s + 30.0)) > 0.011 or s < 150.0:
		return
	var best: BikeBase = null
	var best_want: float = 0.0
	for o: BikeBase in world_bikes:
		if o == self or not o.can_be_hit() or absf(o.s - s) > 13.0 or absf(o.x - x) > 7.0:
			continue
		var fresh: float = float(_resent.get(o, 0.0))
		var anger: float = fresh
		if o.is_player:
			anger = maxf(anger, grudge)
			if combat.attackers_on(o) >= Combat.MAX_ON_PLAYER:
				continue
		# A fresh injury overrides the usual pause between fights.
		if _fight_rest > 0.0 and fresh < 0.7:
			continue
		var want: float = aggression * 0.55 + anger * 0.8 + (0.10 if o.is_player else 0.0) - absf(o.s - s) * 0.02
		if want > best_want:
			best_want = want
			best = o
	if best != null and _rng.randf() < best_want * 0.07:
		target = best
		_fight_left = _rng.randf_range(3.0, 6.0) * (0.7 + aggression * 0.6)
		_attack_wait = minf(_attack_wait, _rng.randf_range(0.2, 0.7))


## Stay on the side that shoves the other rider toward trouble.
func _fight_side(o: BikeBase) -> float:
	var side: float = signf(x - o.x) if absf(x - o.x) > 0.4 else (1.0 if o.x < 2.5 else -1.0)
	var hw: float = track.half_width(s)
	if o.x + side * 1.3 > hw - 0.5:
		side = -1.0
	elif o.x + side * 1.3 < 0.5 and o.x < 1.5:
		side = 1.0
	return side


func _attack_reach() -> float:
	if weapon != "":
		return combat.reach_of(weapon)
	return combat.reach_of("kick" if profile.get("likes", "") == "kick" else "punch")


## Scores a fan of positions across the road and returns [x, speed].
func _choose_lane(want_x: float, v: float) -> Array:
	var hw: float = track.half_width(s)
	var view: float = lerpf(4.4, 5.6, skill)
	var ahead: float = maxf(40.0, (speed + 24.0) * view)
	var blind: bool = traffic != null and traffic.is_blind(s, s + ahead)
	var cars: Array[Traffic.Vehicle] = []
	if traffic != null:
		cars = traffic.between(s - 6.0, s + ahead)
	_solids_wait -= 0.1
	if _solids_wait <= 0.0:
		_solids_wait = 0.4
		_solids = []
		for o: Dictionary in track.obstacles_near(s + 30.0, 45.0):
			if not bool(o.get("breakable", false)) and absf(float(o["x"])) - float(o["radius"]) < hw:
				_solids.append(o)
	# Near the limit of a bend there is little left for crossing the road.
	var tight: float = clampf(maxf(absf(track.curvature(s)), absf(track.curvature(s + speed * 1.5))) * speed * speed / 9.0, 0.0, 3.0)
	var cross: float = maxf(1.2, 9.0 * float(stats.get("handling", 1.0)) - absf(track.curvature(s)) * speed * speed * DRIFT)
	var best_x: float = want_x
	var best_cost: float = INF
	var best_v: float = v
	for i: int in LANES + 1:
		var c: float = want_x if i == LANES else lerpf(-hw + 0.7, hw - 0.6, i / float(LANES - 1))
		var cost: float = absf(c - want_x) * 0.55 + absf(c - _aim_x) * 0.25
		if c < 0.4:
			cost += 2.2 + (0.4 - c) * 0.35 + (9.0 if blind else 0.0) + tight * (1.5 + 0.8 * (0.4 - c))
		var v_here: float = v
		for car: Traffic.Vehicle in cars:
			var ds: float = car.s - s
			if car.across != 0:
				# A car on a cross street: judge where it will be when we get there.
				var due: float = (ds - car.half_len) / maxf(speed, 6.0)
				if due > -0.2 and due < view and (car.speed > 0.1 or absf(car.x) < hw + 1.0):
					var miss: float = absf(c - car.x_after(due)) - car.half_wid - 0.9
					if miss < 0.8:
						cost += 40.0 * (1.0 - due / view) + 14.0
						v_here = minf(v_here, sqrt(2.0 * BRAKE_PLAN * maxf(0.0, ds - car.half_len - 5.0)))
				continue
			var room: float = absf(c - car.x) - car.half_wid - 0.35
			var front: float = ds - car.half_len - 1.0
			if front <= 0.0:
				# Beside it now: never move through it, and leave a little air.
				if ds + car.half_len + 1.0 > 0.0:
					if (x - car.x) * (c - car.x) < 0.0:
						cost += 200.0
					elif room < 0.35:
						cost += 40.0 * (0.35 - room)
				continue
			var closing: float = speed - car.vel()
			if closing <= 0.5:
				if room < 0.4 and front < 12.0:
					v_here = minf(v_here, maxf(0.0, car.vel()) + front * 0.3)
				continue
			var t: float = front / closing
			if t > view or (t > 1.9 and _reads_late(car)):
				continue
			var near: float = 1.0 - t / view
			if room < 0.55:
				cost += (0.55 - maxf(room, -1.0)) * (6.0 + 46.0 * near * near)
				if room < 0.15:
					# Would have to slow down for it here.
					var limit: float = sqrt(pow(maxf(0.0, car.vel()), 2.0) + 2.0 * BRAKE_PLAN * maxf(0.0, front - 4.0))
					v_here = minf(v_here, limit)
					if car.dir < 0:
						cost += 30.0 * near + 10.0
			# Is there time to get across before reaching it?
			if (x - car.x) * (c - car.x) < 0.0 or absf(x - car.x) < car.half_wid + 0.5:
				# A heavy bike leans over, crosses and picks itself up again: about 1.4 s for a lane.
				var way: float = absf(c - x - lateral_v * 0.3)
				var need: float = 0.35 + maxf((0.72 if speed > 8.0 else 1.2) * sqrt(way), way / cross)
				if need > t and room >= 0.0:
					cost += 45.0 * clampf(need - t, 0.0, 1.0) + 6.0
					v_here = minf(v_here, sqrt(pow(maxf(0.0, car.vel()), 2.0) + 2.0 * BRAKE_PLAN * maxf(0.0, front - 4.0)))
		for o: Dictionary in _solids:
			var front: float = float(o["s"]) - s
			if front > -1.0 and front < speed * 2.5 and absf(c - float(o["x"])) < float(o["radius"]) + 0.7:
				cost += 45.0
		for o: BikeBase in world_bikes:
			if o == self or o == target:
				continue
			var ds: float = o.s - s
			if ds < -2.0 or ds > 45.0:
				continue
			if o.is_dismounted():
				if absf(c - o.x) < 1.5 or absf(c - o.rider_x) < 1.5:
					cost += 40.0
				continue
			var gap: float = absf(c - o.x)
			if ds < 2.2 and gap < 1.1:
				cost += 7.0 * (1.1 - gap)
			elif gap < 1.0 and speed > o.speed + 0.5:
				var t: float = (ds - 2.0) / (speed - o.speed)
				if t < 3.2:
					cost += 5.0 * (1.0 - t / 3.2) + 0.8
					if t < 1.3:
						v_here = minf(v_here, o.speed + 2.0)
		cost += maxf(0.0, v - v_here) * 0.28
		if cost < best_cost:
			best_cost = cost
			best_x = c
			best_v = v_here
	# Will he really be clear of it by then? If not, he brakes as well as steers.
	for car: Traffic.Vehicle in cars:
		var front: float = car.s - s - car.half_len - 1.0
		var closing: float = speed - car.vel()
		if car.across != 0 or front <= 0.0 or closing <= 0.5 or front > closing * (1.9 if _missed.get(car.get_instance_id(), false) else 2.8):
			continue
		var from: float = x + lateral_v * 0.3
		var can: float = pow(maxf(0.0, front / closing - 0.4) / 0.72, 2.0)
		if absf(from + clampf(best_x - from, -can, can) - car.x) < car.half_wid + 0.6:
			best_v = minf(best_v, sqrt(pow(maxf(0.0, car.vel()), 2.0) + 2.0 * BRAKE_PLAN * maxf(0.0, front - 3.0)))
	return [best_x, best_v]


## A tow from the bike in front, the same one the player gets from Race.
func _draft() -> void:
	set_slipstream(wake_of(self, world_bikes, traffic))


## 0..1 slipstream from the best placed bike ahead. Race should use this for the player too.
## Cars, vans and trucks going the same way tow as well, the bigger the further.
static func wake_of(b: BikeBase, all: Array[BikeBase], cars: Traffic = null) -> float:
	var best: float = 0.0
	if b.speed < 22.0:
		return best
	for o: BikeBase in all:
		var ds: float = o.s - b.s
		if o == b or ds < 2.5 or ds > 22.0 or not o.is_riding() or absf(o.x - b.x) > 1.3:
			continue
		best = maxf(best, (1.0 - ds / 22.0) * (1.0 - absf(o.x - b.x) / 1.3 * 0.6) + 0.25)
	if cars != null:
		for v: Traffic.Vehicle in cars.between(b.s + 1.5, b.s + 32.0):
			if v.dir < 0 or v.across != 0:
				continue
			var gap: float = v.s - v.half_len - b.s
			var reach: float = 8.0 + 6.0 * v.height
			if gap > 1.0 and gap < reach and absf(v.x - b.x) < v.half_wid + 0.3:
				best = maxf(best, (1.0 - gap / reach) + 0.25)
	return minf(best, 1.0)


## Now and then a rider sees a vehicle later than they should. Decided once per vehicle.
func _reads_late(car: Traffic.Vehicle) -> bool:
	var id: int = car.get_instance_id()
	if not _missed.has(id):
		_missed[id] = _rng.randf() < 0.015 + 0.11 * (1.0 - skill)
	return _missed[id]


## Lean away from a swing seen coming. Better riders manage it more often.
func _dodge_swings(dt: float) -> void:
	_dodge -= dt
	if _dodge > 0.0:
		steer = clampf(steer + _dodge_dir * 0.7, -1.0, 1.0)
		return
	var near: BikeBase = null
	for o: BikeBase in world_bikes:
		if o != self and absf(o.s - s) < 2.4 and absf(o.x - x) < 2.6 and combat.is_threatening(o) \
				and (x - o.x) * o.attack_side > 0.0:
			near = o
	if near == null:
		_judged = null
	elif near != _judged:
		_judged = near
		if _rng.randf() < 0.18 + 0.34 * skill:
			_dodge_dir = signf(x - near.x)
			var to: float = x + _dodge_dir * 1.6
			if to < track.half_width(s) - 0.4 and to > -track.half_width(s) + 0.5:
				_dodge = 0.35


# --- Controls ----------------------------------------------------------------------------------

func _use_controls(dt: float) -> void:
	var v01: float = clampf(speed / float(stats.get("top_speed", 52.0)), 0.0, 1.2)
	var reach: float = maxf(1.0, minf(speed * 0.55, lerpf(13.0, 10.0, v01)) * float(stats.get("handling", 1.0)))
	var drift: float = float(track.curvature(s)) * speed * speed * DRIFT
	var urge: float = 2.1 if target == null else 2.4
	var want: float = clampf((_aim_x - x) * urge, -6.5, 6.5)
	var ask: float = clampf((want + drift) / reach, -1.0, 1.0)
	steer = lerpf(steer, ask, 1.0 - exp(-14.0 * dt))
	var gap: float = _aim_v - speed
	if gap < -1.2:
		throttle = 0.0
		brake = clampf(-gap / 4.0, 0.1, 1.0)
	else:
		brake = 0.0
		throttle = clampf(0.72 + gap * 0.5, 0.0, 1.0)
	# Boxed in behind something: creep and work sideways to open road.
	_stuck = _stuck + dt if speed < 3.0 else 0.0
	if _stuck > 1.5:
		throttle = 0.6
		brake = 0.0
		if absf(_aim_x - x) < 0.5:
			steer = 1.0 if x < 0.0 else (-1.0 if x > track.half_width(s) - 1.0 else signf(3.0 - x))
	if _stuck > 0.0 and _stuck < dt * 1.5:
		_think_wait = 0.0


func _strike() -> void:
	if combat.is_attacking(self) or target.h > 1.3:
		return
	var ds: float = absf(target.s - s)
	var dx: float = absf(target.x - x)
	# Snatch a weapon out of the air when the other rider winds up.
	if weapon == "" and target.weapon != "" and combat.is_threatening(target) and ds < 1.7 and dx < 1.5:
		if _rng.randf() < 0.05 * skill:
			combat.try_attack(self, "punch", 1 if target.x > x else -1)
		return
	if _attack_wait > 0.0 or ds > 1.6:
		return
	var kind: String = str(profile.get("likes", "punch"))
	if weapon != "" and _rng.randf() < 0.75:
		kind = weapon
	elif kind == "weapon" or _rng.randf() < 0.25:
		kind = "kick" if _rng.randf() < 0.5 else "punch"
	if _shove_pays(target):
		kind = "kick"
	if dx > combat.reach_of(kind):
		return
	if combat.try_attack(self, kind, 1 if target.x > x else -1):
		if target.is_player:
			grudge = maxf(0.0, grudge - 0.01)   # getting even takes the edge off
		_attack_wait = _rng.randf_range(1.8, 3.6) * (1.5 - aggression * 0.7)
		if target.is_player and _rng.randf() < 0.25:
			say()


## True when a kick would send them into traffic.
func _shove_pays(o: BikeBase) -> bool:
	if traffic == null:
		return false
	var dir: float = signf(o.x - x)
	for car: Traffic.Vehicle in traffic.between(o.s + 4.0, o.s + 60.0):
		var side: float = (car.x - o.x) * dir
		if side > 0.0 and side < 4.0 and o.speed - car.vel() > 10.0:
			return true
	return false


func say() -> void:
	var lines: Array = profile.get("lines", [])
	if _say_wait > 0.0 or lines.is_empty():
		return
	_say_wait = 9.0
	taunt.emit(self, str(lines[_rng.randi() % lines.size()]))


func _on_was_hit(from: BikeBase, _kind: String, damage: float) -> void:
	if from == null:
		return
	_resent[from] = clampf(float(_resent.get(from, 0.0)) + 0.18 + damage * 0.012, 0.0, 1.0)
	if from.is_player:
		grudge = clampf(grudge + 0.04 + damage * 0.003, 0.0, 1.0)
		grudge_changed.emit(self, grudge)
	# A blow takes both hands' worth of attention: no steering plan for a moment.
	_daze = maxf(_daze, 0.25 + damage * 0.03)
	_aim_x = clampf(x + lateral_v * 0.45, -track.half_width(s) + 0.5, track.half_width(s) + 0.4)
	# Hit back, unless too shaken or too calm for it.
	if target == null and health > 30.0 and _rng.randf() < 0.12 + aggression * 0.4:
		target = from
		_fight_left = _rng.randf_range(2.5, 5.0)
		_attack_wait = minf(_attack_wait, _rng.randf_range(0.25, 0.7))
