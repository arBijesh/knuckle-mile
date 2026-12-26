extends Node
## Names of riders, officers and bikes, the figure and voice that go with them, old saves, and menu colours.
##   godot --headless --path . scenes/test_names.tscn -- save=<path of a file to write and read, outside user://>
## Exits 1 on any failure.

const OLD_WORDS: Array[String] = ["Calder", "Vantry", "Tolliver", "Harrow", "Ostrand", "Pinwheel", "Mudlark", "Hairpin", "Bellwether",
	"Lightkeeper", "Nightjar", "Saltpan", "Pinehollow", "Gull Coast", "Ironside", "the Gorge", "$"]

var _bad := 0


func _ready() -> void:
	var file := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("save="):
			file = a.get_slice("=", 1)
	_people()
	_officers()
	_words()
	_colours()
	if file == "" or file.begins_with("user://"):
		print("NAMES old save: not tested, give save=<path>")
	else:
		_old_save(file)
	print("NAMES failures: %d" % _bad)
	get_tree().quit(1 if _bad > 0 else 0)


func _check(what: String, ok: bool) -> void:
	_bad += 0 if ok else 1
	print("NAMES %s %s" % ["ok " if ok else "BAD", what])


## The figure on the bike and the recorded voice are those of the "body" field.
func _people() -> void:
	var all: Array[Dictionary] = Rival.ROSTER + Police.CREW
	all.append(Rival.PLAYER)
	for p in all:
		var b := BikeBase.new()
		b.setup(null, Bikes.by_id("ditchdog"), p["name"])
		add_child(b)
		var figure: Node = b.visual.rider_root.get_child(0)
		_check("%s rides as %s" % [p["name"], figure.scene_file_path.get_file()], figure.scene_file_path.get_file() == "km_rider_%s.glb" % p["body"])
		b.free()
	for p in Rival.ROSTER:
		_check("%s has colours, three lines and a voice" % p["name"], BikeVisual.LIVERIES.has(p["name"]) and (p["lines"] as Array).size() == 3
			and absf(float(p["voice"]) - 1.0) < 0.061 and not Rival.person(p["name"]).has("grunt"))
	_check("an unknown name falls back to the male figure", Rival.person("Nobody at all")["body"] == "male")


func _officers() -> void:
	var seen := {}
	for race_number in range(3, 6):
		for i in Police.count_for(race_number, 2):
			seen[Police.CREW[(race_number + i) % Police.CREW.size()]["name"]] = true
	_check("every officer gets a turn: %s" % ", ".join(seen.keys()), seen.size() == Police.CREW.size())


func _words() -> void:
	var texts: Array[String] = []
	for b in Bikes.CATALOGUE:
		texts.append_array([b["name"], b["blurb"]])
	for p in Rival.ROSTER + Police.CREW:
		texts.append(p["name"])
		texts.append_array(Array(p.get("lines", []), TYPE_STRING, "", null))
	for f in DirAccess.get_files_at("res://scripts/ui"):
		if f.ends_with(".gd"):
			for line in FileAccess.get_file_as_string("res://scripts/ui/" + f).split("\n"):
				if not line.strip_edges().begins_with("#"):
					texts.append(line)
	var old: Array[String] = OLD_WORDS.duplicate()
	old.append_array(Array(Save.OLD_RIDERS.keys(), TYPE_STRING, "", null))
	for word in old:
		var hits := texts.filter(func(t: String) -> bool: return word in t)
		if not hits.is_empty():
			_check("old word %s in: %s" % [word, hits[0]], false)
	_check("%d texts looked through for %d old words" % [texts.size(), old.size()], true)
	var wide := 0.0
	for b in Bikes.CATALOGUE:       # name and price side by side on a garage row
		var row := RoadButton.make(b["name"], Callable(), UIKit.money(b["price"]), 27)
		wide = maxf(wide, row.get_combined_minimum_size().x)
		row.free()
	_check("longest garage row %.0f of 560 px" % wide, wide <= 560.0)
	var page := GarageScreen.new()
	add_child(page)
	page.build()
	var tall := 0.0
	for c: Control in page.find_children("*", "MarginContainer", true, false):
		tall = maxf(tall, c.get_combined_minimum_size().y)
	_check("the garage page with %d bikes needs %.0f of 1080 px" % [Bikes.CATALOGUE.size(), tall], tall > 800.0 and tall <= 1080.0)
	page.free()
	_check("the cheapest bike is not the starter, and an unknown one is", Bikes.CATALOGUE[0]["id"] != Bikes.STARTER and Bikes.by_id("no such bike")["id"] == Bikes.STARTER)
	for b in Bikes.CATALOGUE:
		var look: Array = BikeVisual.LOOKS.get(b["id"], [])
		_check("%s has a body, a pose and figures" % b["name"], not look.is_empty() and BikeVisual.STANCE.has(look[0]) and BikeVisual.GRIP_OUT.has(look[0])
			and BikeVisual.HANG.has(look[0]) and BikeDamage.PIECES.has(look[0]) and EngineData.BIKES.has(b["id"])
			and ("#" + String(look[1])) == b["color"])


## Contrast as the web guidelines count it: 4.5 for text, 3 for marks.
func _colours() -> void:
	for pair: Array in [["cream on night", UIKit.BONE, UIKit.NIGHT, 7.0], ["cream on panel", UIKit.BONE, UIKit.PANEL_HI, 7.0],
			["muted on night", UIKit.MUTED, UIKit.NIGHT, 4.5], ["muted on panel", UIKit.MUTED, UIKit.PANEL_HI, 4.5],
			["turmeric on night", UIKit.PAINT, UIKit.NIGHT, 4.5], ["turmeric on panel", UIKit.PAINT, UIKit.PANEL_HI, 4.5],
			["ink on turmeric", UIKit.INK, UIKit.PAINT, 7.0], ["ink on cream", UIKit.INK, UIKit.BONE, 7.0],
			["warning on night", UIKit.CORAL, UIKit.NIGHT, 4.5], ["mint on night", UIKit.MINT, UIKit.NIGHT, 4.5],
			["lines on night", UIKit.LINE, UIKit.NIGHT, 2.5]]:
		var a := _light(pair[1])
		var b := _light(pair[2])
		var c := (maxf(a, b) + 0.05) / (minf(a, b) + 0.05)
		_check("%s %.1f" % [pair[0], c], c >= float(pair[3]))


func _light(c: Color) -> float:
	var l := c.srgb_to_linear()
	return 0.2126 * l.r + 0.7152 * l.g + 0.0722 * l.b


## A save as 6.3 wrote it: bikes, money and results stay, every grudge moves to the new name.
func _old_save(file: String) -> void:
	var was := Save.path
	var old := {"version": 1, "cash": 4321, "owned": ["ditchdog", "hairpin", "nightjar"], "current_bike": "hairpin", "tier": 1, "races": 9,
		"results": {"1": {"saltpan": {"place": 2, "time": 180.5}}}, "settings": {"music": 0.3}, "grudges": {}}
	var i := 0
	for n: String in Save.OLD_RIDERS:
		i += 1
		old["grudges"][n] = i / 10.0
	old["grudges"]["Soda Kathir"] = 0.95       # written by the new version after the old one: this one counts
	var f := FileAccess.open(file, FileAccess.WRITE)
	f.store_string(JSON.stringify(old))
	f.close()
	Save.path = file
	Save.load_game()
	_check("money, bikes, results and settings are kept", Save.cash == 4321 and Save.owned == ["ditchdog", "hairpin", "nightjar"]
		and Save.current_bike == "hairpin" and Save.place_at("saltpan", 1) == 2 and Save.races == 9 and is_equal_approx(Save.settings["music"], 0.3))
	for round_trip in 2:
		i = 0
		for p in Rival.ROSTER:
			i += 1
			var want := 0.95 if p["name"] == "Soda Kathir" else i / 10.0
			_check("%s: grudge %.2f %s" % [p["name"], Save.grudge(p["name"]), "after saving again" if round_trip else "from the old name"],
				is_equal_approx(Save.grudge(p["name"]), want))
		_check("nothing is left under an old name", Save.grudges.size() == Rival.ROSTER.size())
		if round_trip == 0:
			_check("written back", Save.save_game())
			Save.load_game()
	for e: String in ["", ".bak"]:
		DirAccess.remove_absolute(file + e)
	Save.path = was
	Save.load_game()
