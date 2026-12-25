class_name GFeel
extends RefCounted
## The forces on one bike in g, measured from how it really moves and lightly filtered. The one source for everything
## that lets a player feel them: camera, rider's body, controller and tyre sound. Changes nothing about the riding.
## The chase camera steps the player's after each physics step; any other bike's is stepped by its visual.

const G := 9.81
const MOST := 2.5              ## g, a knock counts as no more than this
const CUT := 0.12              ## seconds without drive in a gear change

var bike: BikeBase
var led := false               ## a camera steps it
var long := 0.0                ## + drive, - braking
var lat := 0.0                 ## + to the right, in a bend and when the bike changes line
var vert := 0.0                ## + pressed into the road, - light, -1 in the air
var nod := 0.0                 ## gear change: - while the drive is cut, then a push
var brake_use := 0.0           ## 0..1 of the hardest stop this bike can do
var grip_use := 0.0            ## 0..1, all the tyres are asked for against what they hold; 1 = sliding
var live := 0.0                ## 0 off the bike, busted or finished; comes up over half a second
var shifts := 0                ## counts gear changes, with the size of the last one
var shift_size := 0.0

var _long_v := 0.0
var _lat_v := 0.0
var _vert_v := 0.0
var _nod_v := 0.0
var _cut := 0.0
var _speed := 0.0
var _side := 0.0
var _climb := 0.0
var _s := 0.0
var _gear := 1


static func of(b: BikeBase) -> GFeel:
	if not b.has_meta(&"g_feel"):
		var f := GFeel.new()
		f.bike = b
		b.set_meta(&"g_feel", f)
		b.gear_changed.connect(f._on_gear)
		f.reset()
	return b.get_meta(&"g_feel")


## After a teleport or a fresh start: nothing left over.
func reset() -> void:
	long = 0.0
	lat = 0.0
	vert = 0.0
	nod = 0.0
	brake_use = 0.0
	grip_use = 0.0
	live = 0.0
	_long_v = 0.0
	_lat_v = 0.0
	_vert_v = 0.0
	_nod_v = 0.0
	_cut = 0.0
	_note(0.0)


func _note(climb: float) -> void:
	_speed = bike.speed
	_side = bike.lateral_v
	_s = bike.s
	_climb = climb
	_gear = bike.gear


func step(dt: float) -> void:
	if dt <= 0.0 or bike.track == null:
		return
	var v := bike.speed
	if absf(bike.s - _s) > absf(v) * dt * 2.0 + 3.0:       # put somewhere else
		reset()
	var riding := bike.is_riding()
	live = move_toward(live, 1.0 if riding else 0.0, dt / (0.5 if riding else 0.25))
	var a := Vector3.ZERO                                  # long, lat, vert
	var climb := 0.0
	if riding and (v > 0.05 or _speed > 0.05):
		var was_live := live > dt * 3.0                       # the first moments have nothing to compare with
		climb = float(bike.track.call("grade", bike.s)) * v
		if was_live:
			a.x = (v - _speed) / dt
			a.y = float(bike.track.call("curvature", bike.s)) * v * v + (bike.lateral_v - _side) / dt
			a.z = -G if bike.h > 0.0 else clampf((climb - _climb) / dt, -G, G)
		a = a.clampf(-MOST * G, MOST * G) * live / G
	_note(climb)
	var f := RideParams.settle(long, _long_v, a.x, 18.0, dt)
	long = f.x
	_long_v = f.y
	f = RideParams.settle(lat, _lat_v, a.y, 14.0, dt)
	lat = f.x
	_lat_v = f.y
	f = RideParams.settle(vert, _vert_v, a.z, 13.0, dt)
	vert = f.x
	_vert_v = f.y
	_cut = maxf(0.0, _cut - dt)
	f = swing(nod, _nod_v, -shift_size if _cut > 0.0 and riding else 0.0, 24.0, 0.42, dt)
	nod = f.x
	_nod_v = f.y
	var p := bike.chassis()
	brake_use = clampf(-long * G / float(bike.stats.get("brake", 11.0)), 0.0, 1.0) * clampf(bike.brake * 4.0, 0.0, 1.0)
	# Three quarters of what the bike could ever lean against is about where full lock just holds a bend.
	var hold := p.lat_lean * 0.75 * p.handling * lerpf(1.0, 0.55, bike.off_road)
	grip_use = 0.0 if not riding or bike.h > 0.0 else clampf(maxf(sqrt(brake_use * brake_use + pow(lat * G / hold, 2.0)), bike.slip * 1.2), 0.0, 1.0)


func _on_gear(gear: int) -> void:
	var up := gear > _gear
	_gear = gear
	if bike.speed < 3.0 or not bike.is_riding():
		return
	# What goes missing is the drive there was; going down it is only the engine catching up.
	shift_size = clampf(long, 0.0, 1.6) * 0.8 if up else 0.22 * clampf(-long * 2.0, 0.0, 1.0)
	_cut = CUT if up else 0.08
	shifts += 1


## A spring that may swing past a little (damp below 1). Exact for any step length: value and speed.
static func swing(at: float, going: float, to: float, rate: float, damp: float, dt: float) -> Vector2:
	var d := at - to
	var w := rate * sqrt(1.0 - damp * damp)
	var c := cos(w * dt)
	var sn := sin(w * dt) / w
	var left := exp(-damp * rate * dt)
	return Vector2(to + left * (d * c + (going + damp * rate * d) * sn),
		left * (going * c - (damp * rate * going + rate * rate * d) * sn))
