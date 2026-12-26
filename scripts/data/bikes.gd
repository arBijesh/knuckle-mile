class_name Bikes
extends RefCounted
## The shop catalogue. All makers and models are invented for Knuckle Mile. Saves hold the ids, so those never change.
## Units: top_speed m/s, accel and brake m/s^2, mass kg, price in the save's own money: UIKit.money() shows it in rupees.
## handling and toughness are multipliers around 1.0 (higher is better).
## engine picks the recordings, layout is what the shop calls it when that differs.
## tank: litres, kmpl: kilometres a litre at a steady 80 km/h. Both optional and for free roam only, see scripts/race/fuel.gd.
## accel is the shop's rating. How a bike really pulls comes from its engine and gears in EngineData.

const STARTER := "ditchdog"
const RESALE := 0.7

## From the cheapest to the dearest: the garage lists them in this order.
const CATALOGUE: Array[Dictionary] = [
	{"id": "theni", "name": "Ottam Theni 150", "engine": "twin", "layout": "Automatic single", "price": 2200,
		"top_speed": 41.5, "accel": 4.6, "brake": 10.2, "handling": 1.04, "toughness": 0.74, "mass": 112.0, "tank": 7.0, "kmpl": 50.0,
		"color": "#8ebea1", "blurb": "Theni means honeybee. No gears, no hurry, one spare wheel."},
	{"id": "kaalai", "name": "Ottam Kaalai 200", "engine": "twin", "layout": "Single", "price": 3000,
		"top_speed": 46.4, "accel": 6.0, "brake": 10.6, "handling": 1.08, "toughness": 0.84, "mass": 140.0, "tank": 12.0, "kmpl": 45.0,
		"color": "#1f4fa8", "blurb": "Kaalai means bull. Small, stubborn, and parked on every street."},
	{"id": "ditchdog", "name": "Karuvel Thaatha 350", "engine": "twin", "layout": "Single", "price": 4000,
		"top_speed": 52.8, "accel": 7.2, "brake": 11.0, "handling": 1.00, "toughness": 0.90, "mass": 158.0, "tank": 13.0, "kmpl": 35.0,
		"color": "#8a9a5b", "blurb": "Thaatha means grandfather. Slow to wake, never late."},
	{"id": "plainsman", "name": "Karuvel Paarai 500", "engine": "twin", "layout": "Single", "price": 5000,
		"top_speed": 56.0, "accel": 7.8, "brake": 11.2, "handling": 0.95, "toughness": 1.08, "mass": 192.0, "tank": 14.0, "kmpl": 30.0,
		"color": "#b5532f", "blurb": "Paarai means rock. Heavy, steady and hard to knock over."},
	{"id": "pinwheel", "name": "Ottam Thumbi 400", "engine": "four", "price": 7000,
		"top_speed": 58.5, "accel": 8.6, "brake": 12.4, "handling": 1.16, "toughness": 0.82, "mass": 151.0, "tank": 14.0, "kmpl": 27.0,
		"color": "#d9a11e", "blurb": "Thumbi means dragonfly. Turns on a dropped coin, and is as easy to swat."},
	{"id": "mudlark", "name": "Karuvel Malai 650", "engine": "twin", "price": 9500,
		"top_speed": 61.5, "accel": 9.4, "brake": 12.2, "handling": 1.08, "toughness": 1.10, "mass": 181.0, "tank": 18.0, "kmpl": 24.0,
		"color": "#4f7f8c", "blurb": "Malai means mountain. Good at everything, best at nothing."},
	{"id": "kaapi", "name": "Karuvel Kaapi 650", "engine": "twin", "price": 11000,
		"top_speed": 63.5, "accel": 9.9, "brake": 12.8, "handling": 1.14, "toughness": 0.96, "mass": 178.0, "tank": 14.0, "kmpl": 24.0,
		"color": "#4a2a1b", "blurb": "Kaapi means coffee. Short, strong, and no good for sleep."},
	{"id": "hairpin", "name": "Ottam Valaivu 600", "engine": "four", "price": 13000,
		"top_speed": 66.0, "accel": 10.4, "brake": 13.6, "handling": 1.22, "toughness": 0.88, "mass": 168.0, "tank": 15.0, "kmpl": 20.0,
		"color": "#c43d4b", "blurb": "Valaivu means bend. Brakes late, forgives little."},
	{"id": "bellwether", "name": "Karuvel Irumbu 900", "engine": "twin", "price": 17500,
		"top_speed": 69.0, "accel": 10.9, "brake": 13.0, "handling": 1.00, "toughness": 1.28, "mass": 232.0, "tank": 18.0, "kmpl": 19.0,
		"color": "#40566f", "blurb": "Irumbu means iron. Others go around it. Nobody goes through it."},
	{"id": "suzhal", "name": "Karuvel Suzhal 950", "engine": "four", "price": 21000, "ride_style": "big_naked",
		"top_speed": 66.7, "accel": 12.0, "brake": 14.2, "handling": 1.14, "toughness": 1.06, "mass": 212.0, "tank": 17.0, "kmpl": 19.0,
		"color": "#b8400f", "blurb": "Named after a whirlpool. Stand close and it takes you too."},
	{"id": "lightkeeper", "name": "Ottam Vilakku 900", "engine": "four", "price": 23000,
		"top_speed": 75.0, "accel": 12.1, "brake": 14.6, "handling": 1.17, "toughness": 1.02, "mass": 189.0, "tank": 17.0, "kmpl": 18.0,
		"color": "#e6dfcf", "blurb": "Vilakku means lamp. You notice how fast it is when you need to stop."},
	{"id": "nightjar", "name": "Ottam Parunthu 1100", "engine": "four", "price": 30000,
		"top_speed": 80.6, "accel": 13.6, "brake": 15.4, "handling": 1.14, "toughness": 1.08, "mass": 198.0, "tank": 18.0, "kmpl": 16.0,
		"color": "#6a5a96", "blurb": "Parunthu means kite, the bird. Eleven were built. Four came back."},
]


## A player's own names for the bikes, kept on their Mac only: {"<id>": {"name": "...", "blurb": "..."}, ...}
const OWN_NAMES := "user://bike_names.json"

static var _own: Dictionary = {}
static var _own_read := false


## The words for a bike on screen: the player's own ones when that file has them, else the catalogue's.
static func words(id: String, key: String) -> String:
	if not _own_read:
		_own_read = true
		if FileAccess.file_exists(OWN_NAMES):
			var read: Variant = JSON.parse_string(FileAccess.get_file_as_string(OWN_NAMES))
			if read is Dictionary:
				_own = read
	var mine: Variant = _own.get(id)
	if mine is Dictionary and (mine as Dictionary).get(key) is String:
		return String(mine[key]).left(26 if key == "name" else 90)
	return String(_plain(id)[key])


static func ids() -> Array[String]:
	var out: Array[String] = []
	for b: Dictionary in CATALOGUE:
		out.append(String(b["id"]))
	return out


static func has(id: String) -> bool:
	return ids().has(id)


## Stats for a bike. Unknown ids return the starter so a bad save never breaks a race.
static func by_id(id: String) -> Dictionary:
	var out := _plain(id).duplicate(true)
	for key: String in ["name", "blurb"]:
		out[key] = words(String(out["id"]), key)
	return out


static func _plain(id: String) -> Dictionary:
	for b: Dictionary in CATALOGUE:
		if b["id"] == id:
			return b
	return _plain(STARTER)


static func price(id: String) -> int:
	return int(by_id(id)["price"])


static func resale(id: String) -> int:
	return int(round(price(id) * RESALE))


## Lowest (x) and highest (y) value of a stat across the shop, for drawing bars.
static func stat_range(key: String) -> Vector2:
	var lo := INF
	var hi := -INF
	for b: Dictionary in CATALOGUE:
		lo = minf(lo, float(b[key]))
		hi = maxf(hi, float(b[key]))
	return Vector2(lo, hi)
