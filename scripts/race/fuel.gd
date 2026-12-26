class_name Fuel
extends RefCounted
## Fuel and pit stops of free roam. Race makes one only there, so a normal race knows nothing of any of this.
## Every free ride starts with a full tank; nothing about fuel is saved, only what was paid.
## The engine burns for the work it does (drive, and its own drag at these revs), so gentle riding lasts far longer.
## At a station: stop in the yellow bay, then the three buttons for blows buy fuel, a repair and tea. Riding off ends it.

const THIRST := 9.7            ## the roads are short, so a litre goes this much faster than on a real one
const FRICTION := 0.5          ## share of the closed-throttle drag that an engine at work still has to overcome
const HARD := 0.75             ## an engine that works hard makes more of each litre: burn = work to this power
const EVEN := 0.65             ## bikes differ less than their "kmpl" do, so that the thirstiest still gets round the road
const STEADY := 80.0 / 3.6     ## m/s at which "kmpl" holds
const LOW := 0.22              ## of the tank: the warning comes on
const CRAWL := 7.8             ## m/s on the last drops, 28 km/h
const FREE := 0.25             ## of the tank: what the attendant gives to a rider without money
const RUPEES_A_LITRE := 102.0
const TEA := 1                 ## in the save's own money
const TIRED := 70.0            ## after a hard knock the rider's health comes back only this far by itself; tea does the rest
const BUTTONS: Array[String] = ["punch", "kick", "weapon"]

var race: Race
var level := 1.0               ## share of the tank
var shown := 1.0               ## the same as the gauge shows it: it climbs while fuel runs in
var tank := 13.0               ## litres
var serving := false           ## stands in the bay
var on_forecourt := false
var rest := 100.0              ## most health the rider gets back by himself
var stops := PackedFloat32Array()
var used := 0.0                ## litres since the start, for tests
var _done := false              ## he has been served and is riding off
var _k := 0.0                  ## litres a second at the work of a steady 80 km/h ..
var _w := 1.0                  ## .. which is this much, W for each kg
var _p: RideParams
var _said_low := false
var _cap := INF                ## m/s, most speed on an empty tank


func _init(p_race: Race) -> void:
	race = p_race
	stops = race.track.stops
	_p = race.player.chassis()
	tank = tank_of(race.player.stats)
	var v := minf(STEADY, _p.top * 0.7)
	var revs := v / _p.gear_top[5]
	_w = (_p.drag_at(v) + _p.roll_res * RideParams.G) * v / EngineData.LOSS + _own_drag(_p, revs)
	_k = v / 1000.0 / (35.0 * pow(kmpl_of(race.player.stats, _p) / 35.0, EVEN)) * THIRST
	_move_posts()


## Litres in a full tank. A bike without the figure gets one from its weight.
static func tank_of(stats: Dictionary) -> float:
	return clampf(float(stats.get("tank", 6.0 + float(stats.get("mass", 160.0)) * 0.05)), 3.0, 30.0)


## Kilometres a litre at a steady 80 km/h. A bike without the figure gets one from the power of its engine.
static func kmpl_of(stats: Dictionary, p: RideParams) -> float:
	return clampf(float(stats.get("kmpl", 35.0 * pow(32.0 / maxf(p.power_kw, 3.0), 0.6))), 8.0, 65.0)


## What the engine turns into heat by itself at these revs, W for each kg of bike and rider.
static func _own_drag(p: RideParams, revs: float) -> float:
	return lerpf(p.hold_low, p.hold_high, revs) * revs * FRICTION


## Litres a second now.
func burn(b: BikeBase) -> float:
	var revs := _p.idle + b.rpm01 * (1.0 - _p.idle)
	var work := _p.pull / EngineData.LOSS * _p.torque_at(revs) * revs * b.throttle + _own_drag(_p, revs)
	return _k * pow(work / _w, HARD)


func is_low() -> bool:
	return level < LOW


## Runs after everybody has moved.
func tick(dt: float) -> void:
	var me := race.player
	if me.is_riding() and not serving:
		var litres := burn(me) * dt
		used += minf(litres, level * tank)
		level = maxf(0.0, level - litres / tank)
	shown = move_toward(shown, level, dt * 0.45) if shown < level else level
	_run_dry(me, dt)
	_tire(me)
	_visit(me)
	if is_low() and not _said_low:
		_said_low = true
		Sfx.play("ui_back")
	elif not is_low():
		_said_low = false


## The last drops: the engine still turns, but hardly pulls.
func _run_dry(me: BikeBase, dt: float) -> void:
	if level > 0.0 or not me.is_riding():
		_cap = INF
		return
	_cap = move_toward(minf(_cap, me.speed), CRAWL, 2.4 * dt) if _cap > CRAWL and me.speed > CRAWL else CRAWL
	me.speed = minf(me.speed, _cap)
	me.throttle = minf(me.throttle, 0.35)     # what the engine sounds like; the hand is read again next step


## Bruises: a rider who was down to a low mark needs a rest before he is quite fresh again.
func _tire(me: BikeBase) -> void:
	if me.health < TIRED:
		rest = TIRED
	me.health = minf(me.health, rest)


# --- The station -------------------------------------------------------------------------------

func _visit(me: BikeBase) -> void:
	var at := _station_at(me.s)
	var out := me.x * RoadTrack.KEEP - race.track.half_width(me.s) - race.track.shoulder(me.s)
	me.forecourt = RoadsideStops.lane(me.s - at) if is_finite(at) else 0.0
	on_forecourt = me.forecourt > 0.0 and out > 0.3
	var was := serving
	serving = on_forecourt and me.state == BikeBase.State.RIDING and absf(me.s - at) < RoadsideStops.BAY_HALF \
			and out > RoadsideStops.BAY_D.x and me.speed < (2.5 if was else 0.8)
	if me is PlayerBike:
		(me as PlayerBike).hands_busy = serving
	if on_forecourt and me.is_riding() and me.speed < 14.0:
		me.invuln = maxf(me.invuln, 0.3)       # nobody hits, runs into or arrests somebody at the pumps
	if was and not serving:
		me.invuln = maxf(me.invuln, 1.5)       # and he gets away from them in peace
		_done = true
	if not on_forecourt:
		_done = false
	if serving:
		_truce()
		if me.is_player and not race.autopilot:
			for i in BUTTONS.size():
				if Input.is_action_just_pressed(BUTTONS[i]):
					buy(i)
	if race.autopilot and is_finite(at) and absf(me.s - at) < 5.0:
		level = 1.0                              # a test rider does not stop


func _station_at(s: float) -> float:
	for at: float in stops:
		if absf(s - at) < RoadsideStops.HALF:
			return at
	return INF


## Officers who were after him ride on while he is served.
func _truce() -> void:
	for o in race.police.officers:
		if o.duty == Police.Officer.Duty.CHASING:
			o.chase_time = maxf(o.chase_time, o.max_chase + 1.0)


## No officer waits at a station, or so close before it that he would start after a rider who is just being served.
func _move_posts() -> void:
	for o in race.police.officers:
		if o.duty != Police.Officer.Duty.WAITING:
			continue
		for at: float in stops:
			if o.post_s > at - 80.0 and o.post_s < at + 220.0:
				o.post_s = at + 220.0
				o.s = o.post_s
				o.place()


## Free roam put everybody back on the road. After a wreck or an arrest the bike that comes has some fuel in it.
func start_over(lap: bool) -> void:
	if not lap:
		level = maxf(level, FREE + 0.05)
		rest = 100.0
	serving = false
	_cap = INF
	race.player.forecourt = 0.0
	_move_posts()


## What can be bought now: {name, note, cost, on, free}. cost is in the save's own money and never more than there is.
func offers() -> Array[Dictionary]:
	var me := race.player
	var need := tank * (1.0 - level)
	var fill := ceili(need * RUPEES_A_LITRE / UIKit.RUPEES)
	var fuel := {"name": "Fuel", "note": "%d litres" % maxi(1, roundi(need)), "cost": mini(fill, Save.cash), "on": need > 0.3, "free": false}
	if need <= 0.3:
		fuel["note"] = "The tank is full"
	elif Save.cash <= 0:
		fuel["free"] = level < FREE - 0.01
		fuel["on"] = fuel["free"]
		fuel["note"] = "A little from the attendant" if fuel["free"] else "No money left"
	elif Save.cash < fill:
		fuel["note"] = "As much as you can pay for"
	var bill := Save.service_price(me.bike_health)
	var repair := {"name": "Repair", "note": "Bike at %d" % ceili(me.bike_health), "cost": mini(bill, Save.cash), "on": bill > 0 and Save.cash > 0, "free": false}
	if bill <= 0:
		repair["note"] = "Nothing is broken"
	elif Save.cash <= 0:
		repair["note"] = "No money left"
	elif Save.cash < bill:
		repair["note"] = "As much as you can pay for"
	var worn := me.health < 99.5 or rest < 100.0
	var tea := {"name": "Tea and a bun", "note": "You feel fresh" if not worn else "You at %d" % ceili(me.health), "cost": mini(TEA, Save.cash), "on": worn, "free": Save.cash <= 0}
	return [fuel, repair, tea]


## Buys offer number i. False when there is nothing to do or no money.
func buy(i: int) -> bool:
	var me := race.player
	var o := offers()[i]
	if not serving or not o["on"]:
		return false
	var paid := Save.spend(int(o["cost"]))
	match i:
		0:
			level = minf(1.0, level + paid * UIKit.RUPEES / RUPEES_A_LITRE / tank)
			level = maxf(level, FREE)          # he never sends anybody off with less than reaches the next station
		1:
			var bill := maxi(1, Save.service_price(me.bike_health))
			me.bike_health = lerpf(me.bike_health, 100.0, minf(1.0, float(paid) / bill))
			if me.bike_health > 99.0:
				me.bike_health = 100.0
				me.reset_damage()
		2:
			rest = 100.0
			me.health = 100.0
	Sfx.play("ui_cash" if paid > 0 else "ui_select")
	return true


# --- What the display shows --------------------------------------------------------------------

## Metres to the next station where he can still stop, over the end of the lap if need be. INF without any.
func to_next() -> float:
	var me := race.player
	var from := me.s + me.speed * me.speed / 14.0
	for at: float in stops:
		if at + RoadsideStops.BAY_HALF - 2.0 > from:
			return maxf(0.0, at - me.s)
	return INF if stops.is_empty() else maxf(0.0, race.track.length - Race.ROAM_TURN - me.s) + stops[0] - Race.ROAM_START


static func way(metres: float) -> String:
	return "%.1f km" % (metres / 1000.0) if metres >= 950.0 else "%d m" % (maxi(1, roundi(metres / 50.0)) * 50)


## One line for the top of the screen, or nothing.
func guide() -> String:
	if serving or not race.player.is_riding():
		return ""
	if on_forecourt:
		return "" if _done else "Stop in the yellow bay"
	var gap := to_next()
	if not is_finite(gap):
		return ""
	if level <= 0.0:
		return "Out of fuel. Fuel station in %s" % way(gap)
	if gap < 600.0 and (level < 0.6 or race.player.bike_health < 70.0 or rest < 100.0):
		return "Fuel station in %s, on the %s" % [way(gap), "left" if RoadTrack.KEEP < 0.0 else "right"]
	return "Low fuel. Fuel station in %s" % way(gap) if is_low() else ""
