class_name UIKit
extends RefCounted
## Shared look for every Knuckle Mile screen: near-black slate, bone type, one road-paint accent.

const NIGHT := Color("0d1113")
const PANEL := Color("171d20")
const PANEL_HI := Color("232c30")
const LINE := Color("4d5a5f")
const BONE := Color("f1ece1")
const MUTED := Color("aab4b5")
const PAINT := Color("ffb92e")
const CORAL := Color("ff8a75")
const MINT := Color("8fdcb8")
const INK := Color("0d1113")

static var _fonts: Dictionary = {}
static var _theme: Theme


## role: "display" (headings, numbers) or "body". Falls back to the engine font.
static func font(role: String) -> Font:
	if _fonts.has(role):
		return _fonts[role]
	var files: Array[String] = []
	_find_fonts("res://assets/fonts", files)
	files.sort()
	var wants: Array = ["anton", "display", "black", "heavy", "condensed", "bold"] if role == "display" \
			else ["body", "medium", "regular"]
	var found: Font = null
	for want: String in wants:
		for f in files:
			var file_name := f.get_file().to_lower()
			if found == null and want in file_name and not "italic" in file_name:
				found = load(f) as Font
	if found == null and not files.is_empty():
		found = load(files[0]) as Font
	if found == null:
		var v := FontVariation.new()
		v.base_font = ThemeDB.fallback_font
		v.variation_embolden = 0.9 if role == "display" else 0.15
		found = v
	_fonts[role] = found
	return found


static func _find_fonts(dir: String, out: Array[String]) -> void:
	for f in ResourceLoader.list_directory(dir):
		if f.ends_with("/"):
			_find_fonts(dir.path_join(f.trim_suffix("/")), out)
		elif f.get_extension().to_lower() in ["ttf", "otf", "woff2"]:
			out.append(dir.path_join(f))


static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font = font("body")
	t.default_font_size = 26
	t.set_color("font_color", "Label", BONE)
	var track := StyleBoxFlat.new()
	track.bg_color = PANEL_HI
	track.content_margin_left = 6
	track.content_margin_right = 6
	var grab := StyleBoxFlat.new()
	grab.bg_color = MUTED
	for s: String in ["scroll", "scroll_focus"]:
		t.set_stylebox(s, "VScrollBar", track)
	for s: String in ["grabber", "grabber_highlight", "grabber_pressed"]:
		t.set_stylebox(s, "VScrollBar", grab)
	_theme = t
	return t


static func box(bg: Color, pad: int = 28, border: Color = Color.TRANSPARENT, width: int = 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_content_margin_all(pad)
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(3)
	return s


static func panel(bg: Color = PANEL, pad: int = 28) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(bg, pad))
	return p


static func label(text: String, size: int = 26, color: Color = BONE, role: String = "body") -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font(role))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func wrapped(text: String, size: int = 26, color: Color = BONE) -> Label:
	var l := label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


static func vbox(gap: int = 12) -> VBoxContainer:
	var b := VBoxContainer.new()
	b.add_theme_constant_override("separation", gap)
	return b


static func hbox(gap: int = 12) -> HBoxContainer:
	var b := HBoxContainer.new()
	b.add_theme_constant_override("separation", gap)
	return b


static func spacer(w: float = 0.0, h: float = 0.0, expand: bool = false) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(w, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if expand:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return c


static func full(c: Control) -> Control:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return c


static func money(n: int) -> String:
	var digits := str(absi(n))
	var out := ""
	while digits.length() > 3:
		out = "," + digits.right(3) + out
		digits = digits.left(-3)
	return ("-$" if n < 0 else "$") + digits + out


static func ordinal(n: int) -> String:
	if n % 100 in [11, 12, 13]:
		return "%dth" % n
	return "%d%s" % [n, {1: "st", 2: "nd", 3: "rd"}.get(n % 10, "th")]


static func clock(seconds: float) -> String:
	if seconds <= 0.0:
		return "no time"
	var hundredths := int(round(seconds * 100.0))
	@warning_ignore("integer_division")
	return "%d:%02d.%02d" % [hundredths / 6000, (hundredths / 100) % 60, hundredths % 100]


## Makes up and down walk a column in order and wrap at the ends. Call once they are in the tree.
static func chain(items: Array) -> void:
	for i in items.size():
		var c: Control = items[i]
		c.focus_neighbor_top = c.get_path_to(items[wrapi(i - 1, 0, items.size())])
		c.focus_neighbor_bottom = c.get_path_to(items[wrapi(i + 1, 0, items.size())])


## Plays a menu sound through the Sfx autoload if it exists.
static func sound(node: Node, id: String) -> void:
	if not node.is_inside_tree():
		return
	var sfx := node.get_node_or_null("/root/Sfx")
	if sfx and sfx.has_method("play"):
		sfx.call("play", id)
