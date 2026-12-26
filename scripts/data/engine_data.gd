class_name EngineData
extends RefCounted
## Engine, gearbox and air drag of every bike. Class-typical figures, not measurements of any real machine.
## RideParams turns them into pull, gears and change-up points once per bike; nothing here is read while riding.
## top: m/s the gearing is made for (the shop's top speed). idle, red, limiter: rpm. primary, final: chain of reductions.
## tyre: m, rolling radius at the rear. rpm, nm: torque at the crank on full throttle. drag: Nm the engine holds back with
## on a closed throttle, at rest and at the limiter. inertia: kg m^2 at the crank. cda: m^2, air drag with rider.

const LOSS := 0.90             ## share of the crank's torque that reaches the road

const BIKES := {
	# 350 single, long stroke, race kit: 35 kW at 8,500 rpm, pulls from low down
	"ditchdog": {"engine": "twin", "top": 52.8, "idle": 1050, "red": 8600, "limiter": 9000,
		"primary": 2.30, "gears": [2.62, 1.86, 1.45, 1.19, 1.02, 0.90], "final": 2.66, "tyre": 0.318,
		"rpm": [1500, 2500, 3500, 4500, 5500, 6300, 7000, 7800, 8500, 8800, 9000],
		"nm": [27.8, 34.0, 38.6, 41.7, 43.8, 44.5, 43.7, 41.8, 39.8, 38.4, 36.0],
		"drag": [7.3, 16.0], "inertia": 0.020, "cda": 0.343},
	# 500 single, race kit: 46 kW at 7,600 rpm
	"plainsman": {"engine": "twin", "top": 56.0, "idle": 950, "red": 7600, "limiter": 8000,
		"primary": 2.00, "gears": [2.62, 1.84, 1.42, 1.17, 0.99, 0.86], "final": 2.64, "tyre": 0.318,
		"rpm": [1400, 2200, 3000, 3800, 4600, 5300, 6000, 6700, 7300, 7700, 8000],
		"nm": [43.0, 51.0, 56.5, 60.5, 63.0, 64.0, 63.4, 61.3, 58.7, 56.9, 52.8],
		"drag": [9.7, 20.5], "inertia": 0.030, "cda": 0.370},
	# 400 four, 49 kW at 13,000 rpm
	"pinwheel": {"engine": "four", "top": 58.5, "idle": 1400, "red": 13500, "limiter": 14200,
		"primary": 2.05, "gears": [2.90, 2.05, 1.62, 1.36, 1.19, 1.07], "final": 3.13, "tyre": 0.302,
		"rpm": [2000, 3500, 5000, 6500, 8000, 9500, 10800, 12000, 13000, 13600, 14200],
		"nm": [18.0, 24.0, 28.5, 32.0, 35.5, 38.5, 39.8, 38.8, 36.2, 33.5, 29.0],
		"drag": [6.0, 14.0], "inertia": 0.007, "cda": 0.352},
	# 650 twin, tall, 64 kW at 9,500 rpm
	"mudlark": {"engine": "twin", "top": 61.5, "idle": 1250, "red": 9800, "limiter": 10300,
		"primary": 1.95, "gears": [2.60, 1.80, 1.40, 1.15, 0.98, 0.86], "final": 3.13, "tyre": 0.325,
		"rpm": [1500, 2500, 3500, 4500, 5500, 6500, 7500, 8500, 9500, 9900, 10300],
		"nm": [43.0, 54.0, 60.0, 64.0, 68.0, 71.0, 71.8, 69.5, 64.4, 61.0, 54.0],
		"drag": [10.0, 21.0], "inertia": 0.018, "cda": 0.394},
	# 600 four, 78 kW at 12,500 rpm
	"hairpin": {"engine": "four", "top": 66.0, "idle": 1300, "red": 13000, "limiter": 13700,
		"primary": 1.95, "gears": [2.60, 1.93, 1.58, 1.36, 1.21, 1.10], "final": 2.80, "tyre": 0.310,
		"rpm": [2000, 3500, 5000, 6500, 8000, 9500, 10500, 11500, 12500, 13100, 13700],
		"nm": [28.0, 40.0, 47.5, 53.0, 58.0, 63.0, 64.5, 63.5, 59.6, 55.0, 47.0],
		"drag": [8.5, 20.0], "inertia": 0.009, "cda": 0.391},
	# 900 twin, long and heavy, 95 kW at 9,200 rpm
	"bellwether": {"engine": "twin", "top": 69.0, "idle": 1050, "red": 9500, "limiter": 10000,
		"primary": 1.75, "gears": [2.45, 1.75, 1.38, 1.14, 0.98, 0.87], "final": 2.93, "tyre": 0.325,
		"rpm": [1500, 2500, 3500, 4500, 5500, 6500, 7300, 8200, 9200, 9600, 10000],
		"nm": [66.0, 80.0, 89.0, 95.0, 100.0, 104.0, 106.0, 104.5, 98.6, 94.0, 83.0],
		"drag": [14.0, 32.0], "inertia": 0.026, "cda": 0.414},
	# 948 cc four, 92 kW at 9,500 rpm, 98 Nm at 7,700
	"suzhal": {"engine": "four", "top": 66.7, "idle": 1150, "red": 10000, "limiter": 10500,
		"primary": 1.72, "gears": [2.60, 1.95, 1.58, 1.34, 1.17, 1.04], "final": 2.69, "tyre": 0.310,
		"rpm": [2000, 3000, 4000, 5000, 6000, 7000, 7700, 8500, 9500, 10000, 10500],
		"nm": [62.0, 75.0, 84.0, 88.0, 92.0, 97.0, 98.0, 96.0, 92.5, 86.0, 78.0],
		"drag": [12.0, 28.0], "inertia": 0.014, "cda": 0.442},
	# 900 four, half fairing, 106 kW at 11,300 rpm
	"lightkeeper": {"engine": "four", "top": 75.0, "idle": 1200, "red": 11500, "limiter": 12100,
		"primary": 1.66, "gears": [2.55, 1.93, 1.58, 1.35, 1.19, 1.08], "final": 2.62, "tyre": 0.313,
		"rpm": [2000, 3500, 5000, 6500, 8000, 9000, 9800, 10700, 11300, 11700, 12100],
		"nm": [54.0, 71.0, 82.0, 89.0, 95.5, 98.5, 98.0, 94.0, 89.5, 85.0, 75.0],
		"drag": [11.0, 27.0], "inertia": 0.013, "cda": 0.363},
	# 1100 four, 128 kW at 11,300 rpm
	"nightjar": {"engine": "four", "top": 80.6, "idle": 1200, "red": 11600, "limiter": 12200,
		"primary": 1.60, "gears": [2.45, 1.89, 1.56, 1.35, 1.20, 1.09], "final": 2.52, "tyre": 0.315,
		"rpm": [2000, 3500, 5000, 6500, 8000, 9000, 9800, 10700, 11300, 11700, 12200],
		"nm": [72.0, 90.0, 101.0, 109.0, 115.5, 118.5, 117.5, 113.0, 108.0, 102.0, 90.0],
		"drag": [14.0, 33.0], "inertia": 0.016, "cda": 0.353},
	# The law's 1000 four with boxes and screen. Its gearing and tune follow the bike it has to catch.
	"patrol": {"engine": "four", "top": 60.7, "idle": 1150, "red": 9500, "limiter": 10000,
		"primary": 1.70, "gears": [2.50, 1.85, 1.50, 1.27, 1.11, 1.00], "final": 2.93, "tyre": 0.315,
		"rpm": [2000, 3000, 4000, 5000, 6000, 7000, 7800, 8500, 9000, 9500, 10000],
		"nm": [70.0, 82.0, 90.0, 95.0, 98.0, 100.0, 99.0, 96.0, 92.5, 86.0, 76.0],
		"drag": [12.0, 28.0], "inertia": 0.016, "cda": 0.56},
}


## Figures for these shop stats. A bike without its own takes those of the same kind of engine with the nearest top speed.
static func of(stats: Dictionary) -> Dictionary:
	var id := String(stats.get("id", ""))
	if BIKES.has(id):
		return BIKES[id]
	var top := float(stats.get("top_speed", 52.8))
	var near := "ditchdog"
	var gap := INF
	for other: String in BIKES:
		var d: Dictionary = BIKES[other]
		if other != "patrol" and d["engine"] == stats.get("engine", "twin") and absf(float(d["top"]) - top) < gap:
			gap = absf(float(d["top"]) - top)
			near = other
	return BIKES[near]
