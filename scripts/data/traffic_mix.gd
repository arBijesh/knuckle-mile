class_name TrafficMix
extends RefCounted
## Which vehicles drive on which road. Names are the keys of Traffic.KINDS.

## Road id -> {"kinds": {name: how common}, "cross": [names waiting at crossings], "warm": [spares built before the start]}.
## A road or a part that is missing uses "w" in Traffic.KINDS, Traffic.CROSS_KINDS and Traffic.WARM_KINDS.
const MIX: Dictionary[String, Dictionary] = {}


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
