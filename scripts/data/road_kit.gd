class_name RoadKit
extends RefCounted
## Extra roadside pieces (kilometre stones, parapet stones, painted trunks ...), placed by RoadHardware._kit().

## New kinds and their meshes from assets/models/road, written as in Scenery.MODELS:
## "km_stone": {"sets": [["kit_km_stone"]], "ends": [], "shadow": 0}. Any other prop kind can be used in LIST too.
const MODELS: Dictionary[String, Dictionary] = {}

## Road id -> list of {kind, every (metres), d (metres past the shoulder edge)}, and optionally side (-1 left, 1 right,
## 0 both), from (first s), yaw (0 faces oncoming riders, mirrored on the left), radius (solid), breakable, range.
const LIST: Dictionary[String, Array] = {}
