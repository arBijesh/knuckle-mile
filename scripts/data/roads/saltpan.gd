extends RefCounted
## Venpaalai. What the fields mean is written at the top of scripts/data/venues.gd.


static func data() -> Dictionary:
	return {
		"id": "saltpan", "name": "Venpaalai",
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
			"asphalt": Color(0.37, 0.362, 0.355), "shoulder": Color(0.54, 0.46, 0.375),
			"centre": Color(0.84, 0.62, 0.18), "edge": Color(0.82, 0.80, 0.75),
			"wear": 0.9, "wet": 0.0, "paved_shoulder": 0.0, "creep": 0.5,
		},
		"ground": {
			"a": Color(0.75, 0.74, 0.72), "b": Color(0.47, 0.385, 0.30), "rock": Color(0.52, 0.44, 0.36), # a = salt, b = mud
			"stone": Color(0.64, 0.55, 0.45), "scrub": Color(0.36, 0.33, 0.23),
			"edge": Color(0.52, 0.44, 0.36), "strata": 0.0, "mix_b": 0.55, "stones": 0.0, "cover": 0.0, "salt": 1.0,
			"tex_a": "dirt", "tex_b": "sand",
		},
		"sun": {"azimuth": -34.0, "elevation": 13.0, "color": Color(1.0, 0.80, 0.58), "energy": 2.6},
		"ambient": 0.8,
		"lighting": {"hdri": ["midday"], "keep_sun_el": true, "sun_el": 13.0, "exposure": 0.72, "balance": Vector3(1.14, 1.02, 0.83), "sky_cap": 3.2,
			"dawn": 1.0, "dawn_thin": 0.55, "dawn_haze": Color(1.0, 0.89, 0.71), "dawn_glow": Color(1.0, 0.81, 0.56), "fog_color": Color(0.82, 0.76, 0.67), "ground": Color(0.46, 0.44, 0.41), "ridge": {"height": 0.004, "mesa": 0.0, "haze": 0.92, "albedo": Color(0.30, 0.27, 0.24)}}, # over Graphics.LIGHTING
		"sky": {
			"top": Color(0.24, 0.40, 0.64), "mid": Color(0.60, 0.65, 0.70), "horizon": Color(0.93, 0.79, 0.62),
			"cloud": Color(0.98, 0.88, 0.78), "cloud_cover": 0.36, "ridge": Color(0.52, 0.44, 0.45),
			"ridge_height": 0.004, "ridge_mesa": 0.0, "stars": 0.0, "glow": Color(1.0, 0.72, 0.42),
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
		"stone": {"tint": Color(0.92, 0.86, 0.78), "keep": 0.45, "gain": 1.2},
		"grass": {"density": 0.40, "patchy": 1.2, "dry": 0.95, "tall": 0.9, "reach": 9.0, "straw_a": Color(0.62, 0.53, 0.37), "straw_b": Color(0.76, 0.67, 0.49)},
		"props": [
			{"kind": "salt_heap", "per_km": 0, "d": [15.0, 24.0], "scale": [0.8, 1.15], "line": [7.5, 30.0, 95.0, 260.0, 620.0], "wander": 0.5, "twist": 0.3, "radius": 2.0, "range": 900.0}, # heaps wait beside the brown edge
			{"kind": "salt_heap", "per_km": 0, "d": [60.0, 130.0], "scale": [1.0, 1.5], "line": [11.0, 90.0, 260.0, 90.0, 420.0], "wander": 2.0, "twist": 0.5, "range": 1500.0},
			{"kind": "silver_bush", "per_km": 250, "d": [1.2, 7.5], "scale": [0.4, 1.0], "bias": 1.3, "clump": 1.0, "lean": 0.4, "sink": 0.04, "range": 260.0, "skirt": "heath"},
			{"kind": "heath", "per_km": 400, "d": [0.9, 7.0], "scale": [0.8, 1.8], "bias": 1.2, "clump": 0.8, "lean": 0.5, "sink": 0.03, "range": 90.0},
			{"kind": "weed", "per_km": 700, "d": [0.3, 6.5], "scale": [0.6, 1.3], "bias": 1.3, "lean": 0.6, "range": 45.0},
			{"kind": "low_weed", "per_km": 500, "d": [0.3, 6.5], "scale": [0.6, 1.3], "bias": 1.3, "lean": 0.6, "range": 40.0},
			{"kind": "rock", "per_km": 40, "d": [2.0, 8.0], "scale": [0.2, 0.7], "radius": 0.7, "small": 2.0, "lean": 0.7, "sink": 0.1, "clump": 0.6, "range": 300.0},
			{"kind": "drums", "per_km": 1.5, "d": [2.5, 7.0], "scale": [1.0, 1.0], "radius": 0.9},
		],
		"models": {}, # new prop kinds of this road only, written as in Scenery.MODELS
		"billboards_per_km": 2.0,
	}
