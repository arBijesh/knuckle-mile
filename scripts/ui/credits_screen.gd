class_name CreditsScreen
extends UIScreen
## Reads every licence table at runtime, whatever its columns are called.

const FOLDERS: Array[String] = ["res://assets/credits", "res://licenses"]
const TITLE_KEYS: Array[String] = ["title", "name", "asset", "asset_name", "file", "filename", "local_file"]
const AUTHOR_KEYS: Array[String] = ["author", "creator", "artist", "by", "attribution"]
const LICENCE_KEYS: Array[String] = ["license", "licence", "license_name", "licence_name", "terms"]
const SOURCE_KEYS: Array[String] = ["source_url", "url", "source", "link", "page"]
const CHANGE_KEYS: Array[String] = ["changes_made", "changes", "modifications"]
var _scroll: ScrollContainer
var _held := 0.0


func build() -> void:
	frame("Credits")
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.focus_mode = Control.FOCUS_ALL
	var rows := UIKit.vbox(14)
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(rows)
	rows.add_child(UIKit.wrapped("Knuckle Mile is an original game. Its riders, bikes, places and roads are invented. "
		+ "It is built with Godot Engine (MIT licence, godotengine.org) and the recordings, textures and models listed here. "
		+ "Creative Commons licence texts are at creativecommons.org/licenses.", 27))
	var groups := read_tables()
	if groups.is_empty():
		rows.add_child(UIKit.wrapped("The asset list is missing from this copy of the game.", 26, UIKit.CORAL))
	for g: Dictionary in groups:
		rows.add_child(UIKit.spacer(0, 18))
		rows.add_child(UIKit.label(g["name"], 34, UIKit.BONE, "display"))
		for e: Dictionary in g["entries"]:
			var line := UIKit.hbox(24)
			for part: Array in [["title", 5.0, UIKit.BONE], ["author", 3.0, UIKit.MUTED], ["licence", 2.5, UIKit.MUTED],
					["source", 5.0, UIKit.MUTED]]:
				var l := UIKit.wrapped(e[part[0]], 23, part[2])
				l.size_flags_stretch_ratio = part[1]
				l.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY if part[0] == "source" else TextServer.AUTOWRAP_WORD_SMART
				line.add_child(l)
			rows.add_child(line)
	rows.add_child(UIKit.spacer(0, 18))
	rows.add_child(UIKit.label("Licence texts", 34, UIKit.BONE, "display"))
	for text: String in notices():
		rows.add_child(UIKit.wrapped(text, 21, UIKit.MUTED))
	body.add_child(_scroll)
	var done := RoadButton.make("Done", back, "", 28)
	done.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	body.add_child(done)
	footer(true, [["Up / Down  Scroll", "D-pad  Scroll"]])
	first_focus = done


## Notices that must travel with every copy: the engine, its libraries and the fonts.
static func notices() -> Array[String]:
	var out: Array[String] = ["Godot Engine\n" + Engine.get_license_text()]
	for f: String in ["Anton-OFL.txt", "Barlow-OFL.txt", "AnekTamil-OFL.txt", "BalooThambi2-OFL.txt"]:
		var text := FileAccess.get_file_as_string("res://assets/fonts/" + f)
		if text != "":
			out.append("Font: " + f.get_slice("-", 0) + "\n" + text)
	var parts := PackedStringArray(["Libraries inside Godot Engine"])
	for c: Dictionary in Engine.get_copyright_info():
		for p: Dictionary in c["parts"]:
			parts.append("%s: (c) %s. %s" % [c["name"], "; ".join(PackedStringArray(p["copyright"])), p["license"]])
	out.append("\n".join(parts))
	var texts: Dictionary = Engine.get_license_info()
	for id: String in texts:
		out.append(id + "\n" + str(texts[id]))
	return out


## [{name, entries: [{title, author, licence, source}]}], one group per table.
static func read_tables() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for folder in FOLDERS:
		if not DirAccess.dir_exists_absolute(folder):
			continue
		var files := DirAccess.get_files_at(folder)
		files.sort()
		for f in files:
			if f.get_extension().to_lower() in ["csv", "txt"]:
				var entries := parse_table(folder.path_join(f))
				if not entries.is_empty():
					out.append({"name": f.get_basename().replace("_", " ").capitalize(), "entries": entries})
		if not out.is_empty():
			return out      # The build copy and the source copy hold the same rows, so use one.
	return out


static func parse_table(file: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var f := FileAccess.open(file, FileAccess.READ)
	if f == null:
		return out
	var head: Array[String] = []
	for h in f.get_csv_line():
		head.append(h.strip_edges().trim_prefix("\ufeff").to_lower().replace(" ", "_"))
	while not f.eof_reached():
		var cells := f.get_csv_line()
		if cells.size() == 1 and cells[0].strip_edges() == "":
			continue
		var row := {}
		for i in mini(cells.size(), head.size()):
			row[head[i]] = cells[i].strip_edges()
		var title := _first(row, TITLE_KEYS, "Untitled").get_file()
		var changes := _first(row, CHANGE_KEYS, "")
		if changes != "" and not changes.to_lower().begins_with("none"):
			title += "\nChanged: " + changes
		out.append({"title": title, "author": _first(row, AUTHOR_KEYS, "Not stated"),
			"licence": _first(row, LICENCE_KEYS, "See source").get_slice(" (http", 0),
			"source": _first(row, SOURCE_KEYS, "").trim_prefix("https://").trim_prefix("http://").trim_prefix("www.")})
	return out


static func _first(row: Dictionary, keys: Array[String], fallback: String) -> String:
	for k in keys:
		if String(row.get(k, "")) != "":
			return row[k]
	return fallback


## Holding the D-pad or the stick rolls on through the list; keys repeat by themselves.
func _process(delta: float) -> void:
	var way := Input.get_axis("ui_up", "ui_down") if ui.using_gamepad else 0.0
	_held = _held + delta if absf(way) > 0.5 else 0.0
	if _held > 0.35:
		_scroll.scroll_vertical += roundi(way * 1500.0 * delta)


func _input(e: InputEvent) -> void:
	if e is InputEventJoypadMotion:       # a stick reports many times on its way over: one step a push
		if Input.is_action_just_pressed_by_event("ui_down", e) or Input.is_action_just_pressed_by_event("ui_up", e):
			_scroll.scroll_vertical += 130 if e.is_action("ui_down") and e.axis_value > 0.0 else -130
		if e.is_action("ui_down") or e.is_action("ui_up"):
			get_viewport().set_input_as_handled()
		return
	if e.is_action_pressed("ui_down", true) or e.is_action_pressed("ui_up", true):
		_scroll.scroll_vertical += 130 if e.is_action("ui_down") else -130
		get_viewport().set_input_as_handled()
	elif e.is_action_pressed("ui_page_down", true) or e.is_action_pressed("ui_page_up", true):
		_scroll.scroll_vertical += 700 if e.is_action("ui_page_down") else -700
		get_viewport().set_input_as_handled()


func back() -> void:
	ui.show_title()
