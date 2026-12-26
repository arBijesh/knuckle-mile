extends RefCounted
## Semparai Ghat. What the fields mean is written at the top of scripts/data/venues.gd.


static func data() -> Dictionary:
	return {
		"id": "cutter", "name": "Semparai Ghat",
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
			"wear": 0.7, "wet": 0.0, "paved_shoulder": 0.25, "creep": 0.7,
		},
		"ground": {
			"a": Color(0.56, 0.38, 0.28), "b": Color(0.52, 0.47, 0.25), "rock": Color(0.57, 0.35, 0.25),
			"stone": Color(0.60, 0.43, 0.33), "scrub": Color(0.27, 0.32, 0.15),
			"edge": Color(0.55, 0.41, 0.32), "strata": 0.9, "mix_b": 0.78, "stones": 0.5, "cover": 0.6,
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
		"overhead": "stone_arch", "overhead_every": [820.0, 1200.0],
		"flora": {
			"silver_bush": [Color(0.66, 0.88, 0.48), Color(0.90, 0.94, 0.58)],
			"bush": [Color(0.58, 0.78, 0.42), Color(0.84, 0.88, 0.50)],
			"heath": [Color(1.05, 1.10, 0.72), Color(1.38, 1.18, 0.74)],
			"weed": [Color(0.90, 0.86, 0.56), Color(1.08, 0.84, 0.52)],
			"palmyra": [Color(0.92, 0.96, 0.82), Color(1.10, 1.02, 0.80)],
			"thicket": [Color(0.46, 0.50, 0.31), Color(0.64, 0.56, 0.36)],
			"tree": [Color(0.55, 0.68, 0.42), Color(0.80, 0.80, 0.50)],
		},
		"stone": {"tint": Color(1.00, 0.68, 0.50), "keep": 0.45, "gain": 1.9},
		"grass": {"density": 0.62, "patchy": 1.1, "dry": 0.35, "tall": 1.1, "reach": 20.0, "green_a": Color(0.31, 0.36, 0.16), "green_b": Color(0.42, 0.44, 0.21), "straw_a": Color(0.60, 0.49, 0.33), "straw_b": Color(0.72, 0.61, 0.43)},
		"props": [
			{"kind": "cliff", "per_km": 0, "d": [4.5, 6.5], "scale": [1.0, 1.7], "line": [7.0, 28.0, 110.0, 6.0, 60.0], "walls_only": true, "wander": 0.8, "twist": 0.5, "sink": -1.6, "range": 1400.0},
			{"kind": "palmyra", "per_km": 330, "d": [13.0, 85.0], "scale": [0.72, 1.12], "clump": 1.2, "sink": 0.35, "range": 1100.0, "max_slope": 0.62}, # on the ledges and the rim, against the sky
			{"kind": "palmyra", "per_km": 26, "d": [3.5, 9.0], "scale": [0.75, 1.0], "radius": 0.28, "sink": 0.3, "range": 1100.0, "max_slope": 0.5},
			{"kind": "palmyra_far", "per_km": 420, "d": [85.0, 420.0], "scale": [0.8, 1.15], "clump": 1.2, "sink": 0.4, "range": 1500.0, "max_slope": 0.8},
			{"kind": "boulder_stack", "per_km": 70, "d": [9.0, 110.0], "scale": [0.8, 2.6], "small": 1.8, "radius": 1.7, "sink": 0.35, "range": 1100.0, "max_slope": 0.6},
			{"kind": "silver_bush", "per_km": 600, "d": [1.2, 50.0], "scale": [0.45, 1.25], "bias": 1.7, "clump": 1.0, "lean": 0.4, "sink": 0.04, "range": 260.0, "max_slope": 1.0},
			{"kind": "bush", "per_km": 300, "d": [3.0, 60.0], "scale": [0.5, 1.3], "bias": 1.5, "clump": 1.0, "lean": 0.35, "sink": 0.05, "range": 300.0, "skirt": "heath", "max_slope": 0.9},
			{"kind": "heath", "per_km": 1200, "d": [0.9, 45.0], "scale": [0.8, 1.8], "bias": 1.8, "clump": 0.8, "lean": 0.5, "sink": 0.03, "range": 80.0, "max_slope": 1.0},
			{"kind": "weed", "per_km": 700, "d": [0.3, 7.0], "scale": [0.6, 1.3], "bias": 1.5, "lean": 0.6, "range": 45.0},
			{"kind": "thicket", "per_km": 450, "d": [45.0, 420.0], "scale": [1.2, 3.2], "clump": 1.0, "lean": 0.4, "sink": 0.1, "range": 1000.0, "max_slope": 1.0},
			{"kind": "tree", "per_km": 25, "d": [8.0, 150.0], "scale": [0.18, 0.34], "radius": 1.0, "sink": 0.3, "max_slope": 0.8, "range": 1200.0},
			{"kind": "rock", "per_km": 300, "d": [2.6, 60.0], "scale": [0.25, 2.4], "radius": 0.7, "small": 2.4, "lean": 0.6, "sink": 0.1, "range": 600.0, "max_slope": 1.2},
			{"kind": "boulder_hill", "per_km": 3.5, "d": [420.0, 1500.0], "scale": [8.0, 15.0], "sink": 0.6, "range": 3600.0, "max_slope": 2.0},
		],
		"models": {}, # new prop kinds of this road only, written as in Scenery.MODELS
		"billboards_per_km": 0.8,
	}
