extends RefCounted
## Mugilmalai Ghat. What the fields mean is written at the top of scripts/data/venues.gd.


static func data() -> Dictionary:
	return {
		"id": "pinehollow", "name": "Mugilmalai Ghat",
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
			"asphalt": Color(0.33, 0.335, 0.34), "shoulder": Color(0.41, 0.33, 0.265),
			"centre": Color(0.84, 0.63, 0.19), "edge": Color(0.80, 0.80, 0.78),
			"wear": 0.6, "wet": 0.24, "paved_shoulder": 0.0, "creep": 0.45,
		},
		"ground": {
			"a": Color(0.27, 0.29, 0.14), "b": Color(0.29, 0.34, 0.15), "rock": Color(0.37, 0.36, 0.34),
			"stone": Color(0.40, 0.38, 0.33), "scrub": Color(0.17, 0.22, 0.13),
			"edge": Color(0.42, 0.31, 0.235), "strata": 0.15, "mix_b": 0.75, "stones": 0.15, "cover": 1.0,
			"tea": Vector3(1500.0, 300.0, 0.62), "crop": Color(0.36, 0.47, 0.16), # repeat, offset (m) and share of the tea stretches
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
		"overhead": "channel_bridge", "overhead_every": [850.0, 1250.0],
		"poles": {"every": 52.0, "side": -1, "d": 5.0},
		"flora": {
			"tree": [Color(0.52, 0.72, 0.40), Color(0.78, 0.84, 0.46)],
			"tea": [Color(0.58, 0.70, 0.56), Color(0.82, 0.84, 0.64)],
			"bush": [Color(0.55, 0.68, 0.42), Color(0.85, 0.82, 0.48)],
			"heath": [Color(0.90, 1.02, 0.66), Color(1.20, 1.05, 0.66)],
			"weed": [Color(0.72, 0.80, 0.50), Color(0.95, 0.82, 0.50)],
		},
		"stone": {"tint": Color(0.88, 0.90, 0.86), "keep": 0.25, "gain": 0.9},
		"grass": {"density": 1.0, "patchy": 0.6, "dry": 0.1, "tall": 1.5, "reach": 26.0, "green_a": Color(0.22, 0.29, 0.13), "green_b": Color(0.33, 0.39, 0.18), "straw_a": Color(0.44, 0.41, 0.25), "straw_b": Color(0.56, 0.51, 0.33)},
		"props": [
			{"kind": "tea_stall", "per_km": 9.0, "d": [4.2, 6.0], "side": 1, "scale": [1.0, 1.05], "radius": 1.8, "faces_road": true, "max_slope": 0.04, "sink": -0.2, "clear": 5.0, "apart": 250.0, "board": {"sign": "tea_board", "at": Vector3(0, 3.08, 1.80)}, "in_tea": 0.0, "range": 700.0},
			{"kind": "tea", "d": [3.4, 60.0], "run": [240.0, 560.0, 180.0, 480.0], "most": 42000, "range": 460.0}, # long tea slopes, stretches of pine between them
			{"kind": "conifer", "per_km": 1100, "in_tea": 0.05, "d": [4.0, 80.0], "scale": [0.55, 1.25], "radius": 0.4, "sink": 0.25, "bias": 1.2, "range": 1100.0, "tint": [Color(0.80, 0.92, 0.84), Color(1.05, 1.05, 0.85)]},
			{"kind": "conifer_far", "per_km": 1500, "in_tea": 0.35, "d": [70.0, 640.0], "scale": [0.8, 1.5], "sink": 0.5, "range": 2200.0, "max_slope": 1.2, "tint": [Color(0.62, 0.74, 0.66), Color(0.88, 0.94, 0.78)]},
			{"kind": "tree", "per_km": 90, "in_tea": 0.35, "d": [7.0, 60.0], "scale": [0.24, 0.46], "radius": 1.0, "sink": 0.3, "range": 1200.0},
			{"kind": "bush", "per_km": 800, "in_tea": 0.0, "d": [2.2, 45.0], "scale": [0.5, 1.5], "bias": 1.6, "clump": 0.9, "lean": 0.35, "sink": 0.05, "range": 300.0, "skirt": "heath"},
			{"kind": "heath", "per_km": 1100, "in_tea": 0.0, "d": [1.0, 40.0], "scale": [0.8, 1.9], "bias": 1.6, "clump": 0.6, "lean": 0.5, "sink": 0.03, "range": 80.0},
			{"kind": "fern", "per_km": 1600, "in_tea": 0.0, "d": [2.0, 30.0], "scale": [0.9, 2.2], "bias": 1.6, "lean": 0.6, "range": 90.0, "tint": [Color(0.75, 0.90, 0.62), Color(1.0, 0.98, 0.62)]},
			{"kind": "weed", "per_km": 800, "d": [0.3, 3.4], "scale": [0.6, 1.3], "bias": 1.2, "lean": 0.6, "range": 45.0},
			{"kind": "rock", "per_km": 150, "in_tea": 0.0, "d": [3.0, 50.0], "scale": [0.3, 2.2], "radius": 0.7, "small": 2.2, "lean": 0.6, "sink": 0.12, "range": 500.0},
		],
		"undergrowth": [ # growth on top of "props", placed after them
			{"kind": "young_fir", "per_km": 700, "in_tea": 0.0, "d": [2.6, 34.0], "scale": [0.22, 0.55], "small": 1.4, "bias": 1.3, "clump": 0.7, "sink": 0.1},
			{"kind": "conifer_far", "per_km": 1100, "in_tea": 0.2, "d": [80.0, 260.0], "scale": [0.8, 1.4], "sink": 0.4, "max_slope": 1.2},
		],
		"models": {}, # new prop kinds of this road only, written as in Scenery.MODELS
		"billboards_per_km": 1.2,
	}
