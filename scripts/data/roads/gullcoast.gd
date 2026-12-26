extends RefCounted
## Neithal Karai. What the fields mean is written at the top of scripts/data/venues.gd.


static func data() -> Dictionary:
	return {
		"id": "gullcoast", "name": "Neithal Karai",
		"blurb": "Fast sweepers above the water, first light in your eyes.",
		"terrain": "coast", "night": false, "sea_level": 0.0, # set by RoadTrack: just below the lowest point of the road
		"road": {
			"straight": [70.0, 230.0], "radius": [170.0, 380.0], "angle_deg": [28.0, 72.0],
			"heading_limit_deg": 50.0, "s_curve_chance": 0.45,
			"hills": [[8.0, 1050.0], [1.5, 430.0]],
			"crest_every": [800.0, 1300.0], "crest_top": [16.0, 54.0], "crest_slope": [0.034, 0.048],
		},
		"shoulder": 2.4, "guardrail": true,
		"surface": {
			"asphalt": Color(0.375, 0.37, 0.375), "shoulder": Color(0.56, 0.49, 0.40),
			"centre": Color(0.85, 0.63, 0.20), "edge": Color(0.86, 0.85, 0.83),
			"wear": 0.6, "wet": 0.0, "paved_shoulder": 0.4, "creep": 0.6,
		},
		"ground": {
			"a": Color(0.44, 0.42, 0.24), "b": Color(0.35, 0.40, 0.19), "rock": Color(0.42, 0.39, 0.37),
			"stone": Color(0.47, 0.43, 0.37), "scrub": Color(0.20, 0.26, 0.13),
			"edge": Color(0.56, 0.49, 0.40), "strata": 0.6, "mix_b": 0.62, "stones": 0.10, "cover": 0.6, "beach": Color(0.72, 0.655, 0.54),
			"fields": 1.0, "crop": Color(0.40, 0.52, 0.18),
			"tex_a": "drygrass", "tex_b": "grass",
		},
		"sun": {"azimuth": 44.0, "elevation": 9.5, "color": Color(1.0, 0.70, 0.49), "energy": 2.2},
		"ambient": 1.0,
		"lighting": {"sun_el": 12.5, "sun_color": Color(1.0, 0.89, 0.74), "exposure": 0.98, "balance": Vector3(1.02, 1.0, 0.94), "fog_color": Color(0.72, 0.67, 0.62), "ground": Color(0.12, 0.14, 0.07), "ridge": {"height": 0.007, "mesa": 0.0, "haze": 0.88, "albedo": Color(0.05, 0.07, 0.045)}}, # over Graphics.LIGHTING: an hour after sunrise
		"sky": {
			"top": Color(0.24, 0.30, 0.47), "mid": Color(0.58, 0.51, 0.58), "horizon": Color(0.95, 0.68, 0.50),
			"cloud": Color(0.90, 0.64, 0.58), "cloud_cover": 0.46, "ridge": Color(0.42, 0.37, 0.44),
			"ridge_height": 0.006, "ridge_mesa": 0.0, "stars": 0.08, "glow": Color(1.0, 0.56, 0.32),
		},
		"fog": {"color": Color(0.74, 0.58, 0.54), "density": 0.0007, "sun_scatter": 0.25, "aerial": 0.4},
		"exposure": 1.1,
		"overhead": "sign_gantry", "overhead_every": [800.0, 1200.0],
		"flora": {
			"coconut": [Color(0.90, 0.98, 0.84), Color(1.08, 1.02, 0.86)],
			"bush": [Color(0.60, 0.80, 0.44), Color(0.86, 0.92, 0.54)],
			"silver_bush": [Color(0.92, 0.98, 0.80), Color(1.05, 0.98, 0.78)],
			"heath": [Color(0.80, 1.06, 0.56), Color(1.06, 1.12, 0.62)],
			"weed": [Color(0.70, 0.84, 0.50), Color(0.94, 0.90, 0.54)],
			"low_weed": [Color(1.00, 1.00, 1.00), Color(1.20, 1.00, 0.70)],
			"thicket": [Color(0.36, 0.48, 0.26), Color(0.52, 0.60, 0.32)],
			"tree": [Color(0.62, 0.74, 0.45), Color(0.86, 0.82, 0.50)],
		},
		"stone": {"tint": Color(0.99, 0.95, 0.90), "keep": 0.33, "gain": 1.15},
		"grass": {"density": 0.74, "patchy": 0.9, "dry": -0.08, "tall": 1.2, "green_a": Color(0.25, 0.35, 0.14), "green_b": Color(0.36, 0.45, 0.19)},
		"poles": {"every": 46.0, "side": -1, "d": 7.0},
		"props": [
			{"kind": "tea_stall", "per_km": 1.2, "d": [3.2, 5.0], "side": -1, "scale": [1.0, 1.05], "radius": 1.8, "faces_road": true, "max_slope": 0.12, "clear": 5.0, "apart": 250.0, "board": {"sign": "tea_board", "at": Vector3(0, 3.08, 1.80)}, "range": 700.0},
			{"kind": "coconut", "per_km": 210, "d": [3.0, 85.0], "side": -1, "scale": [0.72, 1.12], "bias": 1.3, "clump": 1.1, "radius": 0.26, "sink": 0.1, "range": 1300.0},
			{"kind": "coconut", "per_km": 170, "d": [2.6, 60.0], "side": 1, "scale": [0.72, 1.12], "bias": 1.2, "clump": 1.1, "radius": 0.26, "sink": 0.1, "range": 1300.0, "above_sea": 1.8},
			{"kind": "coconut_far", "per_km": 420, "d": [85.0, 620.0], "side": -1, "scale": [0.8, 1.15], "clump": 1.3, "sink": 0.1, "range": 1900.0},
			{"kind": "coconut_far", "per_km": 90, "d": [60.0, 420.0], "side": 1, "scale": [0.8, 1.15], "clump": 0.8, "sink": 0.1, "range": 1900.0, "above_sea": 1.8}, # on the points that step out into the sea
			{"kind": "boat", "shore": [0.9, 2.6], "every": [140.0, 420.0], "group": [3, 7], "gap": 4.2, "side": 1, "d": [14.0, 150.0], "scale": [0.95, 1.15], "range": 900.0},
			{"kind": "bush", "per_km": 750, "d": [1.5, 75.0], "scale": [0.55, 1.6], "bias": 1.7, "clump": 1.0, "lean": 0.35, "sink": 0.05, "range": 300.0, "skirt": "heath"},
			{"kind": "heath", "per_km": 1100, "d": [1.0, 60.0], "scale": [0.8, 1.9], "bias": 1.8, "clump": 1.0, "lean": 0.5, "sink": 0.03, "range": 80.0},
			{"kind": "weed", "per_km": 900, "d": [0.35, 7.5], "scale": [0.6, 1.35], "bias": 1.5, "lean": 0.6, "range": 45.0},
			{"kind": "low_weed", "per_km": 700, "d": [0.35, 7.5], "scale": [0.6, 1.35], "bias": 1.5, "lean": 0.6, "range": 40.0},
			{"kind": "thicket", "per_km": 450, "d": [60.0, 600.0], "scale": [1.6, 4.0], "side": -1, "clump": 1.0, "lean": 0.4, "sink": 0.1, "range": 900.0},
			{"kind": "tree", "per_km": 40, "d": [14.0, 110.0], "scale": [0.26, 0.48], "side": -1, "radius": 1.0, "sink": 0.3, "range": 1500.0},
			{"kind": "tree", "per_km": 40, "d": [110.0, 560.0], "scale": [0.24, 0.45], "side": -1, "sink": 0.3, "range": 1500.0, "clump": 0.8},
			{"kind": "rock", "per_km": 60, "d": [4.0, 70.0], "scale": [0.25, 1.2], "radius": 0.7, "small": 2.5, "lean": 0.7, "sink": 0.12, "range": 400.0},
		],
		"undergrowth": [ # growth on top of "props", placed after them
			{"kind": "heath", "per_km": 1500, "d": [0.9, 34.0], "scale": [0.7, 2.1], "bias": 1.6, "clump": 0.5, "lean": 0.5, "sink": 0.03, "range": 90.0},
			{"kind": "bush", "per_km": 420, "d": [2.4, 40.0], "scale": [0.45, 1.25], "bias": 1.4, "clump": 0.8, "lean": 0.35, "sink": 0.05, "range": 300.0, "skirt": "heath"},
			{"kind": "thicket", "per_km": 900, "d": [34.0, 300.0], "scale": [0.8, 2.2], "bias": 1.5, "clump": 0.7, "lean": 0.4, "sink": 0.1, "range": 700.0},
		],
		"models": {}, # new prop kinds of this road only, written as in Scenery.MODELS
		"billboards_per_km": 1.5,
	}
