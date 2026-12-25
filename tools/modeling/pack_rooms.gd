extends SceneTree
## Packs the pictures of shop_rooms.py into compressed texture stacks in assets/textures/road.
## tools/heavy.sh godot --headless --path . -s tools/modeling/pack_rooms.gd -- <folder with the pictures>
const OUT := "res://assets/textures/road/"


func _init() -> void:
	var from: String = OS.get_cmdline_user_args()[0]
	for set_: Array in [["room", 8, "shop_rooms", Image.FORMAT_RGB8], ["show", 8, "shop_shows", Image.FORMAT_RGBA8], ["flat", 4, "shop_flats", Image.FORMAT_RGB8]]:
		var list: Array[Image] = []
		for i: int in int(set_[1]):
			var im := Image.load_from_file("%s/%s_%d.png" % [from, set_[0], i])
			im.convert(set_[3])
			if set_[0] == "show":
				im.fix_alpha_edges()
			im.generate_mipmaps()
			im.compress(Image.COMPRESS_S3TC)
			list.append(im)
		var t := Resource.new() # a texture stack would be saved empty without a window, so the game makes it when it loads
		t.set_meta("layers", list)
		print(set_[2], " ", ResourceSaver.save(t, OUT + String(set_[2]) + ".res", ResourceSaver.FLAG_COMPRESS))
	var s := Image.load_from_file(from + "/signs.png")
	s.convert(Image.FORMAT_L8)
	s.generate_mipmaps()
	print("signs ", ResourceSaver.save(ImageTexture.create_from_image(s), OUT + "shop_signs.res", ResourceSaver.FLAG_COMPRESS))
	quit()
