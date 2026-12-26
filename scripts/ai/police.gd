class_name Police
extends Node3D
## Motorcycle officers of the fictional roads. They wait beside the road, chase the player,
## try to knock them down and make the bust. Race calls tick(dt), which also steps the officers.

signal siren(officer: Officer, on: bool)
signal busted(player: BikeBase)
signal gave_up(officer: Officer)

const BUST_RADIUS := 12.0
const BUST_TIME := 1.6           ## counted from the moment both have stopped
const BUST_SPEED := 3.0
const ROLLING_START := 60.0     ## metres before the post at which an officer pulls out
const PANIC_BRAKE := 12.0       ## m/s^2 when the player goes down in front of an officer
const TURN_BACK := 14.0         ## most m/s when riding back to a fallen player
const TURN_SPEED := 2.6         ## m/s round a half circle of TURN_RADIUS
const TURN_RADIUS := 1.5
const SIREN_LEAD := 4.5         ## seconds of siren before an officer may make contact
const PROFILE := {"name": "Highway Patrol", "pace": 1.0, "aggression": 0.8, "skill": 0.9, "weapon": "", "likes": "kick"}
## Everybody gets a turn: see setup().
const CREW: Array[Dictionary] = [
	{"name": "Inspector Malar", "body": "female", "voice": 0.99},
	{"name": "Sub-Inspector Farida", "body": "female", "voice": 1.05},
	{"name": "Constable Arul", "body": "male", "voice": 1.0},
]
const STATS := {"id": "patrol", "name": "Patrol", "engine": "four", "accel": 11.0, "brake": 13.0,
	"handling": 1.12, "toughness": 1.25, "mass": 215.0, "top_speed": 60.0,
	"color": "16305a"}      ## patrol navy; BikeVisual pairs it with cream

class Officer extends Rival:
	enum Duty { WAITING, CHASING, STANDING_DOWN, OFF }
	var duty: Duty = Duty.WAITING
	var post_s: float = 0.0
	var siren_time: float = 0.0
	var chase_time: float = 0.0
	var max_chase: float = 50.0
	var top: float = 60.0
	var turned: float = 0.0        ## 0 facing forward .. 1 facing back down the road
	var hand: float = 1.0          ## turns to the right or, with -1, to the left

	func _cruise_speed() -> float:
		if duty != Duty.CHASING:
			return 16.0
		# Quick to close a gap, but never faster than the patrol bike itself.
		var gap: float = player.s - s
		var v: float = player.speed + clampf(gap * 0.25, -6.0, 14.0)
		if siren_time < SIREN_LEAD and gap < 28.0:
			v = minf(v, player.speed)    # hang back until the siren has been heard
		return clampf(v, 12.0, top)

	func _pick_target() -> void:
		target = null
		if duty == Duty.CHASING and siren_time >= SIREN_LEAD and player.can_be_hit() \
				and absf(player.s - s) < 14.0:
			target = player

	func _decide() -> void:
		super()
		if duty == Duty.CHASING and not player.is_riding():
			# Pull up next to the fallen rider instead of riding over them.
			var gap: float = player.rider_s - s - 4.0
			_aim_v = clampf(sqrt(maxf(0.0, 2.0 * 8.0 * gap)), 0.0, _aim_v) if gap > 0.0 else 0.0
			var out: float = player.rider_x * RoadTrack.KEEP
			_aim_x = clampf(out + (1.6 if out < 1.0 else -1.6), -5.0, 5.0) * RoadTrack.KEEP
		elif duty == Duty.CHASING and player.speed < 8.0 and absf(player.s - s) < 25.0:
			_aim_v = minf(_aim_v, maxf(0.0, player.speed + (player.s - s) * 0.4))
		elif duty == Duty.STANDING_DOWN:
			_aim_x = (track.half_width(s) - 0.6) * RoadTrack.KEEP

	## After riding past a fallen player an officer rides a half circle and comes back.
	func step(dt: float) -> void:
		var down: bool = duty == Duty.CHASING and player.is_dismounted()
		stats["brake"] = PANIC_BRAKE if down else STATS["brake"]
		var past: float = s - player.rider_s
		if is_riding() and (turned > 0.0 or (down and past > BUST_RADIUS * 0.6 and speed < TURN_SPEED)):
			var to: float = 1.0 if down else 0.0
			var want: float = TURN_SPEED
			if turned == to:
				want = minf(TURN_BACK, sqrt(2.0 * 7.0 * maxf(0.0, past - 2.5)))
			elif turned == 0.0 or turned == 1.0:
				want = TURN_SPEED if speed <= TURN_SPEED else 0.0     # slows down first
				hand = -1.0 if x > 0.0 else 1.0                       # round where the road has room
			speed = move_toward(speed, want, (5.0 if want > speed else 7.0) * dt)
			if turned == 1.0 and (to == 1.0 or speed > TURN_SPEED):
				s -= speed * dt
				x = move_toward(x, clampf(player.rider_x, -5.0, 5.0) + 1.5 * RoadTrack.KEEP, minf(2.5, speed * 0.2) * dt)
			elif speed <= TURN_SPEED:
				turned = move_toward(turned, to, speed * dt / (PI * TURN_RADIUS))
				s += cos(PI * turned) * speed * dt
				x += hand * sin(PI * turned) * speed * dt
			invuln = maxf(invuln, 0.3)       # his speed counts backwards here, so nothing may judge a contact by it
			lateral_v = 0.0
			lean = move_toward(lean, (hand if to == 1.0 else -hand) * 0.40 * sin(PI * turned) * speed / TURN_SPEED if turned != to else 0.0, 1.5 * dt)
			rpm01 = move_toward(rpm01, 0.15 + speed * 0.045, 1.2 * dt)
			throttle = 0.0
			place()
			rotate_object_local(Vector3.UP, -hand * PI * turned)
			return
		super(dt)

	## Blue and amber lamps, flashing in turn while the siren is on.
	var lamps: Array[Node3D] = []
	func flash(clock: float, on: bool) -> void:
		for i: int in lamps.size():
			lamps[i].visible = on and (int(clock * 7.0) + i) % 2 == 0

	func _use_controls(dt: float) -> void:
		if duty == Duty.CHASING and _aim_v < 1.0:
			throttle = 0.0
			brake = 1.0
			steer = 0.0
			return
		super(dt)

var officers: Array[Officer] = []
var bust_progress: float = 0.0  ## 0..1 for the HUD meter
var track: Node3D
var player: BikeBase
var combat: Combat
var traffic_ref: Traffic
var _clock: float = 0.0
var _done: bool = false


## race_number counts from 1 over the whole career: no police in the first two races.
static func count_for(race_number: int, tier: int) -> int:
	if race_number < 3:
		return 0
	return 1 if tier <= 1 else 2


## Adds the officers to all_bikes, combat and crashes, so call it after those are set up.
func setup(new_track: Node3D, all_bikes: Array[BikeBase], new_player: BikeBase, traffic: Traffic,
		new_combat: Combat, crashes: CrashSystem, tier: int, race_number: int, seed_value: int,
		with_visuals: bool = true) -> void:
	track = new_track
	player = new_player
	combat = new_combat
	traffic_ref = traffic
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var n: int = count_for(race_number, tier)
	for i: int in n:
		var o := Officer.new()
		o.name = "Officer%d" % (i + 1)
		o.make_visual = with_visuals
		var st: Dictionary = STATS.duplicate()
		st["top_speed"] = float(player.stats.get("top_speed", 52.8)) * 1.15
		var at: float = track.length * (0.22 + 0.62 * (i + rng.randf_range(0.15, 0.75)) / n)
		o.setup(track, st, CREW[(race_number + i) % CREW.size()]["name"], at, (track.half_width(at) + 1.0) * RoadTrack.KEEP)
		o.setup_ai(PROFILE, tier, 0.0, rng.randi())
		o.top = st["top_speed"]
		o.max_chase = 35.0 + 12.0 * tier
		o.post_s = at
		o.set_world(all_bikes, traffic, combat, player)
		o.use_help = false
		add_child(o)
		o.place()
		if with_visuals:
			_dress(o)
		officers.append(o)
		combat.add_bike(o)
		crashes.add_bike(o)
		if traffic != null:
			traffic.add_bike(o)


## The one place every police bike passes through.
func _dress(o: Officer) -> void:
	var sprung: Node = o.find_child("Sprung", true, false)
	var hold: Node = sprung if sprung != null else o
	for i: int in 4:
		var lamp := Node3D.new()
		var blue: bool = i % 2 == 0
		var shade := Color(0.10, 0.32, 1.0) if blue else Color(1.0, 0.55, 0.08)
		lamp.position = Vector3(-0.24 if blue else 0.24, 0.98 if i < 2 else 0.92, -0.62 if i < 2 else 0.86)
		var ball := MeshInstance3D.new()
		var mesh := CapsuleMesh.new()
		mesh.radius = 0.035
		mesh.height = 0.10
		ball.mesh = mesh
		var mat := StandardMaterial3D.new()
		mat.albedo_color = shade
		mat.emission_enabled = true
		mat.emission = shade
		mat.emission_energy_multiplier = 9.0
		ball.material_override = mat
		ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lamp.add_child(ball)
		if i >= 2:
			var glow := OmniLight3D.new()
			glow.light_color = shade
			glow.light_energy = 2.5
			glow.omni_range = 7.0
			lamp.add_child(glow)
		lamp.visible = false
		hold.add_child(lamp)
		o.lamps.append(lamp)


func tick(dt: float) -> void:
	_clock += dt
	for o: Officer in officers:
		_run_officer(o, dt)
		o.flash(_clock, o.duty == Officer.Duty.CHASING)
	_tick_bust(dt)


func _run_officer(o: Officer, dt: float) -> void:
	match o.duty:
		Officer.Duty.WAITING:
			# Sit still off the road, out of every other system's way.
			o.invuln = 0.5
			if not _done and player.s > o.post_s - ROLLING_START and player.is_riding():
				o.duty = Officer.Duty.CHASING
				siren.emit(o, true)
			else:
				return
		Officer.Duty.CHASING:
			o.siren_time += dt
			o.chase_time += dt
			var lost: bool = o.chase_time > o.max_chase or absf(player.s - o.s) > 320.0 or o.bike_health <= 0.0
			if player.is_dismounted():
				lost = false
			if _done or player.state == BikeBase.State.FINISHED or (lost and bust_progress <= 0.0):
				o.duty = Officer.Duty.STANDING_DOWN
				o.may_fight = false
				o.target = null
				o.chase_time = 0.0
				siren.emit(o, false)
				gave_up.emit(o)
		Officer.Duty.STANDING_DOWN:
			o.chase_time += dt
			if absf(player.s - o.s) > 350.0 or o.chase_time > 40.0:
				o.duty = Officer.Duty.OFF
				o.visible = false
				if traffic_ref != null:
					traffic_ref.bikes.erase(o)   # or traffic would wait for it at the start
				o.s = -400.0
				o.speed = 0.0
				return
		Officer.Duty.OFF:
			return
	o.think(dt)
	o.step(dt)


func _tick_bust(dt: float) -> void:
	if _done:
		return
	# Nobody is arrested while he still slides, or by an officer who still rides. It fills half as fast while he runs.
	var off: bool = player.is_dismounted()
	var sliding: bool = player.state == BikeBase.State.CRASHED and player.rider_speed > 1.0
	var down: bool = (off and not sliding) or (player.state == BikeBase.State.RIDING and player.speed < BUST_SPEED)
	var near: bool = false
	var close: bool = false
	if down and not (player.state == BikeBase.State.RIDING and player.protected):
		for o: Officer in officers:
			if o.duty != Officer.Duty.CHASING or not o.is_riding():
				continue
			# The bust is on the rider, who may be some way from the bike.
			var at_s: float = player.rider_s if player.is_dismounted() else player.s
			var at_x: float = player.rider_x if player.is_dismounted() else player.x
			if Vector2(o.s - at_s, o.x - at_x).length() < BUST_RADIUS:
				close = true
				near = near or o.speed < BUST_SPEED
	if close and not near:
		return
	if off and player.rider_speed > 1.0:
		dt *= 0.5
	bust_progress = clampf(bust_progress + (dt / BUST_TIME if near else -dt / 1.2), 0.0, 1.0)
	if bust_progress >= 1.0:
		_done = true
		player.bust()
		busted.emit(player)


## Free roam: sirens off, and one post further up the road for each officer.
func start_over() -> void:
	_done = false
	bust_progress = 0.0
	for o: Officer in officers:
		if o.duty == Officer.Duty.CHASING:
			siren.emit(o, false)
		var at: float = player.s + randf_range(1800.0, 4200.0)
		combat._end_swing(o)
		o.target = null
		o.siren_time = 0.0
		o.chase_time = 0.0
		o.turned = 0.0
		o.may_fight = true
		o.health = 100.0
		o.bike_health = 100.0
		for key: String in ["speed", "h", "vh", "lateral_v", "lean", "wobble", "bike_spin", "rider_speed"]:
			o.set(key, 0.0)
		o.pushing = false
		o.set("_ended_off", false)
		o._set_state(BikeBase.State.RIDING)
		var fits: bool = at < track.length - 400.0
		o.duty = Officer.Duty.WAITING if fits else Officer.Duty.OFF
		o.visible = fits
		o.post_s = at
		o.s = at if fits else -400.0
		o.x = (track.half_width(at) + 1.0) * RoadTrack.KEEP
		o.flash(0.0, false)
		o.place()
		if traffic_ref != null:
			traffic_ref.bikes.erase(o)
			if fits:
				traffic_ref.add_bike(o)
