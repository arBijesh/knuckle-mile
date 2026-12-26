class_name TrafficMix
extends RefCounted
## Which vehicles drive on which road. Names are the keys of Traffic.KINDS.

## Road id -> {"kinds": {name: how common}, "cross": [names waiting at crossings], "warm": [spares built before the start]}.
## A road or a part that is missing uses "w" in Traffic.KINDS, Traffic.CROSS_KINDS and Traffic.WARM_KINDS.
const MIX: Dictionary[String, Dictionary] = {
	# White desert: goods lorries, few small ones.
	"saltpan": {"kinds": {"lorry": 4.0, "hatch_small": 1.9, "suv": 1.9, "van_panel": 1.5, "hatchback": 1.2, "truck_box": 1.2, "truck_mini": 1.0,
		"saloon": 0.8, "bus_town": 0.8, "auto_passenger": 0.7, "bus_coach": 0.5}},
	# Red rock pass.
	"cutter": {"kinds": {"lorry": 2.4, "hatch_small": 2.3, "van_panel": 1.6, "suv": 1.5, "bus_town": 1.4, "truck_mini": 1.2, "saloon": 1.2,
		"hatchback": 1.1, "auto_passenger": 1.0, "bus_coach": 0.4}},
	# Hill road: buses and small vehicles.
	"pinehollow": {"kinds": {"hatch_small": 2.6, "bus_town": 2.2, "auto_passenger": 1.6, "van_panel": 1.5, "suv": 1.4, "lorry": 1.2, "saloon": 1.0,
		"truck_mini": 1.0, "hatchback": 1.0, "taxi": 0.6}},
	# Coast.
	"gullcoast": {"kinds": {"auto_passenger": 2.4, "hatch_small": 2.3, "bus_town": 1.6, "van_panel": 1.5, "suv": 1.2, "lorry": 1.2, "truck_mini": 1.0,
		"hatchback": 0.9, "saloon": 0.7, "taxi": 0.7, "bus_coach": 0.6}},
	# Night bazaar: three-wheelers everywhere.
	"ironside": {"kinds": {"auto_passenger": 6.0, "hatch_small": 2.1, "van_panel": 1.8, "bus_town": 1.8, "taxi": 1.6, "truck_mini": 1.2,
		"suv": 0.9, "lorry": 0.7, "saloon": 0.6},
		"cross": ["auto_passenger", "auto_passenger", "hatch_small", "taxi", "truck_mini"],
		"warm": ["auto_passenger", "auto_passenger", "auto_passenger", "hatch_small", "hatch_small", "taxi", "truck_mini", "van_panel",
			"bus_town"]},
}


## How common each kind is on a road. Kinds left out of a road's own list never come.
static func weights(road: String) -> Dictionary:
	var own: Dictionary = MIX.get(road, {})
	if own.has("kinds"):
		return own["kinds"]
	var out: Dictionary = {}
	for k: String in Traffic.KINDS:
		out[k] = Traffic.KINDS[k]["w"]
	return out


static func cross_kinds(road: String) -> Array:
	return (MIX.get(road, {}) as Dictionary).get("cross", Traffic.CROSS_KINDS)


static func warm_kinds(road: String) -> Array:
	return (MIX.get(road, {}) as Dictionary).get("warm", Traffic.WARM_KINDS)
