class_name Town
extends RoadPart
## The bazaar town: scanned blocks and rows of shops along the pavement, shop signs, light and goods outside the shops,
## stalls, strings of bulbs over the street, the houses behind. Pieces and measurements are in bazaar.gd and shopfront.gd.
## Crossings are in road_crossings.gd, street lamps in road_hardware.gd, the words on signs in scripts/data/road_words.gd.

const STREET: Array[Array] = [["block_a", 0.75], ["block_b", 0.75], ["block_c", 0.75], ["block_d", 0.75], ["storefronts", 1.0]]
## Washed lime colours of the walls: pink, mint, sky, yellow, cream.
const PAINTS: Array[Color] = [Color(0.62, 0.33, 0.34), Color(0.33, 0.51, 0.40), Color(0.29, 0.43, 0.54), Color(0.63, 0.47, 0.20), Color(0.62, 0.54, 0.40)]
const WALL_ADS: Array[String] = ["wall_cement", "wall_paint", "wall_soda", "wall_tyre", "wall_oil"]
const GAP := 4.2 ## metres from the pavement edge to the shop fronts
const STRING_EVERY := 51.0 ## one and a half lamp spacings: a string of bulbs always hangs between two lamps
const SHOP_BOX := AABB(Vector3(-8.336, 0.0, -8.263), Vector3(16.672, 8.5, 16.527)) ## room a row of shops takes along the street

static var _town: Dictionary[String, Texture2DArray] = {}

var _lost: Array = [] ## houses left out for a fuel station: [from the world into the house, half its length]


## Street things this file can build, for Scenery._variants(). False when it does not know the kind.
func shape(sh: RoadShape, kind: String) -> bool:
	match kind:
		"bin":
			sh.tube(Vector3.ZERO, Vector3(0, 0.95, 0), 0.28, 0.32, 14, Color(0.22, 0.27, 0.25), 0.2)
			sh.tube(Vector3(0, 0.95, 0), Vector3(0, 1.10, 0), 0.34, 0.16, 14, Color(0.13, 0.14, 0.14), 0.2)
		_:
			return false
	return true


## Street front: scanned blocks with small shops along their foot, rows of shops, then two rows of plain houses behind.
func _city() -> void:
	var every: float = float(_venue["lamps"]["every"])
	var solid: ShaderMaterial = _shop_material("road_shop")
	var glass: ShaderMaterial = _shop_material("road_shop_glass")
	var rows: Array[ArrayMesh] = []
	for i: int in Shopfront.ROWS.size():
		rows.append(Bazaar.dress_row(i, solid, glass))
	var own := RandomNumberGenerator.new() # a stream of its own, so the other buildings and props stay where they were
	own.seed = _track.track_seed + 77
	var shops: Array = [] # [place, its instance data, trade, road position, kind: 0 no awning, 1 awning, 2 at the foot of a block]
	var last: Array[int] = []
	var style: int = 0
	var paint: int = 0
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
				m.surface_set_material(i, _facade(cut.surface_get_material(i) as BaseMaterial3D, cut.surface_get_name(i), box))
			cuts.append(m)
		stock.append([cuts, box, e[1], e[0]])
	var groups: Dictionary[String, Array] = {}
	var fronts: Dictionary[String, Array] = {} # "dress|block|cell" and "front|kind|cell"
	var walls: Array = [[], []] # left and right: [from, to, height a wire can hang at]
	var kept: Array[Vector2] = [] # from and to of the houses that stay on the side of the stations
	var ads: Array = [] # painted end walls towards the riders: [cell, place]
	for sg: float in [-1.0, 1.0]:
		var s: float = _track.min_s() + 30.0
		var open_end: bool = false
		while s < _track.max_s() - 40.0 and not stock.is_empty():
			var id: int = _rng.randi() % stock.size()
			if _rng.randf() > float(stock[id][2]):
				continue
			var box: AABB = stock[id][1]
			var mid: float = s + box.size.x * 0.5
			if _near_crossing(mid, box.size.x * 0.5 + 8.0):
				s += 6.0
				open_end = true
				continue
			var stand: Transform3D = _stand(mid, 0.0, -sg * PI * 0.5)
			var right: Vector3 = _track.sample(mid).basis.x
			right.y = 0.0
			var p: Vector3 = stand.origin + right.normalized() * sg * (_edge + GAP + box.end.z)
			p.y -= absf(_track.grade(mid)) * box.size.x * 0.5 + 0.05
			var is_shop: bool = stock[id][3] == "storefronts"
			var cell: int = int(floorf(mid / 64.0))
			var key: String = "%d|%d" % [id, cell]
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
			paint = (paint + 1 + _rng.randi() % (PAINTS.size() - 1)) % PAINTS.size() # never two alike side by side
			groups[key].append([Transform3D(stand.basis, p), Color(PAINTS[paint].darkened(_rng.randf_range(0.0, 0.25)), 1.0),
					Color(fposmod(mid, every * 2.0), sg, _rng.randf(), _trades(own, last) if is_shop else 0)])
			var it: Array = groups[key][-1]
			if is_shop:
				for i: int in 3:
					var data: Color = it[2]
					data.r = fposmod(data.r - sg * (i - 1) * Shopfront.UNIT, every * 2.0)
					data.a = (int((it[2] as Color).a) / [1, 10, 100][i] % 10) * 111.0 # its own mesh counts as shop 0
					shops.append([(it[0] as Transform3D).translated_local(Vector3((i - 1) * Shopfront.UNIT, 0.0, 0.0)), data, int(data.a) % 10,
							mid - sg * (i - 1) * Shopfront.UNIT, mini(int(Shopfront.ROWS[style][i][2]), 1)])
			else: # blocks of one kind differ a little in height and width
				it[0].basis = stand.basis * Basis.from_scale(Vector3(own.randf_range(0.97, 1.0), own.randf_range(0.93, 1.12), 1.0))
				var data := Color((it[2] as Color).r, sg, (it[2] as Color).b, 888.0)
				(fronts.get_or_add("dress|%d|%d" % [id, int(floorf(mid / 128.0))], []) as Array).append(
						[(it[0] as Transform3D).translated_local(Vector3(0.0, 0.0, box.end.z - Bazaar.WALL)), it[1], data])
				_foot(it, stand, mid, sg, box, own, last, fronts, shops)
				if open_end: # between the two columns of side windows
					ads.append([cell, (it[0] as Transform3D) * Transform3D(Basis(Vector3.UP, sg * PI * 0.5).scaled(Vector3.ONE * 0.9), Vector3(sg * (box.size.x * 0.5 - 0.30), 6.6, sg * 1.5))])
			if RoadsideStops.meets(_track, it[0], box):
				_lost.append([(it[0] as Transform3D).affine_inverse(), box.size.x * 0.5])
			elif sg == RoadTrack.KEEP:
				kept.append(Vector2(s, s + box.size.x))
			walls[int(sg > 0.0)].append([s, s + box.size.x, (Bazaar.row_top(style) if is_shop else box.size.y * 0.93) - 0.3 - absf(_track.grade(mid)) * box.size.x])
			var gap: float = _rng.randf_range(0.0, 0.3) if _rng.randf() < 0.7 else _rng.randf_range(3.0, 9.0)
			open_end = gap > 2.0
			s += box.size.x + gap
	_street_signs(groups, stock, ads)
	for key: String in groups:
		var cuts: Array = stock[int(key.get_slice("|", 0))][0]
		if cuts.is_empty():
			cuts = [rows[int(key.get_slice("|", 2))]]
		for l: int in cuts.size(): # full window frames near by, simpler ones down the street
			var mi: MultiMeshInstance3D = _group(cuts[l], groups[key])
			mi.visibility_range_begin = 0.0 if l == 0 else 50.0
			mi.visibility_range_end = 420.0 if l == cuts.size() - 1 else 50.0 # the houses behind close the street beyond
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pieces: Dictionary[String, ArrayMesh] = {}
	for key: String in fronts:
		var kind: String = key.get_slice("|", 0)
		var id: int = int(key.get_slice("|", 1))
		if not pieces.has(kind + str(id)):
			pieces[kind + str(id)] = Bazaar.dress(stock[id][3], solid) if kind == "dress" else Bazaar.front(id, solid, glass)
		var mi: MultiMeshInstance3D = _group(pieces[kind + str(id)], _still(fronts[key]))
		mi.visibility_range_end = 230.0 if kind == "dress" else 420.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shop_life(shops, solid, own)
	_bulbs(walls, shops)
	for at: float in _track.stops:
		_yard_walls(at, kept)
	_skyline()


## Without what belongs to a house that gave way to a fuel station: its shops, goods, light and bulbs.
func _still(list: Array) -> Array:
	return list if _lost.is_empty() else list.filter(func(e: Array) -> bool: return not _homeless((e[0] as Transform3D).origin))


func _homeless(p: Vector3) -> bool:
	for h: Array in _lost:
		var q: Vector3 = (h[0] as Transform3D) * p
		if absf(q.x) < float(h[1]) + 0.2 and absf(q.z) < 16.0:
			return true
	return false


## Closes the open ground between a fuel station and the next house on either side with a plastered wall.
func _yard_walls(at: float, kept: Array[Vector2]) -> void:
	const FRONT := GAP + 0.7
	const BACK := RoadsideStops.DEEP - 0.2
	for dir: float in [-1.0, 1.0]:
		var next: float = 60.0
		for h: Vector2 in kept:
			var ds: float = (h.x if dir > 0.0 else h.y) - at
			if ds * dir > 10.0:
				next = minf(next, ds * dir)
		var line: Array[Vector2] = [Vector2(19.0, BACK), Vector2(next + 0.3, BACK)] # [metres from the middle, metres past the verge]
		if next > 31.0:
			line = [Vector2(19.0, BACK), Vector2(30.6, FRONT), Vector2(next + 0.3, FRONT)]
		var sh := RoadShape.new()
		var ad := RoadSigns.Batch.new()
		var origin: Vector3 = _track.sample(at + dir * line[0].x).origin
		for i: int in line.size() - 1:
			var parts: int = maxi(1, roundi(line[i].distance_to(line[i + 1]) / 3.6))
			for k: int in parts:
				var a: Vector2 = line[i].lerp(line[i + 1], float(k) / parts)
				var b: Vector2 = line[i].lerp(line[i + 1], float(k + 1) / parts)
				var p: Vector3 = _track.ground_point(at + dir * a.x, RoadTrack.KEEP * (_edge + a.y)) - origin
				var q: Vector3 = _track.ground_point(at + dir * b.x, RoadTrack.KEEP * (_edge + b.y)) - origin
				var turn: Basis = Basis.looking_at(q - p, Vector3.UP)
				for part: Array in [[-0.1, 1.3, 0.18, Color(0.36, 0.33, 0.30)], [1.25, 1.7, 0.18, Color(0.58, 0.53, 0.43)], [2.12, 0.08, 0.28, Color(0.42, 0.41, 0.39)]]:
					sh.box((p + q) * 0.5 + Vector3.UP * float(part[0]), Vector3(part[2], part[1], p.distance_to(q) + 0.02), part[3], 0.05, 0.0, turn)
				sh.box(p + Vector3.UP * 0.8, Vector3(0.32, 2.9, 0.32), Color(0.52, 0.48, 0.40), 0.05, 0.0, turn)
		if next > 38.0: # an advert on the length along the pavement
			var s: float = at + dir * (30.6 + next) * 0.5
			var x: float = RoadTrack.KEEP * (_edge + FRONT - 0.18) # in front of the pillars, which would hide letters
			var face: Transform3D = _stand(s, x, -RoadTrack.KEEP * PI * 0.5)
			ad.add(WALL_ADS[int(at + dir) % WALL_ADS.size()], Transform3D(face.basis.scaled(Vector3.ONE * 0.80), face.origin - origin + Vector3.UP * 1.18), 0.0, Color.WHITE, 0.30)
		_single(ad.mesh(sh.mesh(_prop_mat)), Transform3D(Basis.IDENTITY, origin), 420.0, false)


## Small shops side by side along the foot of a block, each standing on the pavement at its own height.
func _foot(block: Array, stand: Transform3D, mid: float, sg: float, box: AABB, own: RandomNumberGenerator, last: Array[int], fronts: Dictionary[String, Array], shops: Array) -> void:
	var many: int = roundi(box.size.x / Shopfront.UNIT)
	var wide: float = (box.size.x - Bazaar.WALL) / many
	var stairs: int = own.randi() % many
	for i: int in many:
		var u: float = (i - (many - 1) * 0.5) * wide
		var here: float = mid - sg * u
		var ends: Array[float] = []
		for e: float in [-0.5, 0.5]:
			ends.append(_track.ground_point(here - sg * e * wide, sg * (_edge + GAP - 0.2)).y)
		var at := Transform3D(stand.basis, (block[0] as Transform3D) * Vector3(u, 0.0, box.end.z - Bazaar.WALL + Bazaar.OUT))
		at.basis.x = at.basis.x * (wide / Shopfront.UNIT) + Vector3(0.0, clampf(ends[1] - ends[0], -0.4, 0.4) / Shopfront.UNIT, 0.0)
		at.origin.y = (ends[0] + ends[1]) * 0.5
		var kind: int = 2 if i == stairs else own.randi() % 2
		@warning_ignore("integer_division")
		var trade: int = _trades(own, last) / 100
		var seed_part: float = (floorf(own.randf() * 24.0) * 4.0 + shops.size() % 4 + 0.5) / 97.0 # closed neighbours never carry the same board
		var data := Color(fposmod(here, float(_venue["lamps"]["every"]) * 2.0), sg, seed_part, trade * 111.0)
		(fronts.get_or_add("front|%d|%d" % [kind, int(floorf(mid / 128.0))], []) as Array).append([at, block[1], data])
		shops.append([at, data, trade, here, 2])


func _facade(src: BaseMaterial3D, surface: String, box: AABB) -> ShaderMaterial:
	var m: ShaderMaterial = RoadAssets.shader_material("road_facade")
	if src.albedo_texture != null:
		m.set_shader_parameter("albedo_tex", src.albedo_texture)
	if src.normal_texture != null:
		m.set_shader_parameter("normal_tex", src.normal_texture)
	if src.roughness_texture != null:
		m.set_shader_parameter("rough_tex", src.roughness_texture)
	m.set_shader_parameter("base", src.albedo_color)
	var coat: Array = [0, 0.05] # what is painted over the scan, and how bright the scan itself is on average
	if surface.contains("plaster"):
		coat = [1, 0.19]
	elif surface.contains("objects"):
		coat = [2, 0.048]
	elif surface.contains("trim"):
		coat = [3, 0.087 if surface.contains("01") else 0.024]
	m.set_shader_parameter("coat", coat[0])
	m.set_shader_parameter("level", 1.0 / float(coat[1]))
	m.set_shader_parameter("flat_tex", _town_tex("shop_flats"))
	m.set_shader_parameter("glass", 1.0 if surface.contains("glass") else 0.0)
	m.set_shader_parameter("front", box.end.z)
	m.set_shader_parameter("high", box.size.y)
	m.set_shader_parameter("noise_tex", RoadAssets.noise_rgb())
	return _lamp_lit(m)


func _lamp_lit(m: ShaderMaterial) -> ShaderMaterial:
	var l: Dictionary = _venue["lamps"]
	m.set_shader_parameter("gap", GAP)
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


## The one material of everything solid at the shops ("road_shop") or of all their panes ("road_shop_glass").
func _shop_material(shader: String) -> ShaderMaterial:
	var m: ShaderMaterial = _lamp_lit(RoadAssets.shader_material(shader))
	m.set_shader_parameter("noise_tex", RoadAssets.noise_rgb())
	if shader == "road_shop_glass":
		for t: String in ["room", "show", "flat"]:
			m.set_shader_parameter(t + "_tex", _town_tex("shop_%ss" % t))
		return m
	m.set_shader_parameter("sign_tex", load(RoadSigns.ROOT + "signs_shops_color.webp"))
	m.set_shader_parameter("sign_surf", load(RoadSigns.ROOT + "signs_shops_surf.png"))
	var names := PackedVector4Array()
	for id: String in RoadWords.TRADES.map(func(t: Array) -> String: return t[0]) + RoadWords.TRADES.map(func(t: Array) -> String: return t[1]) + RoadWords.CLOSED:
		var r: Rect2 = RoadSigns.uv_of(id)
		names.append(Vector4(r.position.x, r.position.y, r.size.x, r.size.y))
	m.set_shader_parameter("names", names)
	return m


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


## Light on the pavement before open shops, what the trade puts outside, and stalls before some of the closed ones.
func _shop_life(shops: Array, solid: ShaderMaterial, rg: RandomNumberGenerator) -> void:
	var spill: ShaderMaterial = RoadAssets.shader_material("road_spill")
	spill.set_shader_parameter("noise_tex", RoadAssets.noise())
	var card := PlaneMesh.new()
	card.size = Vector2(6.6, 4.0)
	card.center_offset = Vector3(0, 0, 2.0)
	card.material = spill
	var cool: Array[int] = [1, 3, 5]
	var usual: Array[Array] = [[0, 0, 2], [1, 1, 3], [0, 2, 3], [6, 3], [2, 6, 7], [4, 4, 7], [2, 3], [6, 2, 7]]
	var lots: Dictionary[String, Array] = {}
	var stalls: Array = [-1000.0, 0] # road position of the last tea stall, and which cart comes next
	for e: Array in shops:
		var data: Color = e[1]
		var digit: int = e[2]
		var here: float = e[3]
		var sg: float = data.g
		var at: Transform3D = e[0]
		at.basis.x = at.basis.x.normalized() # goods keep their size before a wider shop
		var foot: float = _track.ground_point(here, sg * (_edge + GAP)).y
		var kerb: float = _track.ground_point(here, sg * (_edge + 0.7)).y
		at.origin.y = foot # tables and light lie on the pavement, which falls towards the road
		var level: Transform3D = at
		at.basis.z += Vector3(0.0, (kerb - foot) / 3.5, 0.0)
		var cell: int = int(floorf(here / 64.0))
		var put: Array[Array] = []
		if digit < 8:
			put.append(["spill|%d" % cell, at.translated_local(Vector3(0, 0.075, 0.30 if e[4] == 2 else 0.02)), Color(0.18, 0.22, 0.24) if digit in cool else Color(0.36, 0.23, 0.12), data])
			if rg.randf() < 0.8:
				put.append(["thing%d|%d" % [usual[digit][rg.randi() % usual[digit].size()], cell], at, Color.WHITE, data])
		elif rg.randf() < 0.11 and here > 60.0 and not _near_crossing(here, 16.0):
			put.append(_stall(level, here, sg, kerb, int(e[4]), cell, stalls))
		elif rg.randf() < 0.45:
			put.append(["thing%d|%d" % [5 if rg.randf() < 0.7 else 7, cell], at, Color.WHITE, data])
		for p: Array in put:
			(lots.get_or_add(p[0], []) as Array).append([p[1], p[2], p[3]])
	var made: Dictionary[String, Mesh] = {"spill": card}
	for key: String in lots:
		var kind: String = key.get_slice("|", 0)
		if not made.has(kind):
			made[kind] = Bazaar.stall(Bazaar.STALLS[int(kind)], solid) if kind.is_valid_int() else Shopfront.thing(Shopfront.THINGS[int(kind.trim_prefix("thing"))], solid)
		var mi: MultiMeshInstance3D = _group(made[kind], _still(lots[key]))
		mi.visibility_range_end = 220.0 if kind == "spill" else (180.0 if kind.is_valid_int() else 130.0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## A cart, or now and then a tea stall, against the front of a closed shop. Solid, and no nearer than 0.4 m to the pavement edge
## (3 m from the lanes). Props that are placed later keep off its ground.
func _stall(at: Transform3D, here: float, sg: float, kerb: float, kind: int, cell: int, last: Array) -> Array:
	var pick: int = int(last[1]) % 2
	if kind == 0 and here - float(last[0]) > 500.0 or kind == 0 and here < float(last[0]) - 500.0: # its roof needs a front without awning
		pick = 2
		last[0] = here
	last[1] += 1
	var x: float = sg * (_edge + GAP - Bazaar.STALL_Z)
	at.origin.y = lerpf(kerb, at.origin.y, 0.45)
	var gone: bool = _homeless(at.origin)
	if not gone:
		_track.add_obstacle(here, x, Bazaar.STALL_R[pick], "stall", false)
	(_sc._clear.get_or_add(int(floorf(here / 16.0)), []) as Array).append(Vector3(here, x, 2.6))
	if pick == 2 and RoadSigns.has("tea_board") and not gone and not RoadsideStops.on_ground(_track, here, x, 3.0):
		var words := RoadSigns.Batch.new()
		words.add("tea_board", Transform3D(Basis.IDENTITY, Bazaar.TEA_BOARD), 0.25, Color.WHITE, 0.6)
		_single(words.mesh(), at, 220.0, false)
	return ["%d|%d" % [pick, cell], at, Color.WHITE, Color(fposmod(here, float(_venue["lamps"]["every"]) * 2.0), sg, 0.5, 0.0)]


## Strings of small bulbs from wall to wall, never lower than 6.5 m over the road, and loops of them along open shops.
func _bulbs(walls: Array, shops: Array) -> void:
	var mat: ShaderMaterial = RoadAssets.shader_material("road_bulbs")
	var rg := RandomNumberGenerator.new()
	rg.seed = _track.track_seed + 4177
	var lots: Dictionary[String, Array] = {}
	var half: float = _edge + GAP + 0.15
	var none := Color(0, 0, 0, 0)
	var s: float = STRING_EVERY / 6.0 + STRING_EVERY
	while s < _track.length + 400.0:
		for tries: int in 9: # where a wall stands on both sides
			var at: float = s + (tries + 1) / 2 * (2.2 if tries % 2 == 1 else -2.2)
			var top: float = 8.8
			for side: Array in walls:
				var here: float = 0.0
				for w: Array in side:
					if at > float(w[0]) + 0.4 and at < float(w[1]) - 0.4:
						here = w[2]
				top = minf(top, here)
			if top < 7.0 or _near_crossing(at, 11.0) or absf(at - RoadTrack.START_LINE_S) < 12.0 or absf(at - _track.length) < 12.0:
				continue
			var low: float = maxf(6.6, top - rg.randf_range(1.2, 2.0))
			var t: Transform3D = _track.sample(at)
			var x := Vector3(t.basis.x.x, 0.0, t.basis.x.z).normalized()
			var b := Basis(x * half, Vector3.UP * (top - low), x.cross(Vector3.UP))
			(lots.get_or_add("%d|%d" % [int(rg.randf() < 0.35), int(floorf(at / 192.0))], []) as Array).append([Transform3D(b, t.origin + Vector3.UP * low), Color.WHITE, none])
			break
		s += STRING_EVERY
	for e: Array in shops:
		if int(e[4]) == 2 and int(e[2]) < 8 and rg.randf() < 0.55:
			(lots.get_or_add("2|%d" % int(floorf(float(e[3]) / 96.0)), []) as Array).append([e[0], Color.WHITE, none])
	for key: String in lots:
		var kind: int = int(key.get_slice("|", 0))
		var mi: MultiMeshInstance3D = _group(Bazaar.bulbs(kind, mat), _still(lots[key]) if kind == 2 else lots[key])
		mi.visibility_range_end = 220.0 if kind == 2 else 520.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Backlit signs standing out from the walls: small ones over open shops, tall ones on some blocks; painted end walls.
func _street_signs(groups: Dictionary[String, Array], stock: Array, ads: Array) -> void:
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
			if rg.randf() > (0.95 if shops else 0.42):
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
				var sh: Array = Bazaar.BLOCKS[stock[int(key.get_slice("|", 0))][3]][1]
				var i: int = rg.randi() % (sh.size() - 1)
				at.x = (sh[i].x + sh[i].y * 0.5 + sh[i + 1].x - sh[i + 1].y * 0.5) * 0.5 # between two windows, clear of balconies and shades
			var size: Vector2 = RoadSigns.size_of(id)
			var arm: float = 0.0 if shops else 0.8 # hung out past the balconies, so that these never hide a letter
			at += Vector3(0, 4.45 if shops else 4.6 + size.y * 0.5, size.x * 0.5 + 0.18 + (0.0 if shops else box.end.z - 0.35 + arm))
			if RoadsideStops.meets(_track, b[0], box): # no house there, a fuel station has its place
				continue
			var mid: Transform3D = (b[0] as Transform3D) * Transform3D(Basis.IDENTITY, at)
			var cell: int = int(key.get_slice("|", 1))
			if not cells.has(cell):
				cells[cell] = [RoadSigns.Batch.new(), [], mid.origin]
			(cells[cell][1] as Array).append([mid * Transform3D(Basis.from_scale(Vector3(0.20, size.y + 0.10, size.x + 0.10)), Vector3.ZERO), dark, Color.BLACK])
			var near := Transform3D(mid.basis, mid.origin - cells[cell][2])
			for sg: float in [-1.0, 1.0]:
				(cells[cell][0] as RoadSigns.Batch).add(id, near * Transform3D(Basis(Vector3.UP, sg * PI * 0.5), Vector3(sg * 0.11, 0, 0)), 1.1 if shops else 0.8)
				(cells[cell][1] as Array).append([mid * Transform3D(Basis.from_scale(Vector3(0.05, 0.05, 0.4 + arm)), Vector3(0, sg * size.y * 0.36, -size.x * 0.5 - 0.08 - arm * 0.5)), dark, Color.BLACK])
	for i: int in ads.size():
		var at: Transform3D = ads[i][1]
		if RoadsideStops.meets(_track, at, AABB(Vector3(-3, -1, -8), Vector3(6, 2, 16))):
			continue
		if not cells.has(ads[i][0]):
			cells[ads[i][0]] = [RoadSigns.Batch.new(), [], at.origin]
		(cells[ads[i][0]][0] as RoadSigns.Batch).add(WALL_ADS[i % WALL_ADS.size()], Transform3D(at.basis, at.origin - cells[ads[i][0]][2]), 0.0, Color(0.85, 0.83, 0.80), 0.30)
	var bar := RoadShape.new()
	bar.box(Vector3.ZERO, Vector3.ONE, Color.WHITE)
	var frame: ArrayMesh = bar.mesh(_prop_mat)
	for cell: int in cells:
		if (cells[cell][1] as Array).is_empty():
			_single((cells[cell][0] as RoadSigns.Batch).mesh(), Transform3D(Basis.IDENTITY, cells[cell][2]), 360.0, false)
			continue
		_single((cells[cell][0] as RoadSigns.Batch).mesh(), Transform3D(Basis.IDENTITY, cells[cell][2]), 360.0, false)
		var mi: MultiMeshInstance3D = _group(frame, cells[cell][1])
		mi.visibility_range_end = 200.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Two rows of plain houses behind the street, low like a real bazaar town; their windows close the view.
func _skyline() -> void:
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	box.material = RoadAssets.shader_material("road_building")
	var tones: Array[Color] = [Color(0.52, 0.36, 0.34), Color(0.36, 0.45, 0.40), Color(0.54, 0.46, 0.32), Color(0.34, 0.41, 0.47)]
	var groups: Dictionary[int, Array] = {}
	for layer: int in 2:
		for sg: float in [-1.0, 1.0]:
			var s: float = _track.min_s() + 30.0
			while s < _track.max_s() - 40.0:
				var w: float = _rng.randf_range(18.0, 34.0) * (1.0 + layer * 0.5)
				var dep: float = _rng.randf_range(16.0, 26.0) * (1.0 + layer * 0.4)
				var h: float = _rng.randf_range(12.0, 25.0) if layer == 0 else _rng.randf_range(20.0, 46.0)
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
