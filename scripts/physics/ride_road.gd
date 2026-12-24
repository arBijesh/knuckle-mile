class_name RideRoad
extends RefCounted
## Reads a RoadTrack (or any stub with the same methods) into the `road` dictionary for RideModel.

## grip: share of dry tyre grip. drag: extra slowing, m/s^2. rough: bump height, m.
const SURFACES := {
	"asphalt": {"grip": 1.00, "drag": 0.0, "rough": 0.0025, "loose": false},
	"wet": {"grip": WET_GRIP, "drag": 0.1, "rough": 0.0025, "loose": false},
	"gravel": {"grip": 0.50, "drag": 0.8, "rough": 0.012, "loose": true},
	"grass": {"grip": 0.42, "drag": 1.2, "rough": 0.020, "loose": true},
	"sand": {"grip": 0.45, "drag": 2.0, "rough": 0.012, "loose": true},
}
const VERGE := {"saltpan": "sand", "cutter": "gravel", "pinehollow": "grass", "gullcoast": "sand", "ironside": "gravel"}
const WET_GRIP := 0.72          ## of dry grip on soaked tarmac
const LEAN_LEAD := 0.18         ## seconds ahead a rider starts leaning for a bend
const EDGE_BLEND := 1.5        ## metres from the tarmac edge to full off-road

var track: Object
var wet := 0.0
var verge := "gravel"
var _road := {}


func _init(p_track: Object = null, p_wet := 0.0, p_verge := "gravel") -> void:
	track = p_track
	wet = p_wet
	verge = p_verge


## Wetness and roadside type from a Venues dictionary.
func use_venue(venue: Dictionary) -> void:
	verge = VERGE.get(venue.get("id", ""), "gravel")
	var surface: Dictionary = venue.get("surface", {})
	wet = clampf(float(surface.get("wet", 0.0)), 0.0, 1.0)


## The same dictionary is refilled each call: read it before sampling again.
func sample(s: float, speed: float) -> Dictionary:
	_road["curvature"] = track.curvature(s)
	_road["curvature_lean"] = track.curvature(s + speed * LEAN_LEAD)
	_road["curvature_ahead"] = track.curvature(s + maxf(speed, 8.0) * 0.9)
	_road["grade"] = track.grade(s)
	_road["grade_rate"] = (float(track.grade(s + 1.5)) - float(track.grade(maxf(0.0, s - 1.5)))) / 3.0
	_road["half_width"] = track.half_width(s)
	_road["shoulder"] = track.shoulder(s)
	_road["wet"] = wet
	_road["verge"] = verge
	return _road


## A plain road without a track, for tests and tools.
static func plain(surface := "asphalt", curvature := 0.0, grade := 0.0) -> Dictionary:
	return {"curvature": curvature, "curvature_ahead": curvature, "grade": grade, "grade_rate": 0.0,
		"half_width": 1.0e6, "shoulder": 4.0, "surface": surface, "wet": 0.0, "verge": "gravel"}
