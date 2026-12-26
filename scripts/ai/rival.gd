class_name Rival
extends BikeBase
## AI rider. Race calls think(dt) and then step(dt) every fixed tick. It uses the same controls and
## the same physics as the player: throttle, brake, steer and Combat.try_attack().

signal taunt(rival: Rival, line: String)
signal grudge_changed(rival: Rival, value: float)

## skill 0..1 trims mistakes, late braking and planning distance.
## body picks the figure and the voice, voice is the pitch of that voice. Never guess them from the name.
const ROSTER: Array[Dictionary] = [
	{"name": "Lorry Mani", "body": "male", "voice": 1.023, "pace": 0.963, "aggression": 0.70, "skill": 0.72, "weapon": "pipe", "likes": "weapon",
		"lines": ["Sound horn, thambi. Then move over.", "I have parked bigger things than you.", "No hurry. The ditch is open all day."]},
	{"name": "Current Kala", "body": "female", "voice": 0.956, "pace": 0.972, "aggression": 0.45, "skill": 0.90, "weapon": "", "likes": "kick",
		"lines": ["Power cut! That was your turn.", "Mind the loose wire.", "I charge by the unit."]},
	{"name": "Soda Kathir", "body": "male", "voice": 1.023, "pace": 0.960, "aggression": 0.90, "skill": 0.55, "weapon": "chain", "likes": "weapon",
		"lines": ["Shake well before falling.", "One goli soda, extra fizz, on you.", "Your mirror is loose, machan. So are you."]},
	{"name": "Nila Vaani", "body": "female", "voice": 1.058, "pace": 0.963, "aggression": 0.35, "skill": 0.88, "weapon": "", "likes": "punch",
		"lines": ["You are listening to Nila. Do stay down.", "I keep a list. You just moved up it.", "Nice try, nanba. Slower next time."]},
	{"name": "Periya Ponni", "body": "female", "voice": 0.958, "pace": 0.962, "aggression": 0.75, "skill": 0.68, "weapon": "", "likes": "kick",
		"lines": ["Road is wide. I am wider.", "Lean on me, kanna. Go on.", "Was that you, or a kosu?"]},
	{"name": "Kanakku Master", "body": "male", "voice": 0.941, "pace": 0.966, "aggression": 0.25, "skill": 0.94, "weapon": "", "likes": "punch",
		"lines": ["Homework: learn to brake.", "Kanakku sariya? You still owe me one.", "Eyes on the road. I am cutting marks."]},
	{"name": "Idi Yazhini", "body": "female", "voice": 1.034, "pace": 0.965, "aggression": 0.60, "skill": 0.78, "weapon": "", "likes": "punch",
		"lines": ["Idi means thunder. You were told.", "Ha! Innum onnu! One more!", "You ride like it is your uncle's bike."]},
]
## The player wears the same suit as ever; "grunt" gives him another voice than the body's.
const PLAYER := {"name": "You", "body": "female", "grunt": "male", "voice": 1.058}
const NOBODY := {"name": "", "body": "male", "voice": 1.0}
const TIER_BIKES: Array[Array] = [
	["plainsman", "pinwheel", "ditchdog"],
	["mudlark", "hairpin", "bellwether"],
	["bellwether", "suzhal", "lightkeeper", "nightjar"],
]
const TIER_SPEED: Array[float] = [52.0, 63.0, 73.0]  ## what a pace of 1.0 means, m/s
const TIER_EASE: Array[float] = [0.955, 0.965, 0.985]  ## rivals go easier on a new career, and leave room for a fall
const PACE_HELP := 0.06
const HELP_RANGE := 150.0
const LANES := 13
const FEEL_EVERY := 1.0 / 30.0   ## seconds; see _feel()
const AHEAD_STEP := 0.1          ## seconds
const FEEL_STEPS := 10
const PLAN_STEPS := 26
const FEEL_TRY := 2.0            ## metres
const URGE := 2.2                ## m/s across the road for each metre off the line
const SIDE_AIR := 0.8            ## metres from the middle of the bike to the side of a vehicle, 0.32 would touch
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
var _aim_x: float = 2.5 * RoadTrack.KEEP
var _aim_v: float = 40.0
var _think_wait: float = 0.0
var _lead: float = 0.0           # metres beside his line that he steers for, see _feel()
var _feel_wait: float = 0.0
var _bends := PackedFloat32Array()   # what he looks ahead with, see _look_ahead()
var _tips := PackedFloat32Array()
var _path := PackedFloat32Array()
var _reach: float = 1.0
var _quick: float = 8.0
var _response: float = 4.0
var _give: float = 10.0
var _costs := PackedFloat32Array()   # one for every place across the road he may choose
var _speeds := PackedFloat32Array()
var _car_x := PackedFloat32Array()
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


## Who a rider or officer is by the name on screen: body, voice and, where it differs, grunt.
static func person(rider: String) -> Dictionary:
	for p: Dictionary in ROSTER + Police.CREW + ([PLAYER] as Array[Dictionary]):
		if p["name"] == rider:
			return p
	return NOBODY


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
	_feel_wait = _rng.randf() * FEEL_EVERY
	_bends.resize(PLAN_STEPS)
	_tips.resize(PLAN_STEPS)
	_path.resize(PLAN_STEPS)
	_costs.resize(LANES + 1)
	_speeds.resize(LANES + 1)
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
	if _daze_in <= 0.0 and traffic != null and not traffic.between(s, s + speed * 3.5).is_empty():
		_daze_in = 1.0                 # nobody dreams right behind a car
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
	var x_line: float = (hw * 0.42 + _bias) * RoadTrack.KEEP + here * 330.0 - later * 110.0
	return clampf(x_line * RoadTrack.KEEP, 0.7, hw - 0.8) * RoadTrack.KEEP


func _pick_target() -> void:
	if target != null:
		_fight_left -= 0.1
		var gone: bool = _fight_left <= 0.0 or not _free_beside(target.x) or not target.is_riding() or target.protected \
				or absf(target.s - s) > 18.0 or health < 22.0
		if gone:
			# Traffic only parts them: he comes back for more soon after.
			_fight_rest = _rng.randf_range(9.0, 18.0) * (1.6 - aggression) if _fight_left <= 0.0 else _rng.randf_range(2.0, 5.0)
			target = null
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
	# Counted from the centre line toward the edge of our own half, whichever half that is.
	var out: float = o.x * RoadTrack.KEEP
	var side: float = signf(x - o.x) * RoadTrack.KEEP if absf(x - o.x) > 0.4 else (1.0 if out < 2.5 else -1.0)
	var hw: float = track.half_width(s)
	if out + side * 1.3 > hw - 0.5:
		side = -1.0
	elif out + side * 1.3 < 0.5 and out < 1.5:
		side = 1.0
	return side * RoadTrack.KEEP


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
	if _car_x.size() < cars.size():
		_car_x.resize(cars.size())
	for q: int in cars.size():       # where each will be when he gets there
		var car: Traffic.Vehicle = cars[q]
		_car_x[q] = car.x
		if car.across == 0 and speed - car.vel() > 0.5:
			_car_x[q] = traffic.x_ahead(car, clampf((car.s - s) / (speed - car.vel()), 0.0, view))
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
	# The tyres that hold him in a bend have less left for the brakes.
	var bent: float = clampf(maxf(absf(track.curvature(s)), absf(track.curvature(s + speed))) * speed * speed * DRIFT / _reach, 0.0, 1.0)
	var stop: float = chassis().brake_hard * lerpf(0.80, 0.55, bent)
	# In a bend, cars that come the other way show themselves late.
	var hidden: float = maxf(absf(track.curvature(s + speed * 0.7)), absf(track.curvature(s + speed * 1.6)))
	if hidden > 0.0005 and sqrt(8.0 * (hw + 3.0) / hidden) < (speed + 21.0) * 2.4:
		blind = true
	for i: int in LANES + 1:
		var c: float = want_x if i == LANES else _place(i, hw)
		var cost: float = absf(c - want_x) * 0.55 + absf(c - _aim_x) * 0.25
		var wrong: float = 0.4 - c * RoadTrack.KEEP      # metres into the half of those who come the other way
		if wrong > 0.0:
			cost += 2.2 + wrong * 0.35 + (9.0 if blind else 0.0) + tight * (1.5 + 0.8 * wrong)
		var v_here: float = v
		for q: int in cars.size():
			var car: Traffic.Vehicle = cars[q]
			var car_x: float = _car_x[q]
			var ds: float = car.s - s
			if car.across != 0:
				# A car on a cross street: judge where it will be when we get there.
				var due: float = (ds - car.half_len) / maxf(speed, 6.0)
				if due > -0.2 and due < view and (car.speed > 0.1 or absf(car.x) < hw + 1.0):
					var miss: float = absf(c - car.x_after(due)) - car.half_wid - 0.9
					if miss < 0.8:
						cost += 40.0 * (1.0 - due / view) + 14.0
						v_here = minf(v_here, sqrt(2.0 * stop * maxf(0.0, ds - car.half_len - 5.0)))
				continue
			var room: float = absf(c - car_x) - car.half_wid - 0.35
			var front: float = ds - car.half_len - 1.0
			if front <= 0.0:
				# Beside it now: never move through it, and leave a little air.
				if ds + car.half_len + 1.0 > 0.0:
					if (x - car_x) * (c - car_x) < 0.0:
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
			if t > view or (t > _late(closing) and _reads_late(car)):
				continue
			var near: float = 1.0 - t / view
			if room < 0.55:
				cost += (0.55 - maxf(room, -1.0)) * (6.0 + 46.0 * near * near)
				if room < 0.15:
					# Would have to slow down for it here.
					var limit: float = sqrt(pow(maxf(0.0, car.vel()), 2.0) + 2.0 * stop * maxf(0.0, front - 4.0))
					v_here = minf(v_here, limit)
					if car.dir < 0:
						cost += 30.0 * near + 10.0
			if car.dir < 0 and (c - car_x) * RoadTrack.KEEP < 0.0:
				cost += 25.0           # never round the wrong side of somebody coming
			# Is there time to get across before reaching it?
			if (x - car_x) * (c - car_x) < 0.0 or absf(x - car_x) < car.half_wid + 0.5:
				# A heavy bike leans over, crosses and picks itself up again: about 1.4 s for a lane.
				var way: float = absf(c - x - lateral_v * 0.3)
				var need: float = 0.35 + maxf((0.72 if speed > 8.0 else 1.2) * sqrt(way), way / cross)
				if need > t and room >= 0.0:
					cost += 45.0 * clampf(need - t, 0.0, 1.0) + 6.0
					v_here = minf(v_here, sqrt(pow(maxf(0.0, car.vel()), 2.0) + 2.0 * stop * maxf(0.0, front - 4.0)))
		for o: Dictionary in _solids:
			var front: float = float(o["s"]) - s
			if front > -1.0 and front < speed * 2.5 and absf(c - float(o["x"])) < float(o["radius"]) + 0.7:
				cost += 45.0
		for o: BikeBase in world_bikes:
			# Straight behind the player he would fill the whole picture: he follows a little to one side.
			if o.is_player and o.s - s > 1.6 and o.s - s < 8.5 and absf(c - o.x) < 1.2:
				cost += 4.0 * (1.2 - absf(c - o.x))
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
			if ds < 2.2 and gap < 1.4:
				cost += 7.0 * (1.4 - gap)
			elif gap < 1.0 and speed > o.speed + 0.5:
				var t: float = (ds - 2.0) / (speed - o.speed)
				if t < 3.2:
					cost += 5.0 * (1.0 - t / 3.2) + 0.8
					if t < 1.3:
						v_here = minf(v_here, o.speed + 2.0)
		_costs[i] = cost + maxf(0.0, v - v_here) * 0.28
		_speeds[i] = v_here
	# Will the bike really go there in time? He rides the best ways in his head and takes the first that is clear.
	_look_ahead(PLAN_STEPS, v)
	var best: int = -1
	var best_v: float = 0.0
	for n: int in 4:
		var i: int = 0
		for m: int in range(1, LANES + 1):
			if _costs[m] < _costs[i]:
				i = m
		if _costs[i] == INF:
			break
		var c: float = want_x if i == LANES else _place(i, hw)
		var clear_v: float = _clear_speed(c, cars, stop)
		if clear_v == INF:
			return [c, _speeds[i]]
		if best < 0 or clear_v > best_v + 3.0:
			best = i
			best_v = clear_v
		for m: int in LANES + 1:      # the places right beside it are no better
			if absf((want_x if m == LANES else _place(m, hw)) - c) < 0.95:
				_costs[m] = INF
		_costs[i] = INF
	# No open gap: he slows down behind them.
	return [want_x if best == LANES else _place(best, hw), minf(_speeds[best], best_v)]


## Place number i across the road, from the far edge of the wrong half to the edge of our own.
func _place(i: int, hw: float) -> float:
	return lerpf(-hw + 0.7, hw - 0.6, i / float(LANES - 1)) * RoadTrack.KEEP


## INF when the way to c passes every vehicle with some air, else the speed that lets him stay behind the first in the way.
func _clear_speed(c: float, cars: Array[Traffic.Vehicle], stop: float) -> float:
	_ride_ahead(c, PLAN_STEPS)
	var most: float = INF
	for q: int in cars.size():
		var car: Traffic.Vehicle = cars[q]
		var closing: float = speed - car.vel()
		if car.across != 0 or closing <= 0.5:
			continue
		var front: float = car.s - s - car.half_len - 1.2
		var from: int = maxi(0, floori(front / closing / AHEAD_STEP) - 1)
		var to: int = mini(PLAN_STEPS - 1, ceili((front + 2.0 * car.half_len + 2.4) / closing / AHEAD_STEP) - 1)
		if front <= 0.0 and absf(x - car.x) < car.half_wid + 0.3 or (_missed.get(car.get_instance_id(), false) and front > closing * _late(closing)):
			continue
		for i: int in range(from, to + 1):
			if absf(_path[i] - _car_x[q]) < car.half_wid + lerpf(0.5, SIDE_AIR, minf(i * 0.07, 1.0)):
				most = minf(most, sqrt(pow(maxf(0.0, car.vel()), 2.0) + 2.0 * stop * maxf(0.0, front - 3.0)))
				break
	# The same for riders he comes up to fast, such as those who brake for the car ahead.
	for o: BikeBase in world_bikes:
		var closing: float = speed - o.speed
		if o == self or closing < 5.0 or o.s < s + 1.5 or o.s > s + closing * 2.6 + 3.0 or not o.is_riding():
			continue
		var front: float = o.s - s - 2.0
		var i: int = clampi(floori(front / closing / AHEAD_STEP), 0, PLAN_STEPS - 1)
		if absf(_path[i] - o.x - o.lateral_v * minf((i + 1) * AHEAD_STEP, 0.4)) < 0.9:
			most = minf(most, sqrt(o.speed * o.speed + 2.0 * stop * maxf(0.0, front - 2.0)))
	return most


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


## Seconds before he reaches it that a vehicle read late is noticed: too late to brake only, in time to brake and steer.
func _late(closing: float) -> float:
	return maxf(1.9, closing * 0.065)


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
		return                         # _use_controls() leans away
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
			var out: float = to * RoadTrack.KEEP
			if out < track.half_width(s) - 0.4 and out > -track.half_width(s) + 0.5 and _free_beside(to):
				_dodge = 0.35


## True when he can swerve to a place across the road without meeting a vehicle in the next three seconds.
func _free_beside(to: float) -> bool:
	if traffic == null:
		return true
	var low: float = minf(x, to) - 1.8
	var high: float = maxf(x, to) + 1.8
	for car: Traffic.Vehicle in traffic.between(s - 3.0, s + speed * 3.0 + 80.0):
		if car.x + car.half_wid < low or car.x - car.half_wid > high:
			continue
		if car.s - s - car.half_len < maxf(speed - car.vel(), 0.0) * 3.0 + 3.0:
			return false
	return true


# --- Controls ----------------------------------------------------------------------------------

func _use_controls(dt: float) -> void:
	var drift: float = float(track.curvature(s)) * speed * speed * DRIFT
	_feel_wait -= dt
	if _feel_wait <= 0.0:
		_feel_wait += FEEL_EVERY
		_look_ahead(0, speed)
		_lead = _feel()
	var want: float = clampf((_aim_x + _lead - x) * URGE, -6.5, 6.5)
	var ask: float = clampf((want + drift) / _reach, -1.0, 1.0)
	if _dodge > 0.0:
		ask = clampf((_dodge_dir * 4.0 + drift) / _reach, -1.0, 1.0)
	if h > 0.0:
		# The bars do little in the air. Just before he lands he leans into the bend the road takes there.
		ask = clampf(want / 10.0, -1.0, 1.0)
		if h < -vh * 0.16 and absf(drift) > 0.6:
			ask = signf(drift) * 0.75
	steer = lerpf(steer, ask, 1.0 - exp(-(14.0 if h <= 0.0 else 30.0) * dt))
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
			var out: float = x * RoadTrack.KEEP
			steer = (1.0 if out < 0.0 else (-1.0 if out > track.half_width(s) - 1.0 else signf(3.0 - out))) * RoadTrack.KEEP
	if _stuck > 0.0 and _stuck < dt * 1.5:
		_think_wait = 0.0


## Gets ready for _ride_ahead(): how quickly this bike rolls and answers now, and the bends of the next moments.
## The numbers are those of BikeBase._ride().
func _look_ahead(steps: int, to_v: float) -> void:
	var p: RideParams = chassis()
	var handling: float = float(stats.get("handling", 1.0))
	var v01: float = clampf(speed / float(stats.get("top_speed", 52.0)), 0.0, 1.2)
	var grip: float = lerpf(1.0 - 0.14 * maxf(_wet, 0.0), 0.55, off_road)
	var shaken: float = minf(wobble, 1.0)
	_reach = maxf(1.0, minf(speed * 0.55, lerpf(13.0, 10.0, v01)) * handling * grip)
	v01 = minf(v01, 1.0)
	_quick = 2.8 / (p.roll_tau * RideParams.ROLL_WEIGHT * lerpf(0.85, 1.15, v01))
	_response = minf(lerpf(7.5, 4.0, v01) * handling * grip, _quick * 0.45) * (1.0 - 0.4 * shaken)
	_give = RideParams.G * RideParams.SIDE_USE * p.mu * grip * clampf(_heavy, 0.5, 1.1) * (1.0 - 0.35 * shaken)
	var early: float = 2.0 / _quick + 0.22
	var v: float = speed
	var at: float = s - speed * AHEAD_STEP * 0.5
	for i: int in steps:
		at += v * AHEAD_STEP
		_bends[i] = track.curvature(at) * v * v
		_tips[i] = track.curvature(at + v * early) * v * v
		v = move_toward(v, to_v, (6.0 if to_v < v else 2.0) * AHEAD_STEP)


## Where the bike will go when he steers for to_x, the way integrate() will answer. Fills _path with his place
## across the road and returns how far that is from his line, squared and added up.
func _ride_ahead(to_x: float, steps: int) -> float:
	var p: RideParams = chassis()
	var across: float = minf(_reach, SIDE_SPEED * float(stats.get("handling", 1.0)))
	var roll: float = p.roll_rate * RideParams.ROLL_RATE_USE * 1.4 * AHEAD_STEP
	var fade: float = exp(-_quick * AHEAD_STEP)
	var at_x: float = x
	var side: float = lateral_v
	var a: float = _lat_a if h <= 0.0 else _bends[0]      # he comes down already leaning into the bend
	var j: float = _lat_j
	var tilt: float = p.lean_for(a)
	var off: float = 0.0
	var wall: float = track.half_width(s) + track.shoulder(s)
	for i: int in steps:
		var needs: float = _bends[i]
		var tips: float = _tips[i]
		var drift: float = needs * DRIFT
		var u: float = clampf(clampf((to_x - at_x) * URGE, -6.5, 6.5), -_reach - drift, _reach - drift)      # full lock is all there is
		var ask: float = tips + (clampf(u, -across, across) + _shove - side - (a - needs) * 1.6 / _quick) * _response
		var most: float = maxf(_give, minf(maxf(absf(needs), absf(tips)) + _give * 0.95, _reach * 3.6))
		ask = clampf(ask, -most if tips < 0.0 else -_give, most if tips > 0.0 else _give)
		var gap: float = a - ask
		var push: float = (j + _quick * gap) * AHEAD_STEP
		var to: float = ask + (gap + push) * fade
		j = (j - _quick * push) * fade
		var tilt_to: float = p.lean_for(to)
		var share: float = minf(1.0, roll / maxf(absf(tilt_to - tilt), 0.001))
		to = lerpf(a, to, share)
		j *= share
		side += ((a + to) * 0.5 - needs) * AHEAD_STEP
		at_x += side * AHEAD_STEP
		if absf(at_x) > wall:
			at_x = signf(at_x) * wall
			side *= -0.25
		a = to
		tilt = tilt_to if share == 1.0 else p.lean_for(a)
		_path[i] = at_x
		off += (at_x - _aim_x) * (at_x - _aim_x)
	return off


## A rider feels where the bike will be in a second. He goes through it three times in his head, steering a little to
## the left of his line, straight at it and to the right, and returns how far beside the line he has to steer.
func _feel() -> float:
	if speed < 12.0 or h > 0.0:
		return 0.0
	_look_ahead(FEEL_STEPS, _aim_v)
	var left: float = _ride_ahead(_aim_x - FEEL_TRY, FEEL_STEPS)
	var mid: float = _ride_ahead(_aim_x, FEEL_STEPS)
	var right: float = _ride_ahead(_aim_x + FEEL_TRY, FEEL_STEPS)
	var bow: float = left + right - 2.0 * mid
	return clampf((left - right) * 0.5 / bow, -2.0, 2.0) * FEEL_TRY if bow > 0.3 else 0.0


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
	_aim_x = clampf((x + lateral_v * 0.45) * RoadTrack.KEEP, -track.half_width(s) + 0.5, track.half_width(s) + 0.4) * RoadTrack.KEEP
	# Hit back, unless too shaken or too calm for it.
	if target == null and health > 30.0 and _rng.randf() < 0.12 + aggression * 0.4:
		target = from
		_fight_left = _rng.randf_range(2.5, 5.0)
		_attack_wait = minf(_attack_wait, _rng.randf_range(0.25, 0.7))
