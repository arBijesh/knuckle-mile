class_name RoadKit
extends RefCounted
## What stands along each road: which posts, edge wall and poles RoadHardware uses, and extra pieces placed by its _kit().

## Ready pieces from tools/modeling/road_kit_in.py (assets/models/road/kit_*.res), drawn with road_kit.gdshader. They can
## be used in LIST and in "props" by these names. Origin on the ground; the stones face oncoming riders.
const PIECES: Array[String] = ["guard_stone", "parapet", "km_stone", "pole_a", "pole_b"]
## What breaks when a bike hits the posts every 15 m. All of them count as "marker_post" or "bollard" in a crash.
const POST: Dictionary[String, String] = {"ironside": "bollard"} ## every other road: guard_stone
## Edge on the falling side of roads with "guardrail": painted blocks or the steel rail.
const EDGE: Dictionary[String, String] = {"cutter": "parapet", "gullcoast": "rail"}
## Soil that rain throws against stones and walls, and the colour of the kilometre stones' heads.
const SPLASH: Dictionary[String, Color] = {"saltpan": Color(0.56, 0.49, 0.41), "cutter": Color(0.55, 0.33, 0.23),
	"pinehollow": Color(0.34, 0.24, 0.17), "gullcoast": Color(0.55, 0.47, 0.36), "ironside": Color(0.30, 0.29, 0.28)}
const STONE_HEAD: Dictionary[String, Color] = {"saltpan": Color(0.11, 0.48, 0.27), "cutter": Color(0.91, 0.69, 0.11),
	"pinehollow": Color(0.91, 0.69, 0.11), "gullcoast": Color(0.11, 0.48, 0.27), "ironside": Color(0.13, 0.14, 0.16)}

## New kinds and their meshes from assets/models/road, written as in Scenery.MODELS:
## "km_stone": {"sets": [["kit_km_stone"]], "ends": [], "shadow": 0}. Any other prop kind can be used in LIST too.
const MODELS: Dictionary[String, Dictionary] = {}

## Road id -> list of {kind, every (metres), d (metres past the shoulder edge)}, and optionally side (-1 left, 1 right,
## 0 both), from (first s), yaw (0 faces oncoming riders, mirrored on the left), radius (solid), breakable, range.
const LIST: Dictionary[String, Array] = {}
