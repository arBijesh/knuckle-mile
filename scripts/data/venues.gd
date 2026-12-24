class_name Venues
extends RefCounted
## Data for the five venues. Everything a track needs to look and ride differently lives here;
## RoadTrack turns "road" into geometry and Scenery turns "props" into MultiMeshes.
##
## props entries: kind, per_km (both sides together), d = [min, max] metres past the shoulder edge,
## scale = [min, max], and optionally side (-1 left, 1 right), radius (solid radius at scale 1),
## breakable, tint = [Color, Color], range (visible metres), sink (metres into the ground),
## cluster (items per clump), max_slope, afloat (sits on the sea).

const ORDER: Array[String] = ["saltpan", "cutter", "pinehollow", "gullcoast", "ironside"]
const TIER_LENGTHS_M: Array[float] = [5000.0, 7000.0, 9000.0]


static func all() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: String in ORDER:
		out.append(get_venue(id))
	return out


static func get_venue(id: String) -> Dictionary:
	match id:
		"saltpan": return _saltpan()
		"cutter": return _cutter()
		"pinehollow": return _pinehollow()
		"gullcoast": return _gullcoast()
		"ironside": return _ironside()
	push_warning("Venues: unknown venue '%s', using saltpan" % id)
	return _saltpan()


## Race length for a tier (0, 1, 2).
static func length_for_tier(tier: int) -> float:
	return TIER_LENGTHS_M[clampi(tier, 0, TIER_LENGTHS_M.size() - 1)]


## Stable per-venue seed, so a venue is always the same road.
static func seed_for(id: String, tier: int = 0) -> int:
	return 7001 + ORDER.find(id) * 131 + tier * 17


static func _saltpan() -> Dictionary:
	return {
		"id": "saltpan", "name": "Saltpan Flats",
		"blurb": "Long straights, blind crests, and nothing to hide behind.",
		"terrain": "flats", "night": false,
		"road": {
			"straight": [260.0, 620.0], "radius": [260.0, 520.0], "angle_deg": [14.0, 38.0],
			"heading_limit_deg": 48.0, "s_curve_chance": 0.15,
			"hills": [[7.0, 1350.0], [2.6, 460.0]],
			"crest_every": [420.0, 760.0], "crest_amp": [3.6, 4.8], "crest_len": [82.0, 100.0],
		},
		"shoulder": 4.0, "guardrail": false,
		"surface": {
			"asphalt": Color(0.42, 0.40, 0.385), "shoulder": Color(0.63, 0.53, 0.42),
			"centre": Color(0.84, 0.62, 0.18), "edge": Color(0.82, 0.80, 0.75),
			"wear": 0.9, "wet": 0.0, "paved_shoulder": 0.0,
		},
		"ground": {
			"a": Color(0.66, 0.54, 0.41), "b": Color(0.77, 0.69, 0.58), "rock": Color(0.54, 0.38, 0.28),
			"stone": Color(0.64, 0.55, 0.45), "scrub": Color(0.36, 0.33, 0.23),
			"edge": Color(0.62, 0.52, 0.41), "strata": 0.6, "mix_b": 0.55, "stones": 0.45, "cover": 0.45,
			"tex_a": "sand", "tex_b": "dirt",
		},
		"sun": {"azimuth": -34.0, "elevation": 13.0, "color": Color(1.0, 0.80, 0.58), "energy": 2.6},
		"ambient": 0.8,
		"sky": {
			"top": Color(0.24, 0.40, 0.64), "mid": Color(0.60, 0.65, 0.70), "horizon": Color(0.93, 0.79, 0.62),
			"cloud": Color(0.98, 0.88, 0.78), "cloud_cover": 0.36, "ridge": Color(0.52, 0.44, 0.45),
			"ridge_height": 0.040, "ridge_mesa": 1.0, "stars": 0.0, "glow": Color(1.0, 0.72, 0.42),
		},
		"fog": {"color": Color(0.85, 0.72, 0.58), "density": 0.0006, "sun_scatter": 0.25, "aerial": 0.4},
		"exposure": 1.0,
		"overhead": "sign_gantry", "overhead_every": [780.0, 1100.0],
		"poles": {"every": 48.0, "side": 1, "d": 7.0},
		"props": [
			{"kind": "cactus", "per_km": 34, "d": [5.0, 90.0], "scale": [0.7, 1.4], "radius": 0.35, "max_slope": 0.6},
			{"kind": "scrub", "per_km": 900, "d": [0.8, 60.0], "scale": [0.45, 1.4], "tint": [Color(0.95, 0.88, 0.68), Color(0.78, 0.82, 0.62)], "range": 420.0, "cluster": 4},
			{"kind": "dry_grass", "per_km": 1700, "d": [0.1, 14.0], "scale": [0.5, 1.0], "tint": [Color(1.15, 1.0, 0.70), Color(1.0, 0.92, 0.66)], "range": 130.0, "cluster": 3},
			{"kind": "rock", "per_km": 120, "d": [3.0, 110.0], "scale": [0.25, 1.9], "radius": 0.8, "tint": [Color(0.66, 0.50, 0.38), Color(0.76, 0.62, 0.49)], "sink": 0.25, "cluster": 3},
			{"kind": "mesa", "per_km": 3.0, "d": [260.0, 560.0], "scale": [0.6, 1.5], "tint": [Color(0.64, 0.43, 0.32), Color(0.72, 0.52, 0.40)], "sink": 6.0, "range": 2600.0},
			{"kind": "drums", "per_km": 2.0, "d": [2.5, 12.0], "scale": [1.0, 1.0], "radius": 0.9},
			{"kind": "windpump", "per_km": 1.3, "d": [18.0, 60.0], "scale": [0.9, 1.2], "radius": 1.6},
			{"kind": "shack", "per_km": 1.4, "d": [16.0, 40.0], "scale": [0.9, 1.2], "radius": 4.0, "tint": [Color(0.72, 0.66, 0.57), Color(0.60, 0.65, 0.63)]},
		],
		"billboards_per_km": 2.0,
	}


static func _cutter() -> Dictionary:
	return {
		"id": "cutter", "name": "Cutter's Gorge",
		"blurb": "Tight bends cut through red stone. The rail is older than you.",
		"terrain": "gorge", "night": false,
		"road": {
			"straight": [45.0, 150.0], "radius": [62.0, 150.0], "angle_deg": [32.0, 88.0],
			"heading_limit_deg": 62.0, "s_curve_chance": 0.55,
			"hills": [[12.0, 900.0], [3.2, 310.0]],
			"crest_every": [900.0, 1500.0], "crest_amp": [2.8, 3.6], "crest_len": [78.0, 92.0],
		},
		"shoulder": 1.8, "guardrail": true,
		"surface": {
			"asphalt": Color(0.38, 0.37, 0.365), "shoulder": Color(0.52, 0.40, 0.32),
			"centre": Color(0.85, 0.64, 0.20), "edge": Color(0.86, 0.85, 0.82),
			"wear": 0.7, "wet": 0.0, "paved_shoulder": 0.25,
		},
		"ground": {
			"a": Color(0.56, 0.38, 0.28), "b": Color(0.65, 0.49, 0.37), "rock": Color(0.57, 0.35, 0.25),
			"stone": Color(0.60, 0.43, 0.33), "scrub": Color(0.31, 0.31, 0.19),
			"edge": Color(0.55, 0.41, 0.32), "strata": 0.9, "mix_b": 0.45, "stones": 0.75, "cover": 0.35,
			"tex_a": "dirt", "tex_b": "drygrass",
		},
		"sun": {"azimuth": 38.0, "elevation": 56.0, "color": Color(1.0, 0.96, 0.90), "energy": 2.8},
		"ambient": 0.9,
		"sky": {
			"top": Color(0.17, 0.36, 0.66), "mid": Color(0.44, 0.62, 0.82), "horizon": Color(0.77, 0.82, 0.86),
			"cloud": Color(0.98, 0.98, 0.97), "cloud_cover": 0.36, "ridge": Color(0.55, 0.48, 0.47),
			"ridge_height": 0.05, "ridge_mesa": 1.0, "stars": 0.0, "glow": Color(1.0, 0.94, 0.84),
		},
		"fog": {"color": Color(0.74, 0.74, 0.75), "density": 0.0007, "sun_scatter": 0.05, "aerial": 0.4},
		"exposure": 0.9,
		"overhead": "rock_arch", "overhead_every": [820.0, 1200.0],
		"props": [
			{"kind": "rock", "per_km": 300, "d": [2.6, 42.0], "scale": [0.2, 1.7], "radius": 0.8, "tint": [Color(0.60, 0.40, 0.29), Color(0.70, 0.52, 0.40)], "sink": 0.25, "cluster": 4, "max_slope": 1.1},
			{"kind": "scrub", "per_km": 760, "d": [1.0, 45.0], "scale": [0.4, 1.3], "tint": [Color(0.72, 0.85, 0.58), Color(0.95, 0.90, 0.62)], "range": 380.0, "cluster": 4, "max_slope": 1.0},
			{"kind": "dry_grass", "per_km": 1500, "d": [0.7, 9.0], "scale": [0.5, 1.1], "tint": [Color(1.05, 0.98, 0.66), Color(0.86, 0.95, 0.60)], "range": 120.0, "cluster": 3, "max_slope": 0.7},
			{"kind": "juniper", "per_km": 110, "d": [5.0, 120.0], "scale": [0.6, 1.3], "radius": 0.35, "tint": [Color(0.8, 0.95, 0.75), Color(1.0, 1.0, 0.85)], "max_slope": 0.9},
			{"kind": "hoodoo", "per_km": 12, "d": [20.0, 150.0], "scale": [0.7, 2.0], "tint": [Color(0.66, 0.42, 0.31), Color(0.74, 0.53, 0.41)], "sink": 1.0, "range": 1200.0, "max_slope": 0.9},
		],
		"billboards_per_km": 0.8,
	}


static func _pinehollow() -> Dictionary:
	return {
		"id": "pinehollow", "name": "Pine Hollow",
		"blurb": "The hills throw you. The trees catch you.",
		"terrain": "forest", "night": false,
		"road": {
			"straight": [90.0, 260.0], "radius": [130.0, 300.0], "angle_deg": [18.0, 55.0],
			"heading_limit_deg": 52.0, "s_curve_chance": 0.35,
			"hills": [[10.0, 620.0], [4.0, 250.0]],
			"crest_every": [300.0, 520.0], "crest_amp": [3.6, 4.8], "crest_len": [76.0, 94.0],
		},
		"shoulder": 2.4, "guardrail": false,
		"surface": {
			"asphalt": Color(0.33, 0.335, 0.34), "shoulder": Color(0.38, 0.35, 0.30),
			"centre": Color(0.82, 0.81, 0.77), "edge": Color(0.80, 0.80, 0.78),
			"wear": 0.6, "wet": 0.35, "paved_shoulder": 0.0,
		},
		"ground": {
			"a": Color(0.27, 0.31, 0.16), "b": Color(0.37, 0.35, 0.21), "rock": Color(0.37, 0.36, 0.34),
			"stone": Color(0.40, 0.38, 0.33), "scrub": Color(0.17, 0.22, 0.13),
			"edge": Color(0.37, 0.33, 0.28), "strata": 0.15, "mix_b": 0.75, "stones": 0.15, "cover": 1.0,
			"tex_a": "drygrass", "tex_b": "grass",
		},
		"sun": {"azimuth": -50.0, "elevation": 42.0, "color": Color(0.95, 0.97, 1.0), "energy": 1.1},
		"ambient": 1.1,
		"sky": {
			"top": Color(0.50, 0.55, 0.60), "mid": Color(0.64, 0.68, 0.71), "horizon": Color(0.76, 0.79, 0.80),
			"cloud": Color(0.84, 0.87, 0.89), "cloud_cover": 0.80, "ridge": Color(0.38, 0.45, 0.45),
			"ridge_height": 0.075, "ridge_mesa": 0.0, "stars": 0.0, "glow": Color(0.90, 0.92, 0.92),
		},
		"fog": {"color": Color(0.70, 0.74, 0.75), "density": 0.0018, "sun_scatter": 0.0, "aerial": 0.25},
		"exposure": 1.05,
		"overhead": "timber_bridge", "overhead_every": [850.0, 1250.0],
		"poles": {"every": 52.0, "side": -1, "d": 5.0},
		"props": [
			{"kind": "conifer", "per_km": 620, "d": [6.0, 75.0], "scale": [0.7, 1.5], "radius": 0.42, "tint": [Color(0.80, 0.92, 0.84), Color(1.05, 1.05, 0.85)], "sink": 0.3},
			{"kind": "conifer", "per_km": 460, "d": [75.0, 260.0], "scale": [1.0, 1.8], "tint": [Color(0.72, 0.86, 0.80), Color(0.95, 1.0, 0.84)], "sink": 0.5, "far_only": true},
			{"kind": "broadleaf", "per_km": 70, "d": [6.0, 40.0], "scale": [0.7, 1.2], "radius": 0.4, "tint": [Color(1.1, 1.0, 0.7), Color(1.45, 0.95, 0.55)], "sink": 0.2},
			{"kind": "grass", "per_km": 4200, "d": [0.0, 11.0], "scale": [0.6, 1.3], "tint": [Color(0.82, 0.95, 0.70), Color(1.12, 1.02, 0.72)], "range": 130.0},
			{"kind": "fern", "per_km": 1000, "d": [3.0, 26.0], "scale": [0.6, 1.4], "tint": [Color(0.85, 1.0, 0.75), Color(1.1, 1.05, 0.7)], "range": 170.0, "cluster": 4},
			{"kind": "rock", "per_km": 60, "d": [3.5, 40.0], "scale": [0.3, 1.6], "radius": 0.8, "tint": [Color(0.42, 0.42, 0.39), Color(0.52, 0.51, 0.48)], "sink": 0.3, "cluster": 2},
			{"kind": "logpile", "per_km": 4, "d": [4.0, 12.0], "scale": [0.9, 1.2], "radius": 1.9},
			{"kind": "shack", "per_km": 1.8, "d": [14.0, 26.0], "scale": [1.0, 1.25], "radius": 4.0, "tint": [Color(0.44, 0.35, 0.28), Color(0.46, 0.43, 0.38)]},
		],
		"billboards_per_km": 1.2,
	}


static func _gullcoast() -> Dictionary:
	return {
		"id": "gullcoast", "name": "Gull Coast",
		"blurb": "Fast sweepers above the water, last light in your eyes.",
		"terrain": "coast", "night": false, "sea_level": -17.0,
		"road": {
			"straight": [70.0, 230.0], "radius": [170.0, 380.0], "angle_deg": [28.0, 72.0],
			"heading_limit_deg": 50.0, "s_curve_chance": 0.45,
			"hills": [[7.0, 1050.0], [2.4, 420.0]],
			"crest_every": [800.0, 1300.0], "crest_amp": [3.2, 4.2], "crest_len": [80.0, 96.0],
		},
		"shoulder": 2.4, "guardrail": true,
		"surface": {
			"asphalt": Color(0.375, 0.37, 0.375), "shoulder": Color(0.49, 0.46, 0.42),
			"centre": Color(0.86, 0.85, 0.82), "edge": Color(0.86, 0.85, 0.83),
			"wear": 0.55, "wet": 0.15, "paved_shoulder": 0.4,
		},
		"ground": {
			"a": Color(0.44, 0.40, 0.29), "b": Color(0.37, 0.35, 0.22), "rock": Color(0.42, 0.39, 0.37),
			"stone": Color(0.47, 0.43, 0.37), "scrub": Color(0.27, 0.27, 0.17),
			"edge": Color(0.49, 0.45, 0.39), "strata": 0.6, "mix_b": 0.45, "stones": 0.45, "cover": 1.0, "beach": Color(0.62, 0.58, 0.51),
			"tex_a": "drygrass", "tex_b": "grass",
		},
		"sun": {"azimuth": 33.0, "elevation": 9.0, "color": Color(1.0, 0.70, 0.49), "energy": 2.2},
		"ambient": 1.0,
		"sky": {
			"top": Color(0.24, 0.30, 0.47), "mid": Color(0.58, 0.51, 0.58), "horizon": Color(0.95, 0.68, 0.50),
			"cloud": Color(0.90, 0.64, 0.58), "cloud_cover": 0.46, "ridge": Color(0.42, 0.37, 0.44),
			"ridge_height": 0.022, "ridge_mesa": 0.0, "stars": 0.08, "glow": Color(1.0, 0.56, 0.32),
		},
		"fog": {"color": Color(0.74, 0.58, 0.54), "density": 0.0007, "sun_scatter": 0.25, "aerial": 0.4},
		"exposure": 1.1,
		"overhead": "banner_span", "overhead_every": [800.0, 1200.0],
		"props": [
			{"kind": "palm", "per_km": 52, "d": [1.8, 11.0], "scale": [0.8, 1.3], "radius": 0.3, "side": -1, "max_slope": 0.7},
			{"kind": "palm", "per_km": 20, "d": [2.4, 12.0], "scale": [0.8, 1.25], "radius": 0.3, "side": 1, "max_slope": 0.7},
			{"kind": "broadleaf", "per_km": 110, "d": [20.0, 170.0], "scale": [0.6, 1.2], "side": -1, "radius": 0.4, "tint": [Color(0.85, 0.95, 0.7), Color(1.0, 1.0, 0.75)]},
			{"kind": "scrub", "per_km": 520, "d": [1.5, 60.0], "scale": [0.5, 1.5], "tint": [Color(0.70, 0.82, 0.55), Color(0.92, 0.92, 0.62)], "range": 380.0, "cluster": 4},
			{"kind": "grass", "per_km": 3600, "d": [0.0, 12.0], "scale": [0.6, 1.3], "tint": [Color(1.1, 1.02, 0.72), Color(1.35, 1.12, 0.78)], "range": 130.0},
			{"kind": "rock", "per_km": 130, "d": [4.0, 100.0], "scale": [0.4, 2.4], "radius": 0.8, "side": 1, "tint": [Color(0.47, 0.43, 0.41), Color(0.58, 0.53, 0.49)], "sink": 0.3, "cluster": 3},
			{"kind": "beach_house", "per_km": 9, "d": [16.0, 40.0], "scale": [0.9, 1.25], "radius": 5.0, "side": -1, "tint": [Color(0.82, 0.77, 0.71), Color(0.64, 0.72, 0.74)]},
			{"kind": "sea_stack", "per_km": 4, "d": [150.0, 420.0], "scale": [0.7, 1.8], "side": 1, "tint": [Color(0.44, 0.39, 0.37), Color(0.53, 0.47, 0.44)], "sink": 3.0, "range": 2200.0},
			{"kind": "sailboat", "per_km": 3, "d": [170.0, 520.0], "scale": [0.9, 1.5], "side": 1, "afloat": true, "range": 1500.0},
			{"kind": "beacon", "per_km": 0.35, "d": [34.0, 50.0], "scale": [1.0, 1.0], "side": 1, "range": 2600.0},
		],
		"billboards_per_km": 1.5,
	}


static func _ironside() -> Dictionary:
	return {
		"id": "ironside", "name": "Ironside",
		"blurb": "Night shift. Cross streets, wet tar, and everyone is in a hurry.",
		"terrain": "city", "night": true,
		"road": {
			"straight": [160.0, 420.0], "radius": [150.0, 280.0], "angle_deg": [14.0, 42.0],
			"heading_limit_deg": 34.0, "s_curve_chance": 0.2,
			"hills": [[4.0, 1150.0], [1.1, 420.0]],
			"crest_every": [650.0, 1100.0], "crest_amp": [3.4, 4.2], "crest_len": [80.0, 94.0],
		},
		"shoulder": 2.6, "guardrail": false,
		"surface": {
			"asphalt": Color(0.27, 0.275, 0.285), "shoulder": Color(0.42, 0.42, 0.42),
			"centre": Color(0.86, 0.65, 0.22), "edge": Color(0.82, 0.83, 0.85),
			"wear": 0.8, "wet": 0.85, "paved_shoulder": 1.0,
		},
		"ground": {
			"a": Color(0.27, 0.27, 0.275), "b": Color(0.34, 0.335, 0.33), "rock": Color(0.30, 0.29, 0.29),
			"stone": Color(0.33, 0.33, 0.33), "scrub": Color(0.25, 0.25, 0.25),
			"edge": Color(0.36, 0.36, 0.365), "strata": 0.0, "mix_b": 0.0, "stones": 0.0, "cover": 0.0,
			"tex_a": "concrete", "tex_b": "concrete",
		},
		"sun": {"azimuth": -120.0, "elevation": 38.0, "color": Color(0.62, 0.72, 1.0), "energy": 0.16},
		"ambient": 1.0,
		"sky": {
			"top": Color(0.035, 0.045, 0.085), "mid": Color(0.09, 0.09, 0.14), "horizon": Color(0.27, 0.20, 0.17),
			"cloud": Color(0.21, 0.17, 0.18), "cloud_cover": 0.55, "ridge": Color(0.06, 0.06, 0.09),
			"ridge_height": 0.05, "ridge_mesa": 1.0, "stars": 0.35, "glow": Color(0.38, 0.46, 0.66),
		},
		"fog": {"color": Color(0.17, 0.14, 0.14), "density": 0.0016, "sun_scatter": 0.0, "aerial": 0.0},
		"exposure": 1.25,
		"lamps": {"every": 34.0, "color": Color(1.0, 0.72, 0.44), "energy": 1.1},
		"crossing_every": [330.0, 560.0],
		"overhead": "pipe_bridge", "overhead_every": [480.0, 760.0],
		"props": [
			{"kind": "bin", "per_km": 26, "d": [0.4, 2.2], "scale": [0.9, 1.1], "radius": 0.35, "breakable": true},
			{"kind": "crate_stack", "per_km": 14, "d": [1.8, 3.6], "scale": [0.8, 1.2], "radius": 0.9, "range": 500.0},
			{"kind": "hydrant", "per_km": 14, "d": [0.4, 0.9], "scale": [1.0, 1.0], "radius": 0.2, "breakable": true, "range": 220.0},
			{"kind": "chimney", "per_km": 6, "d": [85.0, 260.0], "scale": [0.8, 1.6], "range": 1800.0},
			{"kind": "tank", "per_km": 7, "d": [75.0, 170.0], "scale": [0.8, 1.5], "range": 1100.0},
			{"kind": "crane", "per_km": 1.6, "d": [120.0, 260.0], "scale": [1.0, 1.4], "range": 2000.0},
		],
		"billboards_per_km": 3.0,
	}
