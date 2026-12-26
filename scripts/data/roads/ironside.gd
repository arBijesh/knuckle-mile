extends RefCounted
## Allangadi. What the fields mean is written at the top of scripts/data/venues.gd.


static func data() -> Dictionary:
	return {
		"id": "ironside", "name": "Allangadi",
		"blurb": "Night market. Cross streets, wet tar, and everyone is in a hurry.",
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
			"wear": 0.8, "wet": 0.85, "paved_shoulder": 1.0, "shop_glow": 0.6,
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
		"props": [
			{"kind": "bin", "per_km": 30, "d": [0.5, 2.2], "scale": [0.9, 1.1], "radius": 0.35, "breakable": true, "range": 260.0},
			{"kind": "utility_box", "per_km": 16, "d": [2.6, 3.6], "scale": [1.0, 1.2], "radius": 0.5, "faces_road": true, "range": 300.0},
			{"kind": "crate_stack", "per_km": 12, "d": [2.2, 3.4], "scale": [0.8, 1.1], "radius": 0.9, "range": 400.0},
			{"kind": "hydrant", "per_km": 14, "d": [0.4, 0.9], "scale": [1.0, 1.0], "radius": 0.2, "breakable": true, "range": 220.0},
			{"kind": "barrier", "per_km": 0, "d": [0.6, 0.9], "scale": [1.0, 1.0], "line": [1.62, 8.0, 26.0, 260.0, 700.0], "radius": 0.6, "range": 400.0},
			{"kind": "chimney", "per_km": 5, "d": [90.0, 260.0], "scale": [0.8, 1.6], "range": 1800.0},
			{"kind": "crane", "per_km": 1.6, "d": [120.0, 260.0], "scale": [1.0, 1.4], "range": 2000.0},
		],
		"models": {}, # new prop kinds of this road only, written as in Scenery.MODELS
		"billboards_per_km": 3.0,
	}
