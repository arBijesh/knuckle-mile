extends SceneTree
## Word side of the sign sheets. Needs no window:
##   godot --headless --path . -s tools/sign_sheet.gd -- words    writes build/words.json for tools/signs/run_sheets.py
##   godot --headless --path . -s tools/sign_sheet.gd -- proof    shapes every word with Godot's own text server and saves
##                                                                the dots, so tools/signs/proof.py can hold them against Chrome's
##   godot --headless --path . -s tools/sign_sheet.gd -- check    tests the finished sheets and the word list

const SignWords := preload("res://scripts/data/signs_in.gd")
const W := 640
const H := 120
var _bad: int = 0


func _init() -> void:
	var what: PackedStringArray = OS.get_cmdline_user_args()
	for w: String in what:
		match w:
			"words": _words()
			"proof": _proof()
			"check": _check()
	quit(0 if _bad == 0 else 1)


func _say_bad(t: String) -> void:
	_bad += 1
	print("WRONG: ", t)


func _words() -> void:
	DirAccess.make_dir_recursive_absolute("res://build")
	var f := FileAccess.open("res://build/words.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(SignWords.all_words()))
	f.close()
	print("words: ", SignWords.all_words().size())


## All different Tamil texts, taglines and price rows included.
func _texts() -> Array[String]:
	var out: Array[String] = []
	for w: Dictionary in SignWords.all_words():
		if w["kind"] == "digit":
			continue
		var t: Array = [w["ta"], w.get("tag_ta", "")]
		for r: Array in w.get("rows", []):
			t.append(r[0])
		if w["kind"] == "bend":
			t = [SignWords.BEND]
		for whole: String in t:
			for s: String in whole.split(" · ", false): # only gaps round the dot differ between programs, so words are tested one by one
				if not out.has(s):
					out.append(s)
	return out


func _proof() -> void:
	var ts: TextServer = TextServerManager.get_primary_interface()
	print("text server: ", ts.get_name(), " complex scripts: ", ts.has_feature(TextServer.FEATURE_SHAPING))
	var list: Array = []
	var all := PackedByteArray()
	for set_up: Array in [["baloo", "BalooThambi2", 800], ["anek", "AnekTamil", 700]]:
		var file := FontFile.new()
		file.data = FileAccess.get_file_as_bytes("res://assets/fonts/%s.ttf" % set_up[1])
		file.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
		file.hinting = TextServer.HINTING_NONE
		file.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
		file.allow_system_fallback = false
		var font := FontVariation.new()
		font.base_font = file
		font.variation_opentype = {ts.name_to_tag("wght"): set_up[2]}
		for text: String in _texts():
			var size: int = 60
			while font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > W - 40:
				size -= 2
			var buf: RID = ts.create_shaped_text()
			ts.shaped_text_add_string(buf, text, font.get_rids(), size, {}, "ta")
			ts.shaped_text_shape(buf)
			var dots := PackedByteArray()
			dots.resize(W * H)
			var pen := Vector2(20, 80)
			var n: int = 0
			for g: Dictionary in ts.shaped_text_get_glyphs(buf):
				var rid: RID = g["font_rid"]
				if not rid.is_valid() or int(g["index"]) == 0:
					_say_bad("letter missing in %s: %s" % [set_up[1], text])
					continue
				n += 1
				_stamp(ts, rid, size, int(g["index"]), pen + (g["offset"] as Vector2), dots)
				pen.x += float(g["advance"]) * int(g.get("repeat", 1))
			if text.contains("\u25cc"):
				_say_bad("dotted circle in " + text)
			all.append_array(dots)
			list.append({"ta": text, "font": set_up[0], "w": set_up[2], "size": size, "glyphs": n, "letters": text.length(), "wide": pen.x - 20.0})
			ts.free_rid(buf)
	FileAccess.open("res://build/proof_words.json", FileAccess.WRITE).store_string(JSON.stringify(list))
	FileAccess.open("res://build/proof_godot.bin", FileAccess.WRITE).store_buffer(all)
	print("proof: ", list.size(), " words shaped")


func _stamp(ts: TextServer, rid: RID, size: int, glyph: int, at: Vector2, dots: PackedByteArray) -> void:
	var key := Vector2i(size, 0)
	ts.font_render_glyph(rid, key, glyph)
	var page: int = ts.font_get_glyph_texture_idx(rid, key, glyph)
	if page < 0:
		return
	var img: Image = ts.font_get_texture_image(rid, key, page)
	var uv: Rect2 = ts.font_get_glyph_uv_rect(rid, key, glyph)
	var to := Vector2i((at + ts.font_get_glyph_offset(rid, key, glyph)).round())
	for y: int in int(uv.size.y):
		for x: int in int(uv.size.x):
			var c: Color = img.get_pixel(int(uv.position.x) + x, int(uv.position.y) + y)
			var p := Vector2i(to.x + x, to.y + y)
			if p.x >= 0 and p.y >= 0 and p.x < W and p.y < H and c.a > 0.0:
				var i: int = p.y * W + p.x
				dots[i] = maxi(dots[i], int(c.a * 255.0))


func _check() -> void:
	var ids: Dictionary[String, bool] = {}
	for w: Dictionary in SignWords.all_words():
		if ids.has(w["id"]):
			_say_bad("id used twice: " + String(w["id"]))
		ids[w["id"]] = true
		if w["owner_checked"]:
			_say_bad("owner_checked is not false: " + String(w["id"]))
		for ch: String in JSON.stringify(w):
			var u: int = ch.unicode_at(0)
			if u > 0x7e and not (u >= 0x0b80 and u <= 0x0bff) and not u == 0xb7:
				_say_bad("neither Tamil nor English: U+%04X in %s" % [u, w["id"]])
	for old: String in SignWords.REPLACES:
		if not ids.has(SignWords.REPLACES[old]):
			_say_bad("no such sign: " + SignWords.REPLACES[old])
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/textures/signs/signs.json"))
	var signs: Dictionary = data["signs"]
	for id: String in ids:
		if not signs.has(id):
			_say_bad("no picture for " + id)
	var by: Dictionary[String, Array] = {}
	for id: String in signs:
		var s: Dictionary = signs[id]
		var r := Rect2(s["px"][0], s["px"][1], s["px"][2], s["px"][3])
		var room := Rect2(0, 0, data["sheets"][s["sheet"]][0], data["sheets"][s["sheet"]][1])
		if not room.encloses(r):
			_say_bad("outside its sheet: " + id)
		if absf(r.size.x / r.size.y / (float(s["size"][0]) / float(s["size"][1])) - 1.0) > 0.02:
			_say_bad("stretched: " + id)
		for q: Array in by.get(s["sheet"], []):
			if (q[0] as Rect2).grow(7.0).intersects(r):
				_say_bad("%s touches %s" % [id, q[1]])
		if not by.has(s["sheet"]):
			by[s["sheet"]] = []
		by[s["sheet"]].append([r, id])
	for sheet: String in data["sheets"]:
		for kind: String in ["color.webp", "surf.png"]:
			var img := Image.new()
			var raw: PackedByteArray = FileAccess.get_file_as_bytes("res://assets/textures/signs/signs_%s_%s" % [sheet, kind])
			if not raw.is_empty():
				if kind.ends_with("webp"):
					img.load_webp_from_buffer(raw)
				else:
					img.load_png_from_buffer(raw)
			var k: int = 1 if kind.begins_with("color") else 2
			if img.is_empty() or img.get_width() * k != int(data["sheets"][sheet][0]) or img.get_height() * k != int(data["sheets"][sheet][1]):
				_say_bad("picture missing or wrong size: %s %s" % [sheet, kind])
	print("check: %d words, %d pictures, %d wrong" % [ids.size(), signs.size(), _bad])
