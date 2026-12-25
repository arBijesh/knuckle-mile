class_name Venues
extends RefCounted
## Data for the five venues. Everything a track needs to look and ride differently lives here;
## RoadTrack turns "road" into geometry and Scenery turns "props" into MultiMeshes.
##
## props entries: kind, per_km (attempts, both sides together), d = [min, max] metres past the shoulder edge,
## scale = [min, max], and optionally side (-1 left, 1 right), radius (solid radius at scale 1), breakable,
## tint, range (visible metres), sink (metres into the ground at scale 1), max_slope, clump (0..1.5, gathers into
## thickets), bias (above 1 = more near the road), small (above 1 = more small ones), lean, skirt, line (runs).
## "flora" tints the scanned plants, "stone" the scanned rocks, "grass" feeds road_grass.gdshader.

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
			"hills": [[9.0, 1350.0], [1.6, 460.0]],
			"crest_every": [420.0, 760.0], "crest_top": [15.0, 56.0], "crest_slope": [0.036, 0.050],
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
		"flora": {
			"silver_bush": [Color(0.92, 0.95, 0.80), Color(1.08, 0.98, 0.78)],
			"heath": [Color(1.12, 1.08, 0.80), Color(1.40, 1.20, 0.84)],
			"weed": [Color(0.95, 0.86, 0.58), Color(1.10, 0.85, 0.55)],
			"low_weed": [Color(1.10, 1.00, 0.75), Color(1.25, 1.00, 0.72)],
			"thicket": [Color(0.55, 0.53, 0.36), Color(0.72, 0.62, 0.42)],
		},
		"stone": {"tint": Color(1.00, 0.80, 0.64), "keep": 0.55, "gain": 1.25},
		"grass": {"density": 0.3, "patchy": 1.1, "dry": 0.95, "tall": 0.85, "reach": 22.0, "straw_a": Color(0.62, 0.53, 0.37), "straw_b": Color(0.76, 0.67, 0.49)},
		"signs": ["SALTPAN 12", "LAST WATER 40", "DRY SPOKE 8", "BONEYARD RD"],
		"props": [
			{"kind": "silver_bush", "per_km": 1100, "d": [1.5, 70.0], "scale": [0.45, 1.2], "bias": 1.6, "clump": 1.0, "lean": 0.4, "sink": 0.04, "range": 260.0},
			{"kind": "heath", "per_km": 1500, "d": [1.0, 40.0], "scale": [0.8, 2.0], "bias": 1.7, "clump": 0.7, "lean": 0.5, "sink": 0.03, "range": 80.0},
			{"kind": "weed", "per_km": 700, "d": [0.3, 8.0], "scale": [0.6, 1.3], "bias": 1.5, "lean": 0.6, "range": 45.0},
			{"kind": "low_weed", "per_km": 500, "d": [0.3, 8.0], "scale": [0.6, 1.3], "bias": 1.5, "lean": 0.6, "range": 40.0},
			{"kind": "thicket", "per_km": 500, "d": [60.0, 420.0], "scale": [1.0, 2.6], "clump": 1.0, "lean": 0.4, "sink": 0.1, "range": 1000.0},
			{"kind": "rock", "per_km": 260, "d": [4.0, 120.0], "scale": [0.25, 2.4], "radius": 0.7, "small": 2.5, "lean": 0.7, "sink": 0.1, "clump": 0.6, "range": 600.0},
			{"kind": "butte", "per_km": 3.0, "d": [480.0, 1500.0], "scale": [9.0, 17.0], "sink": 0.5, "range": 3600.0, "max_slope": 2.0},
			{"kind": "dead_trunk", "per_km": 10, "d": [4.0, 30.0], "scale": [0.8, 1.4], "radius": 0.5, "range": 250.0},
			{"kind": "drums", "per_km": 2.0, "d": [2.5, 12.0], "scale": [1.0, 1.0], "radius": 0.9},
			{"kind": "windpump", "per_km": 1.3, "d": [18.0, 60.0], "scale": [0.9, 1.2], "radius": 1.6},
			{"kind": "water_tower", "per_km": 0.7, "d": [25.0, 80.0], "scale": [1.0, 1.2], "radius": 2.5},
			{"kind": "shack", "per_km": 1.0, "d": [45.0, 110.0], "scale": [0.95, 1.1], "radius": 6.0, "faces_road": true, "sink": 0.15},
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
			"hills": [[11.0, 1100.0], [1.2, 390.0]],
			"crest_every": [900.0, 1500.0], "crest_top": [16.0, 46.0], "crest_slope": [0.034, 0.046],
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
		"overhead": "timber_bridge", "overhead_every": [820.0, 1200.0],
		"flora": {
			"silver_bush": [Color(0.80, 0.90, 0.62), Color(1.00, 0.92, 0.66)],
			"bush": [Color(0.70, 0.80, 0.50), Color(0.95, 0.88, 0.58)],
			"heath": [Color(1.05, 1.10, 0.72), Color(1.38, 1.18, 0.74)],
			"weed": [Color(0.90, 0.86, 0.56), Color(1.08, 0.84, 0.52)],
			"thicket": [Color(0.46, 0.50, 0.31), Color(0.64, 0.56, 0.36)],
			"tree": [Color(0.55, 0.68, 0.42), Color(0.80, 0.80, 0.50)],
		},
		"stone": {"tint": Color(1.00, 0.68, 0.50), "keep": 0.45, "gain": 1.9},
		"grass": {"density": 0.45, "patchy": 1.1, "dry": 0.75, "tall": 0.9, "reach": 20.0, "straw_a": Color(0.60, 0.49, 0.33), "straw_b": Color(0.72, 0.61, 0.43)},
		"signs": ["CUTTER'S GORGE", "OLD QUARRY 6", "REDWALL PASS", "RIM ROAD"],
		"props": [
			{"kind": "cliff", "per_km": 0, "d": [4.5, 6.5], "scale": [1.0, 1.7], "line": [7.0, 28.0, 110.0, 6.0, 60.0], "walls_only": true, "wander": 0.8, "twist": 0.5, "sink": -1.6, "range": 1400.0},
			{"kind": "silver_bush", "per_km": 900, "d": [1.2, 50.0], "scale": [0.45, 1.25], "bias": 1.7, "clump": 1.0, "lean": 0.4, "sink": 0.04, "range": 260.0, "max_slope": 1.0},
			{"kind": "bush", "per_km": 420, "d": [3.0, 60.0], "scale": [0.5, 1.3], "bias": 1.5, "clump": 1.0, "lean": 0.35, "sink": 0.05, "range": 300.0, "skirt": "heath", "max_slope": 0.9},
			{"kind": "heath", "per_km": 1500, "d": [0.9, 45.0], "scale": [0.8, 1.8], "bias": 1.8, "clump": 0.8, "lean": 0.5, "sink": 0.03, "range": 80.0, "max_slope": 1.0},
			{"kind": "weed", "per_km": 700, "d": [0.3, 7.0], "scale": [0.6, 1.3], "bias": 1.5, "lean": 0.6, "range": 45.0},
			{"kind": "thicket", "per_km": 650, "d": [45.0, 420.0], "scale": [1.2, 3.2], "clump": 1.0, "lean": 0.4, "sink": 0.1, "range": 1000.0, "max_slope": 1.0},
			{"kind": "tree", "per_km": 70, "d": [8.0, 150.0], "scale": [0.18, 0.34], "radius": 1.0, "sink": 0.3, "max_slope": 0.8, "range": 1200.0},
			{"kind": "rock", "per_km": 620, "d": [2.6, 60.0], "scale": [0.25, 2.6], "radius": 0.7, "small": 2.4, "lean": 0.6, "sink": 0.1, "range": 600.0, "max_slope": 1.2},
			{"kind": "butte", "per_km": 3.5, "d": [420.0, 1500.0], "scale": [7.0, 13.0], "sink": 0.6, "range": 3600.0, "max_slope": 2.0},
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
			"hills": [[10.0, 1000.0], [1.3, 410.0]],
			"crest_every": [300.0, 520.0], "crest_top": [14.0, 56.0], "crest_slope": [0.040, 0.052],
		},
		"shoulder": 2.4, "guardrail": false,
		"surface": {
			"asphalt": Color(0.33, 0.335, 0.34), "shoulder": Color(0.38, 0.35, 0.30),
			"centre": Color(0.82, 0.81, 0.77), "edge": Color(0.80, 0.80, 0.78),
			"wear": 0.6, "wet": 0.24, "paved_shoulder": 0.0,
		},
		"ground": {
			"a": Color(0.25, 0.26, 0.15), "b": Color(0.31, 0.30, 0.19), "rock": Color(0.37, 0.36, 0.34),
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
		"flora": {
			"tree": [Color(0.95, 0.80, 0.36), Color(1.15, 0.68, 0.30)],
			"bush": [Color(0.55, 0.68, 0.42), Color(0.85, 0.82, 0.48)],
			"heath": [Color(0.90, 1.02, 0.66), Color(1.20, 1.05, 0.66)],
			"weed": [Color(0.72, 0.80, 0.50), Color(0.95, 0.82, 0.50)],
		},
		"stone": {"tint": Color(0.88, 0.90, 0.86), "keep": 0.25, "gain": 0.9},
		"grass": {"density": 1.0, "patchy": 0.6, "dry": 0.1, "tall": 1.25, "reach": 26.0, "green_a": Color(0.22, 0.29, 0.13), "green_b": Color(0.33, 0.39, 0.18), "straw_a": Color(0.44, 0.41, 0.25), "straw_b": Color(0.56, 0.51, 0.33)},
		"signs": ["PINE HOLLOW", "SAWMILL RD 3", "CAMP TINDER 9", "LOOKOUT 5"],
		"props": [
			{"kind": "conifer", "per_km": 1100, "d": [4.0, 80.0], "scale": [0.55, 1.25], "radius": 0.4, "sink": 0.25, "bias": 1.2, "range": 1100.0, "tint": [Color(0.80, 0.92, 0.84), Color(1.05, 1.05, 0.85)]},
			{"kind": "conifer_far", "per_km": 1500, "d": [70.0, 640.0], "scale": [0.8, 1.5], "sink": 0.5, "range": 2200.0, "max_slope": 1.2, "tint": [Color(0.62, 0.74, 0.66), Color(0.88, 0.94, 0.78)]},
			{"kind": "tree", "per_km": 90, "d": [7.0, 60.0], "scale": [0.24, 0.46], "radius": 1.0, "sink": 0.3, "range": 1200.0},
			{"kind": "bush", "per_km": 800, "d": [2.2, 45.0], "scale": [0.5, 1.5], "bias": 1.6, "clump": 0.9, "lean": 0.35, "sink": 0.05, "range": 300.0, "skirt": "heath"},
			{"kind": "heath", "per_km": 1500, "d": [1.0, 40.0], "scale": [0.8, 1.9], "bias": 1.6, "clump": 0.6, "lean": 0.5, "sink": 0.03, "range": 80.0},
			{"kind": "fern", "per_km": 1600, "d": [2.0, 30.0], "scale": [0.9, 2.2], "bias": 1.6, "lean": 0.6, "range": 90.0, "tint": [Color(0.75, 0.90, 0.62), Color(1.0, 0.98, 0.62)]},
			{"kind": "weed", "per_km": 800, "d": [0.3, 8.0], "scale": [0.6, 1.4], "bias": 1.4, "lean": 0.6, "range": 45.0},
			{"kind": "rock", "per_km": 220, "d": [3.0, 50.0], "scale": [0.3, 2.2], "radius": 0.7, "small": 2.2, "lean": 0.6, "sink": 0.12, "range": 500.0},
			{"kind": "dead_trunk", "per_km": 36, "d": [3.0, 30.0], "scale": [0.9, 2.2], "radius": 0.5, "range": 300.0, "lean": 1.0},
			{"kind": "logpile", "per_km": 4, "d": [5.0, 12.0], "scale": [0.9, 1.2], "radius": 1.9},
			{"kind": "cabin", "per_km": 2.0, "d": [16.0, 30.0], "scale": [1.0, 1.15], "radius": 5.5, "faces_road": true, "sink": 0.2},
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
			"hills": [[8.0, 1050.0], [1.5, 430.0]],
			"crest_every": [800.0, 1300.0], "crest_top": [16.0, 54.0], "crest_slope": [0.034, 0.048],
		},
		"shoulder": 2.4, "guardrail": true,
		"surface": {
			"asphalt": Color(0.375, 0.37, 0.375), "shoulder": Color(0.49, 0.46, 0.42),
			"centre": Color(0.85, 0.63, 0.20), "edge": Color(0.86, 0.85, 0.83),
			"wear": 0.6, "wet": 0.0, "paved_shoulder": 0.4,
		},
		"ground": {
			"a": Color(0.52, 0.44, 0.30), "b": Color(0.43, 0.38, 0.25), "rock": Color(0.42, 0.39, 0.37),
			"stone": Color(0.47, 0.43, 0.37), "scrub": Color(0.27, 0.27, 0.17),
			"edge": Color(0.49, 0.45, 0.39), "strata": 0.6, "mix_b": 0.45, "stones": 0.45, "cover": 1.0, "beach": Color(0.62, 0.58, 0.51),
			"tex_a": "drygrass", "tex_b": "grass",
		},
		"sun": {"azimuth": 44.0, "elevation": 9.5, "color": Color(1.0, 0.70, 0.49), "energy": 2.2},
		"ambient": 1.0,
		"sky": {
			"top": Color(0.24, 0.30, 0.47), "mid": Color(0.58, 0.51, 0.58), "horizon": Color(0.95, 0.68, 0.50),
			"cloud": Color(0.90, 0.64, 0.58), "cloud_cover": 0.46, "ridge": Color(0.42, 0.37, 0.44),
			"ridge_height": 0.022, "ridge_mesa": 0.0, "stars": 0.08, "glow": Color(1.0, 0.56, 0.32),
		},
		"fog": {"color": Color(0.74, 0.58, 0.54), "density": 0.0007, "sun_scatter": 0.25, "aerial": 0.4},
		"exposure": 1.1,
		"overhead": "sign_gantry", "overhead_every": [800.0, 1200.0],
		"flora": {
			"bush": [Color(0.78, 0.86, 0.60), Color(1.00, 0.92, 0.66)],
			"silver_bush": [Color(0.92, 0.98, 0.80), Color(1.05, 0.98, 0.78)],
			"heath": [Color(1.05, 1.12, 0.78), Color(1.35, 1.18, 0.78)],
			"weed": [Color(0.80, 0.78, 0.55), Color(1.05, 0.80, 0.50)],
			"low_weed": [Color(1.00, 1.00, 1.00), Color(1.20, 1.00, 0.70)],
			"thicket": [Color(0.42, 0.47, 0.30), Color(0.62, 0.56, 0.36)],
			"tree": [Color(0.62, 0.74, 0.45), Color(0.86, 0.82, 0.50)],
		},
		"stone": {"tint": Color(0.99, 0.95, 0.90), "keep": 0.33, "gain": 1.15},
		"grass": {"density": 0.5, "patchy": 0.9, "dry": 0.5},
		"signs": ["GULL COAST", "LANTERN BAY 7", "NORTH STRAND 15", "CHANDLER POINT"],
		"poles": {"every": 46.0, "side": -1, "d": 7.0},
		"props": [
			{"kind": "bush", "per_km": 750, "d": [1.5, 75.0], "scale": [0.55, 1.7], "bias": 1.7, "clump": 1.0, "lean": 0.35, "sink": 0.05, "range": 300.0, "skirt": "heath"},
			{"kind": "silver_bush", "per_km": 600, "d": [1.5, 70.0], "scale": [0.5, 1.3], "bias": 1.7, "clump": 1.0, "lean": 0.4, "sink": 0.04, "range": 240.0},
			{"kind": "heath", "per_km": 1200, "d": [1.0, 60.0], "scale": [0.8, 1.9], "bias": 1.8, "clump": 1.0, "lean": 0.5, "sink": 0.03, "range": 80.0},
			{"kind": "weed", "per_km": 900, "d": [0.35, 7.5], "scale": [0.6, 1.35], "bias": 1.5, "lean": 0.6, "range": 45.0},
			{"kind": "low_weed", "per_km": 700, "d": [0.35, 7.5], "scale": [0.6, 1.35], "bias": 1.5, "lean": 0.6, "range": 40.0},
			{"kind": "thicket", "per_km": 550, "d": [60.0, 600.0], "scale": [1.6, 4.2], "side": -1, "clump": 1.0, "lean": 0.4, "sink": 0.1, "range": 900.0},
			{"kind": "tree", "per_km": 80, "d": [12.0, 110.0], "scale": [0.26, 0.48], "side": -1, "radius": 1.0, "sink": 0.3, "range": 1500.0},
			{"kind": "tree", "per_km": 60, "d": [110.0, 560.0], "scale": [0.24, 0.45], "side": -1, "sink": 0.3, "range": 1500.0, "clump": 0.8},
			{"kind": "tree", "per_km": 26, "d": [9.0, 26.0], "scale": [0.2, 0.3], "side": 1, "radius": 1.0, "sink": 0.3, "range": 1500.0},
			{"kind": "rock", "per_km": 280, "d": [4.0, 70.0], "scale": [0.3, 2.3], "radius": 0.7, "small": 2.5, "lean": 0.7, "sink": 0.12, "range": 600.0},
			{"kind": "rock", "per_km": 260, "d": [35.0, 110.0], "scale": [0.8, 4.2], "side": 1, "small": 1.6, "lean": 0.4, "sink": 0.12, "range": 1200.0, "above_sea": -2.0},
			{"kind": "sea_stack", "per_km": 2.5, "d": [130.0, 420.0], "scale": [1.4, 3.2], "side": 1, "sink": 0.2, "range": 2600.0, "above_sea": -30.0, "max_slope": 2.0},
			{"kind": "house", "per_km": 2.5, "d": [45.0, 100.0], "scale": [1.0, 1.1], "radius": 8.0, "side": -1, "faces_road": true, "sink": 0.25, "max_slope": 0.3},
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
			"hills": [[4.0, 1150.0], [1.0, 420.0]],
			"crest_every": [650.0, 1100.0], "crest_top": [16.0, 48.0], "crest_slope": [0.032, 0.044],
		},
		"shoulder": 2.6, "guardrail": false,
		"surface": {
			"asphalt": Color(0.36, 0.365, 0.375), "shoulder": Color(0.42, 0.42, 0.42),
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
		"lamps": {"every": 34.0, "color": Color(1.0, 0.84, 0.64), "energy": 3.4},
		"crossing_every": [330.0, 560.0],
		"overhead": "pipe_bridge", "overhead_every": [480.0, 760.0],
		"signs": ["FOUNDRY ST", "DOCK 9", "IRONSIDE CTR", "MILL BRIDGE"],
		"props": [
			{"kind": "bin", "per_km": 30, "d": [0.5, 2.2], "scale": [0.9, 1.1], "radius": 0.35, "breakable": true, "range": 260.0},
			{"kind": "utility_box", "per_km": 16, "d": [2.6, 3.6], "scale": [1.0, 1.2], "radius": 0.5, "faces_road": true, "range": 300.0},
			{"kind": "crate_stack", "per_km": 12, "d": [2.2, 3.4], "scale": [0.8, 1.1], "radius": 0.9, "range": 400.0},
			{"kind": "hydrant", "per_km": 14, "d": [0.4, 0.9], "scale": [1.0, 1.0], "radius": 0.2, "breakable": true, "range": 220.0},
			{"kind": "barrier", "per_km": 0, "d": [0.6, 0.9], "scale": [1.0, 1.0], "line": [1.62, 8.0, 26.0, 260.0, 700.0], "radius": 0.6, "range": 400.0},
			{"kind": "chimney", "per_km": 5, "d": [90.0, 260.0], "scale": [0.8, 1.6], "range": 1800.0},
			{"kind": "crane", "per_km": 1.6, "d": [120.0, 260.0], "scale": [1.0, 1.4], "range": 2000.0},
		],
		"billboards_per_km": 3.0,
	}
