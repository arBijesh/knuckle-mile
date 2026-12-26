class_name VenueInfo
extends RefCounted
## Menu copy for the five venues. Road data lives in scripts/data/venues.gd.

const ORDER: Array[String] = ["saltpan", "cutter", "pinehollow", "gullcoast", "ironside"]
const INFO := {
	"saltpan": {"name": "Saltpan Flats", "road": "Long straights, blind crests",
		"text": "Nothing to hit out here except each other. Watch the rises: you cannot see what is coming over them."},
	"cutter": {"name": "Cutter's Gorge", "road": "Tight bends, rock walls",
		"text": "The road was cut by hand and it shows. Brake early, then put someone into the wall."},
	"pinehollow": {"name": "Pine Hollow", "road": "Rolling hills, jumps",
		"text": "Up, over and into the trees. Land straight or land badly."},
	"gullcoast": {"name": "Gull Coast", "road": "Fast, sweeping curves",
		"text": "The sea lies beyond the oncoming lanes. The long bends reward whoever lifts last."},
	"ironside": {"name": "Ironside", "road": "Crossings, heavy traffic",
		"text": "Night shift at the foundries. Every crossing is a coin toss, and the law knows the short cuts."},
}


static func of(id: String) -> Dictionary:
	return INFO.get(id, INFO["saltpan"])


static func title(id: String) -> String:
	return String(of(id)["name"])


## In-game photograph for a venue, or null if none has been captured yet.
static func photo(id: String) -> Texture2D:
	for ext: String in ["webp", "jpg", "png"]:
		var file := "res://assets/ui/venues/%s.%s" % [id, ext]
		if ResourceLoader.exists(file):
			return load(file) as Texture2D
	return null
