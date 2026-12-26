class_name Venues
extends RefCounted
## The five venues. Everything a track needs to look and ride differently lives in one file per road, in roads/;
## RoadTrack turns "road" into geometry and Scenery turns "props" into MultiMeshes.
##
## props entries: kind, per_km (attempts, both sides together), d = [min, max] metres past the shoulder edge,
## scale = [min, max], and optionally side (-1 left, 1 right), radius (solid radius at scale 1), breakable,
## tint, range (visible metres), sink (metres into the ground at scale 1), max_slope, clump (0..1.5, gathers into
## thickets), bias (above 1 = more near the road), small (above 1 = more small ones), lean, skirt, line (runs).
## "flora" tints the scanned plants, "stone" the scanned rocks, "grass" feeds road_grass.gdshader.
## "undergrowth" is a second props list placed after the first; "models" adds prop kinds, written as in Scenery.MODELS.
## Not in the road files: words on boards (road_words.gd), extra roadside pieces (road_kit.gd), traffic (traffic_mix.gd).

const ORDER: Array[String] = ["saltpan", "cutter", "pinehollow", "gullcoast", "ironside"]
const ROADS := {
	"saltpan": preload("res://scripts/data/roads/saltpan.gd"),
	"cutter": preload("res://scripts/data/roads/cutter.gd"),
	"pinehollow": preload("res://scripts/data/roads/pinehollow.gd"),
	"gullcoast": preload("res://scripts/data/roads/gullcoast.gd"),
	"ironside": preload("res://scripts/data/roads/ironside.gd"),
}
const TIER_LENGTHS_M: Array[float] = [5000.0, 7000.0, 9000.0]


static func all() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: String in ORDER:
		out.append(get_venue(id))
	return out


static func get_venue(id: String) -> Dictionary:
	if ROADS.has(id):
		return ROADS[id].data()
	push_warning("Venues: unknown venue '%s', using saltpan" % id)
	return ROADS["saltpan"].data()


## Race length for a tier (0, 1, 2).
static func length_for_tier(tier: int) -> float:
	return TIER_LENGTHS_M[clampi(tier, 0, TIER_LENGTHS_M.size() - 1)]


## Stable per-venue seed, so a venue is always the same road.
static func seed_for(id: String, tier: int = 0) -> int:
	return 7001 + ORDER.find(id) * 131 + tier * 17
