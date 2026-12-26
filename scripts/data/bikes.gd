class_name Bikes
extends RefCounted
## The shop catalogue. All makers and models are invented for Knuckle Mile. Saves hold the ids, so those never change.
## Units: top_speed m/s, accel and brake m/s^2, mass kg, price in the save's own money: UIKit.money() shows it in rupees.
## handling and toughness are multipliers around 1.0 (higher is better).
## engine picks the recordings, layout is what the shop calls it when that differs.
## accel is the shop's rating. How a bike really pulls comes from its engine and gears in EngineData.

const STARTER := "ditchdog"
const RESALE := 0.7

const CATALOGUE: Array[Dictionary] = [
	{"id": "ditchdog", "name": "Karuvel Thaatha 350", "engine": "twin", "layout": "Single", "price": 4000,
		"top_speed": 52.8, "accel": 7.2, "brake": 11.0, "handling": 1.00, "toughness": 0.90, "mass": 158.0,
		"color": "#8a9a5b", "blurb": "Thaatha means grandfather. Slow to wake, never late."},
	{"id": "plainsman", "name": "Karuvel Paarai 500", "engine": "twin", "layout": "Single", "price": 5000,
		"top_speed": 56.0, "accel": 7.8, "brake": 11.2, "handling": 0.95, "toughness": 1.08, "mass": 192.0,
		"color": "#b5532f", "blurb": "Paarai means rock. Heavy, steady and hard to knock over."},
	{"id": "pinwheel", "name": "Ottam Thumbi 400", "engine": "four", "price": 7000,
		"top_speed": 58.5, "accel": 8.6, "brake": 12.4, "handling": 1.16, "toughness": 0.82, "mass": 151.0,
		"color": "#d9a11e", "blurb": "Thumbi means dragonfly. Turns on a dropped coin, and is as easy to swat."},
	{"id": "mudlark", "name": "Karuvel Malai 650", "engine": "twin", "price": 9500,
		"top_speed": 61.5, "accel": 9.4, "brake": 12.2, "handling": 1.08, "toughness": 1.10, "mass": 181.0,
		"color": "#4f7f8c", "blurb": "Malai means mountain. Good at everything, best at nothing."},
	{"id": "hairpin", "name": "Ottam Valaivu 600", "engine": "four", "price": 13000,
		"top_speed": 66.0, "accel": 10.4, "brake": 13.6, "handling": 1.22, "toughness": 0.88, "mass": 168.0,
		"color": "#c43d4b", "blurb": "Valaivu means bend. Brakes late, forgives little."},
	{"id": "bellwether", "name": "Karuvel Irumbu 900", "engine": "twin", "price": 17500,
		"top_speed": 69.0, "accel": 10.9, "brake": 13.0, "handling": 1.00, "toughness": 1.28, "mass": 232.0,
		"color": "#40566f", "blurb": "Irumbu means iron. Others go around it. Nobody goes through it."},
	{"id": "suzhal", "name": "Karuvel Suzhal 950", "engine": "four", "price": 21000, "ride_style": "big_naked",
		"top_speed": 66.7, "accel": 12.0, "brake": 14.2, "handling": 1.14, "toughness": 1.06, "mass": 212.0,
		"color": "#b8400f", "blurb": "Named after a whirlpool. Stand close and it takes you too."},
	{"id": "lightkeeper", "name": "Ottam Vilakku 900", "engine": "four", "price": 23000,
		"top_speed": 75.0, "accel": 12.1, "brake": 14.6, "handling": 1.17, "toughness": 1.02, "mass": 189.0,
		"color": "#e6dfcf", "blurb": "Vilakku means lamp. You notice how fast it is when you need to stop."},
	{"id": "nightjar", "name": "Ottam Parunthu 1100", "engine": "four", "price": 30000,
		"top_speed": 80.6, "accel": 13.6, "brake": 15.4, "handling": 1.14, "toughness": 1.08, "mass": 198.0,
		"color": "#6a5a96", "blurb": "Parunthu means kite, the bird. Eleven were built. Four came back."},
]


static func ids() -> Array[String]:
	var out: Array[String] = []
	for b: Dictionary in CATALOGUE:
		out.append(String(b["id"]))
	return out


static func has(id: String) -> bool:
	return ids().has(id)


## Stats for a bike. Unknown ids return the starter so a bad save never breaks a race.
static func by_id(id: String) -> Dictionary:
	for b: Dictionary in CATALOGUE:
		if b["id"] == id:
			return b.duplicate(true)
	return CATALOGUE[0].duplicate(true)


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
