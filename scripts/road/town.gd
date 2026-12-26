class_name Town
extends RoadPart
## The city: scanned blocks and rows of shops along the pavement, shop signs, light and goods outside the shops, the skyline.
## Crossings are in road_crossings.gd, street lamps in road_hardware.gd, the words on signs in scripts/data/road_words.gd.

const STREET: Array[Array] = [["block_a", 0.75], ["block_b", 0.75], ["block_c", 0.75], ["block_d", 0.75], ["storefronts", 1.0], ["warehouse", 0.35]]
const SHOP_BOX := AABB(Vector3(-8.336, 0.0, -8.263), Vector3(16.672, 8.5, 16.527)) ## room a row of shops takes along the street

static var _town: Dictionary[String, Texture2DArray] = {}


## Street things this file can build, for Scenery._variants(). False when it does not know the kind.
func shape(sh: RoadShape, kind: String) -> bool:
	match kind:
		"bin":
			sh.tube(Vector3.ZERO, Vector3(0, 0.95, 0), 0.28, 0.32, 14, Color(0.22, 0.27, 0.25), 0.2)
			sh.tube(Vector3(0, 0.95, 0), Vector3(0, 1.10, 0), 0.34, 0.16, 14, Color(0.13, 0.14, 0.14), 0.2)
		"crate_stack":
			for o: Vector3 in [Vector3(-0.55, 0.45, 0), Vector3(0.5, 0.45, 0.1), Vector3(0.0, 1.35, 0.05)]:
				sh.box(o, Vector3(0.82, 0.82, 0.82), Color(0.44, 0.35, 0.25))
				for y: float in [-0.36, 0.0, 0.36]:
					sh.box(o + Vector3(0, y, 0), Vector3(0.88, 0.13, 0.88), Color(0.52, 0.42, 0.30))
		"hydrant":
			var hc := Color(0.58, 0.49, 0.18)
			sh.tube(Vector3.ZERO, Vector3(0, 0.62, 0), 0.12, 0.11, 12, hc)
			sh.tube(Vector3(0, 0.62, 0), Vector3(0, 0.78, 0), 0.14, 0.05, 12, hc)
			sh.tube(Vector3(-0.2, 0.45, 0), Vector3(0.2, 0.45, 0), 0.07, 0.07, 10, hc)
		"chimney":
			sh.tube(Vector3(0, -1, 0), Vector3(0, 46, 0), 2.6, 1.7, 20, Color(0.38, 0.32, 0.29))
			for y: float in [36.0, 40.0, 44.0]:
				sh.tube(Vector3(0, y, 0), Vector3(0, y + 1.6, 0), 1.98, 1.93, 20, Color(0.55, 0.53, 0.51))
			for a: int in 4:
				sh.box(Vector3(cos(a * PI / 2.0) * 1.8, 45.7, sin(a * PI / 2.0) * 1.8), Vector3(0.35, 0.35, 0.35), Color(1.0, 0.10, 0.05), 5.0)
		"crane":
			var yc := Color(0.60, 0.48, 0.20)
			sh.truss(Vector3(0, -0.5, 0), Vector3(0, 42, 0), 1.7, 18, 0.16, yc, Vector3.RIGHT)
			sh.truss(Vector3(-13, 42.8, 0), Vector3(38, 42.8, 0), 1.3, 24, 0.13, yc, Vector3.UP)
			sh.beam(Vector3(0, 50, 0), Vector3(30, 43.5, 0), 0.08, yc)
			sh.beam(Vector3(0, 50, 0), Vector3(-12, 43.5, 0), 0.08, yc)
			sh.beam(Vector3(0, 42, 0), Vector3(0, 50, 0), 0.4, yc)
			sh.box(Vector3(-11.5, 41.2, 0), Vector3(2.8, 2.6, 1.6), Color(0.45, 0.45, 0.45))
			for p: Vector3 in [Vector3(38, 43.7, 0), Vector3(0, 50.2, 0), Vector3(-13, 43.7, 0)]:
				sh.box(p, Vector3(0.4, 0.4, 0.4), Color(1.0, 0.10, 0.05), 5.0)
		_:
			return false
	return true


## Street front from scanned facade blocks, then two rows of plain towers whose windows make the skyline.
func _city() -> void:
	const GAP := 4.2
	var every: float = float(_venue["lamps"]["every"])
	var rows: Array[ArrayMesh] = _shop_rows(GAP)
	var own := RandomNumberGenerator.new() # a stream of its own, so the other buildings and props stay where they were
	own.seed = _track.track_seed + 77
	var shops: Array = []
	var last: Array[int] = []
	var style: int = 0
	var paints: Array[Color] = [Color(0.50, 0.30, 0.25), Color(0.64, 0.61, 0.56), Color(0.40, 0.46, 0.52), Color(0.60, 0.52, 0.40), Color(0.32, 0.31, 0.32), Color(0.44, 0.49, 0.45), Color(0.55, 0.40, 0.33)]
	var stock: Array = []
	for e: Array in STREET:
		if e[0] == "storefronts":
			stock.append([[], SHOP_BOX, e[1], e[0]])
			continue
		var src: ArrayMesh = RoadAssets.model(e[0]) as ArrayMesh
		if src == null:
			push_warning("Scenery: no building '%s', leaving it out" % e[0])
			continue
		var box: AABB = src.get_aabb()
		var cuts: Array[ArrayMesh] = []
		for id: String in [e[0], String(e[0]) + "_far"]:
			var cut: ArrayMesh = RoadAssets.model(id) as ArrayMesh
			if cut == null:
				continue
			var m: ArrayMesh = cut.duplicate() as ArrayMesh
			for i: int in m.get_surface_count():
				m.surface_set_material(i, _facade(e[0], cut.surface_get_material(i) as BaseMaterial3D, cut.surface_get_name(i), box.end.z, GAP))
			cuts.append(m)
		stock.append([cuts, box, e[1], e[0]])
	var groups: Dictionary[String, Array] = {}
	for sg: float in [-1.0, 1.0]:
		var s: float = _track.min_s() + 30.0
		while s < _track.max_s() - 40.0 and not stock.is_empty():
			var id: int = _rng.randi() % stock.size()
			if _rng.randf() > float(stock[id][2]):
				continue
			var box: AABB = stock[id][1]
			var mid: float = s + box.size.x * 0.5
			if _near_crossing(mid, box.size.x * 0.5 + 8.0):
				s += 6.0
				continue
			var stand: Transform3D = _stand(mid, 0.0, -sg * PI * 0.5)
			var right: Vector3 = _track.sample(mid).basis.x
			right.y = 0.0
			var p: Vector3 = stand.origin + right.normalized() * sg * (_edge + GAP + box.end.z)
			p.y -= absf(_track.grade(mid)) * box.size.x * 0.5 + 0.05
			var is_shop: bool = stock[id][3] == "storefronts"
			var key: String = "%d|%d" % [id, int(floorf(mid / 64.0))]
			if is_shop:
				p -= right.normalized() * sg * box.end.z # its front wall is at zero, and its foot follows the pavement
				var ends: Array[float] = []
				for e: float in [-1.0, 1.0]:
					ends.append(_track.ground_point(mid - sg * e * Shopfront.HALF, sg * (_edge + GAP - 0.3)).y)
				var tilt: float = clampf((ends[1] - ends[0]) / (2.0 * Shopfront.HALF), -0.06, 0.06)
				p.y = minf(ends[0] + tilt * Shopfront.HALF, ends[1] - tilt * Shopfront.HALF) - 0.03
				stand.basis.x += Vector3(0.0, tilt, 0.0)
				style = (style + 1 + own.randi() % (Shopfront.ROWS.size() - 1)) % Shopfront.ROWS.size()
				key += "|%d" % style
			if not groups.has(key):
				groups[key] = []
			groups[key].append([Transform3D(stand.basis, p), Color(paints[_rng.randi() % paints.size()].darkened(_rng.randf_range(0.0, 0.25)), 1.0),
					Color(fposmod(mid, every * 2.0), sg, _rng.randf(), _trades(own, last) if is_shop else 0)])
			if is_shop:
				shops.append(groups[key][-1] + [mid])
			else: # blocks of one kind differ a little in height and width
				groups[key][-1][0].basis = stand.basis * Basis.from_scale(Vector3(own.randf_range(0.97, 1.0), own.randf_range(0.93, 1.12), 1.0))
			s += box.size.x + (_rng.randf_range(0.0, 0.3) if _rng.randf() < 0.7 else _rng.randf_range(3.0, 9.0))
	_street_signs(groups, stock)
	for key: String in groups:
		var cuts: Array = stock[int(key.get_slice("|", 0))][0]
		if cuts.is_empty():
			cuts = [rows[int(key.get_slice("|", 2))]]
		for l: int in cuts.size(): # full window frames near by, simpler ones down the street
			var mi: MultiMeshInstance3D = _group(cuts[l], groups[key])
			mi.visibility_range_begin = 0.0 if l == 0 else 50.0
			mi.visibility_range_end = 420.0 if l == cuts.size() - 1 else 50.0 # the skyline closes the street beyond
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shop_life(shops, rows, own)
	_skyline()


func _facade(id: String, src: BaseMaterial3D, surface: String, front: float, gap: float) -> ShaderMaterial:
	var m: ShaderMaterial = RoadAssets.shader_material("road_facade")
	if src.albedo_texture != null:
		m.set_shader_parameter("albedo_tex", src.albedo_texture)
	if src.normal_texture != null:
		m.set_shader_parameter("normal_tex", src.normal_texture)
	if src.roughness_texture != null:
		m.set_shader_parameter("rough_tex", src.roughness_texture)
	m.set_shader_parameter("base", src.albedo_color)
	m.set_shader_parameter("tinted", 1.0 if surface.contains("plaster") else (0.7 if surface.contains("trim_01") else (0.6 if id == "warehouse" else 0.0)))
	m.set_shader_parameter("flat_tex", _town_tex("shop_flats"))
	m.set_shader_parameter("glass", 1.0 if surface.contains("glass") else 0.0)
	m.set_shader_parameter("front", front)
	m.set_shader_parameter("noise_tex", RoadAssets.noise_rgb())
	return _lamp_lit(m, gap)


func _lamp_lit(m: ShaderMaterial, gap: float) -> ShaderMaterial:
	var l: Dictionary = _venue["lamps"]
	m.set_shader_parameter("gap", gap)
	m.set_shader_parameter("lamp_every", float(l["every"]))
	m.set_shader_parameter("lamp_x", _edge)
	m.set_shader_parameter("lamp_col", l["color"])
	m.set_shader_parameter("lamp_energy", float(l["energy"]))
	return m


## Pictures made by tools/modeling/shop_rooms.py; the rooms are stacks with one layer per trade.
func _town_tex(id: String) -> Texture:
	var r: Resource = load("res://assets/textures/road/%s.res" % id)
	if r is Texture:
		return r
	if not _town.has(id):
		var layers: Array[Image] = []
		layers.assign(r.get_meta("layers"))
		var t := Texture2DArray.new()
		t.create_from_images(layers)
		_town[id] = t
	return _town[id]


## The rows of shops of shopfront.gd, one mesh per layout, with their materials.
func _shop_rows(gap: float) -> Array[ArrayMesh]:
	var solid: ShaderMaterial = _lamp_lit(RoadAssets.shader_material("road_shop"), gap)
	var glass: ShaderMaterial = _lamp_lit(RoadAssets.shader_material("road_shop_glass"), gap)
	for m: ShaderMaterial in [solid, glass]:
		m.set_shader_parameter("noise_tex", RoadAssets.noise_rgb())
	solid.set_shader_parameter("sign_tex", load(RoadSigns.ROOT + "signs_shops_color.webp"))
	solid.set_shader_parameter("sign_surf", load(RoadSigns.ROOT + "signs_shops_surf.png"))
	var names := PackedVector4Array()
	for id: String in RoadWords.TRADES.map(func(t: Array) -> String: return t[0]) + RoadWords.TRADES.map(func(t: Array) -> String: return t[1]) + RoadWords.CLOSED:
		var r: Rect2 = RoadSigns.uv_of(id)
		names.append(Vector4(r.position.x, r.position.y, r.size.x, r.size.y))
	solid.set_shader_parameter("names", names)
	for t: String in ["room", "show", "flat"]:
		glass.set_shader_parameter(t + "_tex", _town_tex("shop_%ss" % t))
	var rows: Array[ArrayMesh] = []
	for i: int in Shopfront.ROWS.size():
		rows.append(Shopfront.row(i, solid, glass))
	for kind: String in Shopfront.THINGS:
		rows.append(Shopfront.thing(kind, solid))
	return rows


## Who trades in the three shops of a row, as one digit each: 0 to 7 open, 8 shuttered, 9 dark for the night.
func _trades(rg: RandomNumberGenerator, last: Array[int]) -> int:
	var out: int = 0
	for i: int in 3:
		var t: int = rg.randi() % 8
		while t in last:
			t = (t + 1) % 8
		last.append(t)
		if last.size() > 5: # no trade twice within sight
			last.pop_front()
		var r: float = rg.randf()
		out += [1, 10, 100][i] * (8 if r < 0.17 else (9 if r < 0.30 else t))
	return out


## Light on the pavement before open shops, and what the trade puts outside.
func _shop_life(shops: Array, meshes: Array[ArrayMesh], rg: RandomNumberGenerator) -> void:
	var spill: ShaderMaterial = RoadAssets.shader_material("road_spill")
	spill.set_shader_parameter("noise_tex", RoadAssets.noise())
	var card := PlaneMesh.new()
	card.size = Vector2(6.6, 4.0)
	card.center_offset = Vector3(0, 0, 2.0)
	card.material = spill
	var cool: Array[int] = [1, 3, 5]
	var usual: Array[Array] = [[0, 0, 2], [1, 1, 3], [0, 2, 3], [6, 3], [2, 6, 7], [4, 4, 7], [2, 3], [6, 2, 7]]
	var lots: Dictionary[String, Array] = {}
	for e: Array in shops:
		for i: int in 3:
			var digit: int = int(int((e[2] as Color).a) / [1, 10, 100][i]) % 10
			var at: Transform3D = (e[0] as Transform3D).translated_local(Vector3((i - 1) * Shopfront.UNIT, 0.0, 0.0))
			var sg: float = (e[2] as Color).g
			var here: float = float(e[3]) - sg * (i - 1) * Shopfront.UNIT
			var foot: float = _track.ground_point(here, sg * (_edge + 4.2)).y
			var kerb: float = _track.ground_point(here, sg * (_edge + 0.7)).y
			at.origin.y = foot # tables and light lie on the pavement, which falls towards the road
			at.basis.z += Vector3(0.0, (kerb - foot) / 3.5, 0.0)
			var data: Color = e[2]
			data.r = fposmod(data.r - data.g * (i - 1) * Shopfront.UNIT, float(_venue["lamps"]["every"]) * 2.0)
			data.a = digit * 111.0 # its own mesh counts as shop 0
			var cell: int = int(float(e[3]) / 64.0)
			var put: Array[Array] = []
			if digit < 8:
				put.append(["spill|%d" % cell, at.translated_local(Vector3(0, 0.075, 0.02)), Color(0.18, 0.22, 0.24) if digit in cool else Color(0.36, 0.23, 0.12)])
				if rg.randf() < 0.8:
					put.append(["%d|%d" % [usual[digit][rg.randi() % usual[digit].size()], cell], at, Color.WHITE])
			elif rg.randf() < 0.6:
				put.append(["%d|%d" % [5 if rg.randf() < 0.7 else 7, cell], at, Color.WHITE])
			for p: Array in put:
				if not lots.has(p[0]):
					lots[p[0]] = []
				lots[p[0]].append([p[1], p[2], data])
	for key: String in lots:
		var lit: bool = key.begins_with("spill")
		var mi: MultiMeshInstance3D = _group(card if lit else meshes[Shopfront.ROWS.size() + int(key.get_slice("|", 0))], lots[key])
		mi.visibility_range_end = 220.0 if lit else 130.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Backlit signs standing out from the walls: small ones over open shops, tall ones on a few apartment blocks.
func _street_signs(groups: Dictionary[String, Array], stock: Array) -> void:
	var rg := RandomNumberGenerator.new() # a stream of its own, so nothing else in the town moves
	rg.seed = _track.track_seed + 5
	var dark := Color(0.10, 0.10, 0.11)
	var last: int = 0
	var cells: Dictionary[int, Array] = {} # 64 m of street -> [boards, their frames, middle]
	for key: String in groups:
		var box: AABB = stock[int(key.get_slice("|", 0))][1]
		var shops: bool = stock[int(key.get_slice("|", 0))][3] == "storefronts"
		if box.size.y < 10.0 and not shops:
			continue
		for b: Array in groups[key]:
			if rg.randf() > (0.95 if shops else 0.16):
				continue
			var at := Vector3(rg.randf_range(-0.3, 0.3) * box.size.x, 0, 0)
			var id: String = ""
			if shops:
				var place: int = rg.randi() % 3
				var trade: int = int((b[2] as Color).a / [1, 10, 100][place]) % 10
				if trade > 7: # closed
					continue
				id = RoadWords.TRADES[trade][2]
				at.x = (place - 1) * Shopfront.UNIT + Shopfront.UNIT * 0.5 - 0.35
			else:
				last = (last + 1 + rg.randi() % (RoadWords.TALL.size() - 1)) % RoadWords.TALL.size()
				id = RoadWords.TALL[last]
			var size: Vector2 = RoadSigns.size_of(id)
			at += Vector3(0, 4.45 if shops else 4.6 + size.y * 0.5, size.x * 0.5 + 0.18 + (0.0 if shops else box.end.z - 0.35))
			var mid: Transform3D = (b[0] as Transform3D) * Transform3D(Basis.IDENTITY, at)
			var cell: int = int(key.get_slice("|", 1))
			if not cells.has(cell):
				cells[cell] = [RoadSigns.Batch.new(), [], mid.origin]
			(cells[cell][1] as Array).append([mid * Transform3D(Basis.from_scale(Vector3(0.20, size.y + 0.10, size.x + 0.10)), Vector3.ZERO), dark, Color.BLACK])
			var near := Transform3D(mid.basis, mid.origin - cells[cell][2])
			for sg: float in [-1.0, 1.0]:
				(cells[cell][0] as RoadSigns.Batch).add(id, near * Transform3D(Basis(Vector3.UP, sg * PI * 0.5), Vector3(sg * 0.11, 0, 0)), 1.1 if shops else 0.8)
				(cells[cell][1] as Array).append([mid * Transform3D(Basis.from_scale(Vector3(0.05, 0.05, 0.4)), Vector3(0, sg * size.y * 0.36, -size.x * 0.5 - 0.08)), dark, Color.BLACK])
	var bar := RoadShape.new()
	bar.box(Vector3.ZERO, Vector3.ONE, Color.WHITE)
	var frame: ArrayMesh = bar.mesh(_prop_mat)
	for cell: int in cells:
		_single((cells[cell][0] as RoadSigns.Batch).mesh(), Transform3D(Basis.IDENTITY, cells[cell][2]), 360.0, false)
		var mi: MultiMeshInstance3D = _group(frame, cells[cell][1])
		mi.visibility_range_end = 200.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _skyline() -> void:
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	box.material = RoadAssets.shader_material("road_building")
	var tones: Array[Color] = [Color(0.45, 0.38, 0.34), Color(0.42, 0.41, 0.40), Color(0.50, 0.46, 0.42), Color(0.33, 0.35, 0.37)]
	var groups: Dictionary[int, Array] = {}
	for layer: int in 2:
		for sg: float in [-1.0, 1.0]:
			var s: float = _track.min_s() + 30.0
			while s < _track.max_s() - 40.0:
				var w: float = _rng.randf_range(18.0, 34.0) * (1.0 + layer * 0.5)
				var dep: float = _rng.randf_range(16.0, 26.0) * (1.0 + layer * 0.4)
				var h: float = _rng.randf_range(22.0, 48.0) if layer == 0 else _rng.randf_range(40.0, 125.0)
				var mid: float = s + w * 0.5
				var stand: Transform3D = _stand(mid, 0.0)
				var p: Vector3 = stand.origin + stand.basis.x * sg * (_edge + ([44.0, 165.0][layer] as float) + _rng.randf() * 34.0)
				p.y -= absf(_track.grade(mid)) * w * 0.5 + 0.3
				var g: int = int(floorf(mid / (Scenery.CHUNK * 2.0))) * 2 + layer
				if not groups.has(g):
					groups[g] = []
				var tone: Color = tones[_rng.randi() % tones.size()].darkened(_rng.randf_range(0.0, 0.3))
				for part: Array in [[Vector3(w, h, dep), 0.0], [Vector3(w * 0.4, 4.0, dep * 0.4), h]]:
					var sz: Vector3 = part[0]
					groups[g].append([Transform3D(stand.basis * Basis.from_scale(sz), p + Vector3(0, float(part[1]) + sz.y * 0.5, 0)), tone, Color(sz.x, sz.y, sz.z, _rng.randf())])
				s += w + _rng.randf_range(8.0, 40.0) * (1.0 + layer)
	for g: int in groups:
		var mi: MultiMeshInstance3D = _group(box, groups[g])
		mi.visibility_range_end = [1300.0, 2400.0][posmod(g, 2)]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
