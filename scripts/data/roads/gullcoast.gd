extends RefCounted
## Gull Coast. What the fields mean is written at the top of scripts/data/venues.gd.


static func data() -> Dictionary:
	return {
		"id": "gullcoast", "name": "Gull Coast",
		"blurb": "Fast sweepers above the water, last light in your eyes.",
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
		"lighting": {"ground": Color(0.12, 0.14, 0.07), "ridge": {"height": 0.007, "mesa": 0.0, "haze": 0.88, "albedo": Color(0.05, 0.07, 0.045)}}, # over Graphics.LIGHTING
		"sky": {
			"top": Color(0.24, 0.30, 0.47), "mid": Color(0.58, 0.51, 0.58), "horizon": Color(0.95, 0.68, 0.50),
			"cloud": Color(0.90, 0.64, 0.58), "cloud_cover": 0.46, "ridge": Color(0.42, 0.37, 0.44),
			"ridge_height": 0.006, "ridge_mesa": 0.0, "stars": 0.08, "glow": Color(1.0, 0.56, 0.32),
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
		"grass": {"density": 0.72, "patchy": 0.9, "dry": 0.5, "tall": 1.2},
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
		"undergrowth": [ # growth on top of "props", placed after them
			{"kind": "heath", "per_km": 1900, "d": [0.9, 34.0], "scale": [0.7, 2.1], "bias": 1.6, "clump": 0.5, "lean": 0.5, "sink": 0.03, "range": 90.0},
			{"kind": "bush", "per_km": 420, "d": [2.4, 40.0], "scale": [0.45, 1.25], "bias": 1.4, "clump": 0.8, "lean": 0.35, "sink": 0.05, "range": 300.0, "skirt": "heath"},
			{"kind": "silver_bush", "per_km": 420, "d": [2.0, 45.0], "scale": [0.45, 1.2], "bias": 1.4, "clump": 0.7, "lean": 0.4, "sink": 0.04, "range": 240.0},
			{"kind": "thicket", "per_km": 1100, "d": [34.0, 300.0], "scale": [0.8, 2.2], "bias": 1.5, "clump": 0.7, "lean": 0.4, "sink": 0.1, "range": 700.0},
		],
		"models": {}, # new prop kinds of this road only, written as in Scenery.MODELS
		"billboards_per_km": 1.5,
	}
