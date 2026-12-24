class_name Scenery
extends Node3D
## Everything beside the road. Repeated props become one MultiMesh per kind per chunk with a
## visibility range; solid ones are registered with the track so bikes can hit them.
## RoadAssets supplies real models first; the shapes built here are only stand-ins for missing files.

const CHUNK := 128.0
const FINE_CHUNK := 64.0        ## used for props with a short range, so they switch off smoothly
const FAR := 900.0
const TREE_LOD := 95.0          ## real trees nearer than this, baked cards beyond
const TREE_CHUNK := 32.0
const POST_EVERY := 15.0
const SOLID_REACH := 10.0       ## props further than this past the shoulder cannot be hit

## Original, fictional advertisers: headline, small print, background, ink.
const ADS: Array[Array] = [
	["MOXLEY'S AXLE BUTTER", "Slick where it counts.", Color(0.62, 0.20, 0.15), Color(0.93, 0.88, 0.76)],
	["DENTED MOON MOTEL", "Cold rooms. No questions.", Color(0.13, 0.19, 0.32), Color(0.93, 0.82, 0.50)],
	["LUNG DUST TYRES", "They let go eventually.", Color(0.85, 0.66, 0.20), Color(0.12, 0.11, 0.10)],
	["BRISKET & SON BAIL", "We open early for you.", Color(0.87, 0.85, 0.79), Color(0.48, 0.15, 0.13)],
	["STATIC HILL RADIO", "Mostly weather. Mostly wrong.", Color(0.13, 0.32, 0.31), Color(0.90, 0.90, 0.85)],
	["OLD GRUDGE COFFEE", "Still bitter.", Color(0.26, 0.17, 0.12), Color(0.92, 0.82, 0.64)],
	["NINE TOE BOOTS", "One toe less. Same price.", Color(0.70, 0.37, 0.18), Color(0.95, 0.92, 0.85)],
	["CALDER MUTUAL", "You will need us.", Color(0.85, 0.87, 0.88), Color(0.15, 0.23, 0.35)],
	["PUDDLE JUMP COLA", "Now with a lid.", Color(0.17, 0.42, 0.51), Color(0.95, 0.92, 0.80)],
	["HARLAN'S USED TEETH", "Ask about our gold plan.", Color(0.88, 0.81, 0.60), Color(0.30, 0.16, 0.24)],
]

const NO_SHADOW: Array[String] = ["grass", "dry_grass", "fern", "marker_post", "bollard", "mesa", "sea_stack",
		"sailboat", "crane", "chimney", "hydrant", "tank"]
const TREES: Array[String] = ["conifer", "broadleaf", "palm"]
const VARIED: Array[String] = ["conifer", "broadleaf", "scrub", "grass", "dry_grass", "juniper", "palm"]

var _track: RoadTrack = null
var _venue: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _edge: float = 8.0
var _prop_mat: ShaderMaterial = null
var _rock_mat: ShaderMaterial = null
var _leaf_mats: Dictionary[String, ShaderMaterial] = {}
var _meshes: Dictionary[String, Array] = {}
var _batches: Dictionary[String, Dictionary] = {}
var _last_key: String = ""
var _breakables: Dictionary[String, Array] = {} ## road position -> [[MultiMesh, index, foot], ...]
var _far: Dictionary[String, Mesh] = {}
var _font: Font = null


## Which side lamp number k stands on. The road and ground shaders use the same rule.
static func lamp_side(k: int) -> float:
	return 1.0 if posmod(k, 2) == 0 else -1.0


func populate(track: RoadTrack) -> void:
	_track = track
	_venue = track.venue
	_edge = track.half_width(0.0) + track.shoulder(0.0)
	_rng.seed = track.track_seed + 991
	_font = RoadAssets.font()
	_prop_mat = RoadAssets.shader_material("road_prop")
	_rock_mat = RoadAssets.shader_material("road_rock")
	_rock_mat.set_shader_parameter("strata", _venue["ground"]["strata"])
	RoadAssets.layer(_rock_mat, "rock", "rock_tex", "rock_mean", "rock_nrm")
	_rock_mat.set_shader_parameter("has_rock", 1.0)
	_rock_mat.set_shader_parameter("has_rock_n", 1.0)

	_gantry(RoadTrack.START_LINE_S, "THE MILE", false)
	_gantry(track.length, "FINISH", true)
	_marker_posts()
	_guardrails()
	_bend_signs()
	if _venue.has("poles"):
		_utility_poles()
	if _venue.has("lamps"):
		_lamps()
	if String(_venue["terrain"]) == "city":
		_city()
	_overheads()
	_billboards()
	for prop: Dictionary in _venue["props"]:
		_scatter(prop)
	_flush()


# ---------------------------------------------------------------- mesh building

## Collects triangles for two surfaces: painted solids and leaf cards.
class Shape:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var u2 := PackedVector2Array()
	var lv := PackedVector3Array()
	var ln := PackedVector3Array()
	var lc := PackedColorArray()
	var lu := PackedVector2Array()
	var lu2 := PackedVector2Array()

	## Counter-clockwise corners seen from outside.
	func tri(a: Vector3, b: Vector3, d: Vector3, col: Color, em: float = 0.0, metal: float = 0.0,
			na: Vector3 = Vector3.ZERO, nb: Vector3 = Vector3.ZERO, nd: Vector3 = Vector3.ZERO) -> void:
		var f: Vector3 = (b - a).cross(d - a).normalized()
		v.append_array(PackedVector3Array([a, d, b]))
		n.append_array(PackedVector3Array([na if na != Vector3.ZERO else f, nd if nd != Vector3.ZERO else f, nb if nb != Vector3.ZERO else f]))
		c.append_array(PackedColorArray([col, col, col]))
		var e := Vector2(em, metal)
		u2.append_array(PackedVector2Array([e, e, e]))

	func quad(a: Vector3, b: Vector3, d: Vector3, e: Vector3, col: Color, em: float = 0.0, metal: float = 0.0) -> void:
		tri(a, b, d, col, em, metal)
		tri(a, d, e, col, em, metal)

	func box(centre: Vector3, size: Vector3, col: Color, em: float = 0.0, metal: float = 0.0, b: Basis = Basis.IDENTITY) -> void:
		var h: Vector3 = size * 0.5
		var p: Array[Vector3] = []
		for i: int in 8:
			p.append(centre + b * Vector3(h.x if i & 1 else -h.x, h.y if i & 2 else -h.y, h.z if i & 4 else -h.z))
		quad(p[4], p[5], p[7], p[6], col, em, metal)
		quad(p[1], p[0], p[2], p[3], col, em, metal)
		quad(p[5], p[1], p[3], p[7], col, em, metal)
		quad(p[0], p[4], p[6], p[2], col, em, metal)
		quad(p[6], p[7], p[3], p[2], col, em, metal)
		quad(p[0], p[1], p[5], p[4], col, em, metal)

	## A straight square bar between two points.
	func beam(a: Vector3, b: Vector3, w: float, col: Color, metal: float = 0.0) -> void:
		var d: Vector3 = b - a
		if d.length() < 0.001:
			return
		var up: Vector3 = Vector3.UP if absf(d.normalized().y) < 0.95 else Vector3.RIGHT
		box((a + b) * 0.5, Vector3(w, w, d.length()), col, 0.0, metal, Basis.looking_at(d, up))

	func tube(a: Vector3, b: Vector3, r0: float, r1: float, sides: int, col: Color, metal: float = 0.0, em: float = 0.0, caps: bool = true) -> void:
		var d: Vector3 = (b - a).normalized()
		var s: Vector3 = d.cross(Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT).normalized()
		var t: Vector3 = d.cross(s)
		for i: int in sides:
			var a0: float = TAU * i / sides
			var a1: float = TAU * (i + 1) / sides
			var n0: Vector3 = s * cos(a0) + t * sin(a0)
			var n1: Vector3 = s * cos(a1) + t * sin(a1)
			tri(a + n0 * r0, a + n1 * r0, b + n1 * r1, col, em, metal, n0, n1, n1)
			tri(a + n0 * r0, b + n1 * r1, b + n0 * r1, col, em, metal, n0, n1, n0)
			if caps:
				tri(b, b + n0 * r1, b + n1 * r1, col, em, metal, d, d, d)
				tri(a, a + n1 * r0, a + n0 * r0, col, em, metal, -d, -d, -d)

	## Square lattice mast: four chords with zig-zag bracing. side is any axis across it.
	func truss(a: Vector3, b: Vector3, w: float, bays: int, bar: float, col: Color, side: Vector3) -> void:
		var d: Vector3 = (b - a).normalized()
		var t: Vector3 = d.cross(side).normalized()
		var off: Array[Vector3] = [side + t, side - t, -side - t, -side + t]
		for o: Vector3 in off:
			beam(a + o * w * 0.5, b + o * w * 0.5, bar, col, 0.6)
		for i: int in bays:
			var p0: Vector3 = a.lerp(b, float(i) / bays)
			var p1: Vector3 = a.lerp(b, float(i + 1) / bays)
			for k: int in 4:
				var o0: Vector3 = off[k] * w * 0.5
				var o1: Vector3 = off[(k + 1) % 4] * w * 0.5
				beam(p0 + o0, p1 + o1, bar * 0.55, col, 0.6)
				beam(p1 + o0, p1 + o1, bar * 0.55, col, 0.6)

	## Leaf card from a along dir, width across side. nrm is the shading normal, inner darkens the crown's core.
	func card(a: Vector3, dir: Vector3, side: Vector3, nrm: Vector3, col: Color, sway0: float, sway1: float, inner: float = 0.0, upright: bool = false) -> void:
		var ps: Array[Vector3] = [a - side * 0.5, a + side * 0.5, a + side * 0.5 + dir, a - side * 0.5 + dir]
		var uv: Array[Vector2] = [Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0)]
		if upright:
			uv = [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		for i: int in [0, 1, 2, 0, 2, 3]:
			lv.append(ps[i])
			ln.append(nrm)
			lc.append(col)
			lu.append(uv[i])
			lu2.append(Vector2(inner, sway0 if i < 2 else sway1))

	func mesh(solid: Material, leafy: Material) -> ArrayMesh:
		var m := ArrayMesh.new()
		if not v.is_empty():
			var a: Array = []
			a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX] = v
			a[Mesh.ARRAY_NORMAL] = n
			a[Mesh.ARRAY_COLOR] = c
			a[Mesh.ARRAY_TEX_UV2] = u2
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			m.surface_set_material(m.get_surface_count() - 1, solid)
		if not lv.is_empty():
			var a: Array = []
			a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX] = lv
			a[Mesh.ARRAY_NORMAL] = ln
			a[Mesh.ARRAY_COLOR] = lc
			a[Mesh.ARRAY_TEX_UV] = lu
			a[Mesh.ARRAY_TEX_UV2] = lu2
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			m.surface_set_material(m.get_surface_count() - 1, leafy)
		return m


func _leaf_mat(kind: String) -> ShaderMaterial:
	if not _leaf_mats.has(kind):
		var m: ShaderMaterial = RoadAssets.shader_material("road_foliage")
		m.set_shader_parameter("leaf_tex", RoadAssets.leaf(kind))
		_leaf_mats[kind] = m
	return _leaf_mats[kind]


## Boulder, stack or mesa from a displaced sphere, with LODs. profile(height 0..1) scales the radius.
func _rock_mesh(size: Vector3, sd: int, rough: float, rings: int, segs: int, profile: Callable, cubic: float) -> ArrayMesh:
	var nz := FastNoiseLite.new()
	nz.seed = sd
	nz.frequency = 0.9
	nz.fractal_octaves = 4
	var cell := FastNoiseLite.new()
	cell.seed = sd + 3
	cell.noise_type = FastNoiseLite.TYPE_CELLULAR
	cell.frequency = 0.8
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r: int in rings + 1:
		var ph: float = PI * r / rings
		for s: int in segs:
			var th: float = TAU * s / segs
			var d := Vector3(sin(ph) * cos(th), cos(ph), sin(ph) * sin(th))
			# push towards a box so faces read as broken stone, not pebbles
			var m: float = maxf(absf(d.x), maxf(absf(d.y), absf(d.z)))
			var p: Vector3 = d.lerp(d / m, cubic)
			p *= 1.0 + rough * (nz.get_noise_3dv(d * 1.6) * 0.9 + (cell.get_noise_3dv(d * 1.3) + 0.5) * 0.7)
			var f: float = profile.call(clampf(p.y * 0.5 + 0.5, 0.0, 1.0))
			st.set_color(Color.WHITE)
			st.add_vertex(Vector3(p.x * f * size.x, (p.y + 1.0) * size.y * 0.5, p.z * f * size.z))
	for r: int in rings:
		for s: int in segs:
			var a: int = r * segs + s
			var b: int = r * segs + (s + 1) % segs
			for i: int in [a, b, a + segs, b, b + segs, a + segs]:
				st.add_index(i)
	st.generate_normals()
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays(), [], {}, _rock_mat)
	im.generate_lods(25.0, 60.0, [])
	return im.get_mesh()


# ---------------------------------------------------------------- prop library

## One prop kind as a list of variants; each variant is [{mesh, xform}].
func _variants(kind: String) -> Array:
	if _meshes.has(kind):
		return _meshes[kind]
	var out: Array = RoadAssets.models(kind).duplicate()
	if out.is_empty():
		match kind:
			"rock":
				var sizes: Array[Vector3] = [Vector3(1.0, 1.15, 0.8), Vector3(0.75, 0.9, 1.0), Vector3(1.15, 0.7, 0.9), Vector3(0.7, 1.3, 0.75)]
				for i: int in 4:
					out.append(_one(_rock_mesh(sizes[i], 50 + i * 7, 0.42, 16, 22, func(_h: float) -> float: return 1.0, 0.55)))
			"mesa":
				for i: int in 2:
					out.append(_one(_rock_mesh(Vector3(58.0 + i * 26.0, 62.0 - i * 16.0, 44.0), 90 + i, 0.30, 30, 52,
							func(h: float) -> float: return lerpf(1.75, 0.92, smoothstep(0.0, 0.5, h)), 0.75)))
			"hoodoo":
				for i: int in 2:
					out.append(_one(_rock_mesh(Vector3(2.3, 13.0 + i * 5.0, 2.1), 120 + i, 0.34, 34, 20,
							func(h: float) -> float: return 1.25 - 0.75 * smoothstep(0.0, 0.62, h) + 0.45 * smoothstep(0.72, 0.84, h) + 0.13 * sin(h * 23.0), 0.4)))
			"sea_stack":
				for i: int in 2:
					out.append(_one(_rock_mesh(Vector3(13.0 + i * 7.0, 34.0 - i * 9.0, 11.0), 150 + i, 0.42, 26, 30,
							func(h: float) -> float: return lerpf(1.35, 0.72, h), 0.55)))
			_:
				for i: int in (3 if kind in VARIED else 1):
					out.append(_one(_procedural(kind, i)))
	_meshes[kind] = out
	return out


func _far_mesh(kind: String, vi: int) -> Mesh:
	if not kind in TREES:
		return null
	var key: String = "%s/%d" % [kind, vi]
	if not _far.has(key):
		var first: Dictionary = _variants(kind)[vi][0]
		_far[key] = RoadAssets.impostor(first["file"], first["size"]) if first.has("file") else null
	return _far[key]


func _one(m: Mesh) -> Array:
	return [{"mesh": m, "xform": Transform3D.IDENTITY}]


func _procedural(kind: String, variant: int) -> Mesh:
	var sh := Shape.new()
	var rg := RandomNumberGenerator.new()
	rg.seed = hash(kind) + variant * 101
	var leafy: Material = null
	match kind:
		"conifer":
			leafy = _leaf_mat("needle")
			_conifer(sh, rg, 14.0 + variant * 1.5)
		"broadleaf", "juniper":
			leafy = _leaf_mat("clump")
			_broadleaf(sh, rg, kind == "juniper", variant)
		"palm":
			leafy = _leaf_mat("frond")
			_palm(sh, rg, 9.5 + variant * 1.2)
		"scrub", "grass", "dry_grass", "fern":
			leafy = _leaf_mat({"scrub": "clump", "grass": "grass", "dry_grass": "dry_grass", "fern": "fern"}[kind])
			_ground_plant(sh, rg, kind)
		"cactus":
			var g := Color(0.35, 0.43, 0.26)
			sh.tube(Vector3(0, -0.2, 0), Vector3(0, 4.2, 0), 0.24, 0.21, 12, g)
			sh.tube(Vector3(0, 4.2, 0), Vector3(0, 4.5, 0), 0.21, 0.06, 12, g)
			for sg: float in [-1.0, 1.0]:
				var y0: float = 1.6 + rg.randf() * 0.8
				sh.tube(Vector3(0, y0, 0), Vector3(sg * 0.75, y0 + 0.15, 0), 0.14, 0.16, 10, g)
				sh.tube(Vector3(sg * 0.75, y0 + 0.05, 0), Vector3(sg * 0.78, y0 + 1.6, 0), 0.16, 0.14, 10, g)
				sh.tube(Vector3(sg * 0.78, y0 + 1.6, 0), Vector3(sg * 0.78, y0 + 1.78, 0), 0.14, 0.04, 10, g)
		"shack", "beach_house":
			_house(sh, kind == "beach_house")
		"chevron", "chevron_left":
			_chevron(sh, -1.0 if kind == "chevron_left" else 1.0)
		"windpump":
			_windpump(sh)
		_:
			_hardware(sh, kind)
	return sh.mesh(_prop_mat, leafy)


func _conifer(sh: Shape, rg: RandomNumberGenerator, hgt: float) -> void:
	sh.tube(Vector3(0, -0.4, 0), Vector3(0, hgt * 0.96, 0), 0.26, 0.03, 7, Color(0.33, 0.27, 0.22), 0.0, 0.0, false)
	var levels: int = 17
	for l: int in levels:
		var f: float = float(l) / (levels - 1)
		var y: float = lerpf(2.0, hgt * 0.97, f)
		var reach: float = lerpf(3.3, 0.55, pow(f, 0.85)) * rg.randf_range(0.8, 1.1)
		var arms: int = 7 if f < 0.75 else 5
		for a: int in arms:
			var an: float = TAU * (a + rg.randf_range(-0.3, 0.3)) / arms + l * 1.3
			var out := Vector3(cos(an), 0, sin(an))
			var droop: float = lerpf(-0.30, 0.45, f) + rg.randf_range(-0.12, 0.12)
			var dir: Vector3 = (out + Vector3(0, droop, 0)).normalized() * reach * rg.randf_range(0.8, 1.12)
			var side: Vector3 = (Vector3(-out.z, 0, out.x) + Vector3(0, rg.randf_range(-0.5, 0.5), 0)).normalized() * reach * 0.85
			sh.card(Vector3(0, y, 0), dir, side, (out * 0.75 + Vector3(0, 0.75, 0)).normalized(),
					Color.WHITE.darkened(rg.randf_range(0.0, 0.18)), 0.01, 0.03 + 0.05 * f, 0.25)
	sh.card(Vector3(0, hgt * 0.90, 0), Vector3(0, 1.6, 0), Vector3(0.8, 0, 0), Vector3.UP, Color.WHITE, 0.05, 0.08)


func _broadleaf(sh: Shape, rg: RandomNumberGenerator, small: bool, variant: int) -> void:
	var hgt: float = 2.9 if small else 9.0
	var crown := Vector3(1.25, 1.25, 1.25) if small else Vector3(3.4, 3.1, 3.4)
	var mid := Vector3(0, hgt - crown.y * 0.95, 0)
	var bark := Color(0.36, 0.31, 0.27)
	sh.tube(Vector3(0, -0.3, 0), Vector3(0.1, mid.y, 0), 0.10 if small else 0.26, 0.05 if small else 0.13, 7, bark, 0.0, 0.0, false)
	for b: int in 7:
		var an: float = TAU * b / 7.0 + rg.randf()
		var tip: Vector3 = Vector3(cos(an) * crown.x, rg.randf_range(-0.2, 0.9) * crown.y, sin(an) * crown.z) * 0.72
		sh.tube(Vector3(0.05, mid.y * rg.randf_range(0.55, 0.95), 0), mid + tip, 0.04 if small else 0.10, 0.02, 5, bark, 0.0, 0.0, false)
	for i: int in (46 if small else 120):
		var d: Vector3 = Vector3(rg.randfn(), rg.randfn(), rg.randfn()).normalized()
		d.y = maxf(d.y, -0.62)
		var rr: float = pow(rg.randf(), 0.45)
		var p: Vector3 = mid + d * crown * rr * (0.85 + 0.25 * sin(d.x * 5.0 + variant) * cos(d.z * 4.0))
		var up: Vector3 = Vector3(rg.randfn(), rg.randfn(), rg.randfn()).normalized()
		var sd: Vector3 = up.cross(d).normalized()
		var sz: float = (0.95 if small else 2.3) * rg.randf_range(0.8, 1.2)
		var dir: Vector3 = sd.cross((d + up * 0.6).normalized()).normalized() * sz
		sh.card(p - dir * 0.5, dir, sd * sz, (d + Vector3(0, 0.35, 0)).normalized(), Color.WHITE.darkened(rg.randf_range(0.0, 0.2)), 0.05, 0.08, 1.0 - rr)


func _palm(sh: Shape, rg: RandomNumberGenerator, hgt: float) -> void:
	var lean := Vector3(rg.randf_range(-1.1, 1.1), 0, rg.randf_range(-1.1, 1.1))
	var prev := Vector3(0, -0.3, 0)
	for i: int in range(1, 11):
		var f: float = i / 10.0
		var p: Vector3 = Vector3(0, hgt * f, 0) + lean * f * f
		sh.tube(prev, p, lerpf(0.25, 0.14, f - 0.1) + (0.07 if i == 1 else 0.0), lerpf(0.25, 0.14, f), 9, Color(0.50, 0.45, 0.39), 0.0, 0.0, false)
		prev = p
	for a: int in 26:
		var an: float = a * 2.39996
		var out := Vector3(cos(an), 0, sin(an))
		var q: Vector3 = prev
		var d: Vector3 = (out + Vector3(0, lerpf(1.1, -0.75, a / 25.0), 0)).normalized()
		var side := Vector3(-out.z, 0, out.x)
		var ln: float = 3.1 * rg.randf_range(0.85, 1.1)
		# three bent segments per frond share one texture strip
		for k: int in 3:
			var nr: Vector3 = side.cross(d).normalized()
			if nr.y < 0.0:
				nr = -nr
			var from: int = sh.lu.size()
			sh.card(q, d * ln / 3.0, side * 1.15, (nr + out * 0.3).normalized(), Color.WHITE if a < 20 else Color(1.0, 0.88, 0.66),
					0.05 + 0.10 * k, 0.15 + 0.10 * k, 0.1)
			for j: int in range(from, sh.lu.size()):
				sh.lu[j] = Vector2((sh.lu[j].x + k) / 3.0, sh.lu[j].y)
			q += d * ln / 3.0
			d = (d + Vector3(0, -0.42, 0)).normalized()


## Low plants. One grass instance covers a patch about 2.6 m across, which keeps instance counts sane.
func _ground_plant(sh: Shape, rg: RandomNumberGenerator, kind: String) -> void:
	match kind:
		"scrub":
			for i: int in 15:
				var an: float = rg.randf() * TAU
				var out := Vector3(cos(an), 0, sin(an))
				var up: Vector3 = (out * rg.randf_range(0.1, 1.0) + Vector3(0, 1, 0)).normalized()
				var side: Vector3 = Vector3(-out.z, rg.randf_range(-0.3, 0.3), out.x).normalized()
				sh.card(out * rg.randf_range(0.0, 0.35) + Vector3(0, -0.12, 0), up * rg.randf_range(0.6, 1.0), side * 0.85, (out * 0.6 + Vector3.UP).normalized(),
						Color.WHITE.darkened(rg.randf_range(0.0, 0.25)), 0.0, 0.05, 0.35)
		"grass", "dry_grass":
			var dry: bool = kind == "dry_grass"
			for i: int in (6 if dry else 16):
				var p: Vector3 = Vector3(rg.randf_range(-1.3, 1.3), 0, rg.randf_range(-1.3, 1.3)) * (0.7 if dry else 1.0) + Vector3(0, -0.04, 0)
				var tall: float = rg.randf_range(0.38, 0.62)
				var a0: float = rg.randf() * PI
				var tone: Color = Color.WHITE.darkened(rg.randf_range(0.0, 0.22))
				for k: int in 2:
					var side: Vector3 = Vector3(cos(a0 + k * 1.5), 0, sin(a0 + k * 1.5)) * tall * 1.5
					sh.card(p, Vector3(rg.randf_range(-0.06, 0.06), tall, rg.randf_range(-0.06, 0.06)), side, Vector3.UP, tone, 0.0, 0.07, 0.0, true)
		"fern":
			for i: int in 11:
				var an: float = i * 2.39996
				var out := Vector3(cos(an), 0, sin(an))
				sh.card(Vector3(0, 0.02, 0), (out + Vector3(0, rg.randf_range(0.5, 1.4), 0)).normalized() * rg.randf_range(0.75, 1.05), Vector3(-out.z, 0, out.x) * 0.55,
						(Vector3.UP + out * 0.2).normalized(), Color.WHITE.darkened(rg.randf_range(0.0, 0.2)), 0.0, 0.05, 0.1)


func _house(sh: Shape, tall: bool) -> void:
	var wall := Color.WHITE
	var w: float = 10.0 if tall else 7.5
	var d: float = 8.0 if tall else 5.5
	var h: float = 5.6 if tall else 2.8
	var rh: float = 1.6
	var rf := Color(0.40, 0.35, 0.32)
	sh.box(Vector3(0, h * 0.5 - 0.5, 0), Vector3(w, h + 1.0, d), wall)
	for i: int in int(w / 0.32):
		sh.box(Vector3(-w * 0.5 + 0.16 + i * 0.32, h * 0.5, d * 0.5 + 0.012), Vector3(0.025, h, 0.02), wall.darkened(0.35))
	for sg: float in [-1.0, 1.0]:
		var e := Vector3(0, h - 0.1, sg * (d * 0.5 + 0.5))
		var t := Vector3(0, h + rh, 0)
		sh.box((e + t) * 0.5, Vector3(w + 0.8, 0.12, e.distance_to(t)), rf, 0.0, 0.2, Basis.looking_at(t - e, Vector3.UP))
		var x: float = sg * w * 0.5
		sh.tri(Vector3(x, h, sg * d * 0.5), Vector3(x, h, -sg * d * 0.5), Vector3(x, h + rh, 0), wall)
	for fl: int in (2 if tall else 1):
		for i: int in 3:
			var x: float = (i - 1) * w * 0.3
			if i == 1 and fl == 0:
				sh.box(Vector3(x, 1.05, d * 0.5 + 0.03), Vector3(1.0, 2.1, 0.08), Color(0.34, 0.27, 0.22))
				continue
			sh.box(Vector3(x, 1.6 + fl * 2.7, d * 0.5 + 0.02), Vector3(1.35, 1.25, 0.08), Color(0.80, 0.78, 0.74))
			sh.box(Vector3(x, 1.6 + fl * 2.7, d * 0.5 + 0.05), Vector3(1.15, 1.05, 0.06), Color(0.10, 0.12, 0.14), 0.0, 0.7)
	sh.box(Vector3(0, 2.45, d * 0.5 + 0.9), Vector3(w * 0.9, 0.08, 1.8), rf)
	for i: int in 3:
		sh.box(Vector3((i - 1) * w * 0.42, 1.0, d * 0.5 + 1.7), Vector3(0.12, 2.8, 0.12), wall.darkened(0.2))


## Bend marker pointing towards +X, or -X when flip is -1.
func _chevron(sh: Shape, flip: float) -> void:
	sh.box(Vector3(0, 0.75, -0.05), Vector3(0.07, 1.6, 0.07), Color(0.50, 0.50, 0.49), 0.0, 0.6)
	sh.box(Vector3(0, 1.35, 0), Vector3(0.75, 0.75, 0.03), Color(0.09, 0.09, 0.09))
	for sg: float in [1.0, -1.0]:
		var q: Array[Vector3] = [Vector3(0.05, 1.35, 0.02), Vector3(0.29, 1.35, 0.02), Vector3(0.02, 1.35 + sg * 0.33, 0.02), Vector3(-0.22, 1.35 + sg * 0.33, 0.02)]
		for j: int in 4:
			q[j].x *= flip
		if sg * flip < 0.0:
			q.reverse()
		sh.quad(q[0], q[1], q[2], q[3], Color(0.88, 0.67, 0.16), 0.15)


func _windpump(sh: Shape) -> void:
	var steel := Color(0.52, 0.51, 0.49)
	for i: int in 4:
		var a: float = TAU * i / 4.0 + PI / 4.0
		var b: float = TAU * (i + 1) / 4.0 + PI / 4.0
		var f0: Vector3 = Vector3(cos(a), 0, sin(a)) * 1.5
		var g0: Vector3 = Vector3(cos(b), 0, sin(b)) * 1.5
		sh.beam(f0 - Vector3(0, 0.4, 0), f0 * 0.12 + Vector3(0, 9.5, 0), 0.07, steel, 0.6)
		for k: int in 5:
			var t0: float = k / 5.0
			var t1: float = (k + 1) / 5.0
			var q: Vector3 = g0 * lerpf(1.0, 0.12, t1) + Vector3(0, 9.5 * t1, 0)
			sh.beam(f0 * lerpf(1.0, 0.12, t0) + Vector3(0, 9.5 * t0, 0), q, 0.035, steel, 0.6)
			sh.beam(f0 * lerpf(1.0, 0.12, t1) + Vector3(0, 9.5 * t1, 0), q, 0.035, steel, 0.6)
	for i: int in 18:
		var a: float = TAU * i / 18.0
		var r := Vector3(cos(a), sin(a), 0)
		var t: Vector3 = Vector3(-sin(a), cos(a), 0.45) * 0.17
		var o := Vector3(0, 9.8, 0.4)
		for fl: float in [1.0, -1.0]:
			sh.quad(o + r * 0.45 - t * fl, o + r * 1.55 - t * fl * 1.4, o + r * 1.55 + t * fl * 1.4, o + r * 0.45 + t * fl, steel, 0.0, 0.5)
	sh.box(Vector3(0, 9.8, -1.3), Vector3(0.03, 0.8, 1.3), Color(0.50, 0.24, 0.19))


func _hardware(sh: Shape, kind: String) -> void:
	var steel := Color(0.26, 0.27, 0.28)
	match kind:
		"drums":
			var cols: Array[Color] = [Color(0.45, 0.27, 0.19), Color(0.30, 0.36, 0.41), Color(0.50, 0.35, 0.22)]
			for i: int in 5:
				var p := Vector3((i % 3) * 0.66 - 0.6, 0, floorf(i / 3.0) * 0.64)
				sh.tube(p, p + Vector3(0, 0.88, 0), 0.29, 0.29, 16, cols[i % 3], 0.4)
				for y: float in [0.02, 0.30, 0.58, 0.86]:
					sh.tube(p + Vector3(0, y - 0.015, 0), p + Vector3(0, y + 0.015, 0), 0.305, 0.305, 16, cols[i % 3].darkened(0.15), 0.4)
		"logpile":
			for row: int in 3:
				for i: int in 4 - row:
					var p := Vector3((i - (3 - row) * 0.5) * 0.62, 0.3 + row * 0.53, 0)
					sh.tube(p + Vector3(0, 0, -2.4), p + Vector3(0, 0, 2.4), 0.30, 0.27, 11, Color(0.36, 0.28, 0.22))
					sh.tube(p + Vector3(0, 0, 2.38), p + Vector3(0, 0, 2.42), 0.24, 0.24, 11, Color(0.66, 0.54, 0.40))
		"sailboat":
			sh.box(Vector3(0, 0.4, 0), Vector3(2.2, 1.0, 7.0), Color(0.86, 0.85, 0.83))
			sh.tube(Vector3(0, 0.8, -0.4), Vector3(0, 10.0, -0.4), 0.07, 0.05, 6, Color(0.7, 0.7, 0.7))
			var a := Vector3(0, 1.7, -0.3)
			var b := Vector3(0.5, 1.7, 3.4)
			var t := Vector3(0, 9.6, -0.3)
			sh.tri(a, b, t, Color(0.90, 0.88, 0.84))
			sh.tri(b, a, t, Color(0.90, 0.88, 0.84))
		"beacon":
			sh.tube(Vector3(0, -4, 0), Vector3(0, 20, 0), 2.9, 1.9, 24, Color(0.86, 0.85, 0.82))
			sh.tube(Vector3(0, 8, 0), Vector3(0, 12, 0), 2.46, 2.29, 24, Color(0.42, 0.21, 0.18))
			sh.tube(Vector3(0, 20, 0), Vector3(0, 20.3, 0), 2.7, 2.7, 24, Color(0.25, 0.25, 0.26))
			sh.tube(Vector3(0, 20.3, 0), Vector3(0, 22.6, 0), 1.3, 1.3, 12, Color(1.0, 0.86, 0.60), 0.0, 5.0)
			sh.tube(Vector3(0, 22.6, 0), Vector3(0, 24.0, 0), 1.7, 0.1, 16, Color(0.42, 0.21, 0.18))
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
		"tank":
			sh.tube(Vector3(0, -0.5, 0), Vector3(0, 13, 0), 8.0, 8.0, 32, Color(0.50, 0.51, 0.50), 0.25)
			sh.tube(Vector3(0, 13, 0), Vector3(0, 14.6, 0), 8.0, 0.4, 32, Color(0.46, 0.47, 0.46), 0.25)
			for y: float in [3.2, 6.5, 9.8, 12.9]:
				sh.tube(Vector3(0, y, 0), Vector3(0, y + 0.14, 0), 8.12, 8.12, 32, Color(0.36, 0.37, 0.37), 0.25)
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
		"marker_post":
			sh.box(Vector3(0, 0.46, 0), Vector3(0.11, 0.96, 0.05), Color(0.82, 0.81, 0.79))
			sh.box(Vector3(0, 0.82, 0), Vector3(0.114, 0.10, 0.054), Color(0.12, 0.12, 0.12))
			sh.box(Vector3(0, 0.70, 0.027), Vector3(0.07, 0.09, 0.01), Color(0.92, 0.46, 0.16), 0.5)
		"bollard":
			sh.tube(Vector3.ZERO, Vector3(0, 0.95, 0), 0.055, 0.05, 10, Color(0.23, 0.24, 0.26), 0.3)
			sh.tube(Vector3(0, 0.74, 0), Vector3(0, 0.84, 0), 0.058, 0.058, 10, Color(0.95, 0.78, 0.45), 0.0, 0.8)
		"rail_post":
			sh.box(Vector3(0, 0.10, 0), Vector3(0.12, 1.3, 0.16), Color(0.55, 0.55, 0.54), 0.0, 0.6)
		"utility_pole":
			var wood := Color(0.36, 0.30, 0.25)
			sh.tube(Vector3(0, -0.5, 0), Vector3(0, 9.4, 0), 0.17, 0.11, 9, wood)
			sh.box(Vector3(0, 8.7, 0), Vector3(2.3, 0.12, 0.10), wood)
			for sg: float in [-1.0, 1.0]:
				sh.beam(Vector3(sg * 0.7, 8.65, 0.06), Vector3(0, 8.0, 0.06), 0.05, Color(0.4, 0.4, 0.4), 0.5)
			for x: float in [-1.05, -0.4, 0.4, 1.05]:
				sh.tube(Vector3(x, 8.76, 0), Vector3(x, 8.95, 0), 0.05, 0.035, 8, Color(0.36, 0.42, 0.40))
			sh.tube(Vector3(0.36, 7.0, 0), Vector3(0.36, 7.8, 0), 0.19, 0.19, 12, Color(0.46, 0.47, 0.47), 0.3)
		"lamp":
			sh.tube(Vector3(0, -0.1, 0), Vector3(0, 0.5, 0), 0.14, 0.12, 12, steel, 0.5)
			sh.tube(Vector3(0, 0.4, 0), Vector3(0, 7.6, 0), 0.095, 0.06, 10, steel, 0.5)
			sh.tube(Vector3(0, 7.6, 0), Vector3(-0.9, 8.15, 0), 0.055, 0.05, 8, steel, 0.5)
			sh.tube(Vector3(-0.9, 8.15, 0), Vector3(-2.0, 8.2, 0), 0.05, 0.05, 8, steel, 0.5)
			sh.box(Vector3(-2.2, 8.18, 0), Vector3(0.85, 0.13, 0.30), steel, 0.0, 0.5)
			sh.box(Vector3(-2.25, 8.10, 0), Vector3(0.62, 0.04, 0.22), Color(1.0, 0.83, 0.62), 9.0)
		"signal":
			sh.tube(Vector3(0, -0.1, 0), Vector3(0, 6.0, 0), 0.11, 0.08, 10, steel, 0.4)
			sh.tube(Vector3(0, 5.8, 0), Vector3(-4.2, 6.1, 0), 0.06, 0.05, 8, steel, 0.4)
			for x: float in [-4.0, -0.35]:
				var y: float = 5.9 if x < -1.0 else 3.4
				sh.box(Vector3(x, y, 0), Vector3(0.36, 1.05, 0.28), Color(0.10, 0.10, 0.10))
				sh.box(Vector3(x, y - 0.33, 0.15), Vector3(0.2, 0.2, 0.02), Color(0.15, 1.0, 0.55), 4.0)
				sh.box(Vector3(x, y, 0.15), Vector3(0.2, 0.2, 0.02), Color(0.20, 0.13, 0.04))
				sh.box(Vector3(x, y + 0.33, 0.15), Vector3(0.2, 0.2, 0.02), Color(0.20, 0.05, 0.04))
		_:
			push_warning("Scenery: no mesh for prop '%s'" % kind)
			sh.box(Vector3(0, 0.5, 0), Vector3.ONE, Color(0.5, 0.5, 0.5))


# ---------------------------------------------------------------- batching

## Queues one instance. Batches become MultiMeshes in _flush().
func _put(kind: String, s: float, xf: Transform3D, tint: Color = Color.WHITE, reach: float = FAR) -> void:
	var size: float = FINE_CHUNK if reach < 260.0 else CHUNK
	if kind in TREES:
		size = TREE_CHUNK
	var key: String = "%s|%d|%d" % [kind, int(floorf(s / size)), int(reach)]
	if not _batches.has(key):
		var fresh_xf: Array[Transform3D] = []
		var fresh_col: Array[Color] = []
		_batches[key] = {"kind": kind, "reach": reach, "xf": fresh_xf, "col": fresh_col, "tags": {}}
	(_batches[key]["xf"] as Array).append(xf)
	(_batches[key]["col"] as Array).append(tint)
	_last_key = key


## Marks the instance queued last as breakable, so knock_down() can find it.
func _tag_last(s: float, x: float) -> void:
	_batches[_last_key]["tags"][(_batches[_last_key]["xf"] as Array).size() - 1] = _tag(s, x)


func _tag(s: float, x: float) -> String:
	return "%.2f/%.2f" % [s, x]


## Lays the breakable prop at road position (s, x) flat, away from oncoming riders. True if there was one.
func knock_down(s: float, x: float) -> bool:
	var tag: String = _tag(s, x)
	if not _breakables.has(tag):
		return false
	var t: Transform3D = _track.sample(s)
	var yaw: float = fposmod(x * 7.3 + s, 1.2) - 0.6 # each falls its own way
	var over := Basis(t.basis.x.rotated(t.basis.y, yaw).normalized(), -1.5)
	for e: Array in _breakables[tag]:
		var mm: MultiMesh = e[0]
		var i: int = e[1]
		var pivot: Vector3 = e[2]
		var now: Transform3D = mm.get_instance_transform(i)
		mm.set_instance_transform(i, Transform3D(over * now.basis, pivot + over * (now.origin - pivot) + t.basis.y * 0.07))
	_breakables.erase(tag)
	return true



func _flush() -> void:
	for key: String in _batches:
		var b: Dictionary = _batches[key]
		var xfs: Array[Transform3D] = b["xf"]
		var cols: Array[Color] = b["col"]
		var variants: Array = _variants(b["kind"])
		var nv: int = variants.size()
		for vi: int in nv:
			var ids := PackedInt32Array()
			var origin := Vector3.ZERO
			for i: int in range(vi, xfs.size(), nv):
				ids.append(i)
				origin += xfs[i].origin
			if ids.is_empty():
				continue
			origin /= ids.size()
			var far: Mesh = _far_mesh(b["kind"], vi)
			for part: Dictionary in variants[vi]:
				var near: MultiMeshInstance3D = _multimesh(part["mesh"], part["xform"], ids, xfs, cols, origin, float(b["reach"]) if far == null else TREE_LOD, b["kind"])
				for i: int in b["tags"]:
					if ids.has(i):
						_breakables.get_or_add(b["tags"][i], []).append([near.multimesh, ids.find(i), xfs[i].origin - origin])
			if far != null:
				var mi: MultiMeshInstance3D = _multimesh(far, Transform3D.IDENTITY, ids, xfs, cols, origin, float(b["reach"]), b["kind"])
				mi.visibility_range_begin = TREE_LOD
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_batches.clear()


func _multimesh(mesh: Mesh, local: Transform3D, ids: PackedInt32Array, xfs: Array[Transform3D],
		cols: Array[Color], origin: Vector3, reach: float, kind: String) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = ids.size()
	for j: int in ids.size():
		var xf: Transform3D = xfs[ids[j]]
		xf.origin -= origin
		mm.set_instance_transform(j, xf * local)
		mm.set_instance_color(j, cols[ids[j]])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.position = origin
	mi.visibility_range_end = reach
	mi.visibility_range_end_margin = 12.0
	if kind in NO_SHADOW:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _single(mesh: Mesh, xf: Transform3D, reach: float = FAR, shadow: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.transform = xf
	mi.visibility_range_end = reach
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


## Upright transform at road position (s, x); yaw 0 faces oncoming riders (+Z back down the road).
func _stand(s: float, x: float, yaw: float = 0.0) -> Transform3D:
	var back: Vector3 = _track.sample(s).basis.z
	return Transform3D(Basis(Vector3.UP, atan2(back.x, back.z) + yaw), _track.ground_point(s, x))


func _near_crossing(s: float, r: float) -> bool:
	for c: float in _track.crossings:
		if absf(c - s) < r:
			return true
	return false


# ---------------------------------------------------------------- scattered props

func _scatter(p: Dictionary) -> void:
	var kind: String = p["kind"]
	var d: Array = p["d"]
	var sc: Array = p["scale"]
	var tint: Array = p.get("tint", [Color.WHITE, Color.WHITE])
	var reach: float = float(p.get("range", FAR))
	var cluster: int = int(p.get("cluster", 1))
	var max_slope: float = float(p.get("max_slope", 0.9))
	var sink: float = float(p.get("sink", 0.0))
	var radius: float = float(p.get("radius", 0.0))
	var side: int = int(p.get("side", 0))
	var afloat: bool = bool(p.get("afloat", false))
	var low: bool = kind in ["grass", "dry_grass", "fern", "scrub", "rock", "drums", "logpile"]
	var hug_road: bool = kind in ["grass", "dry_grass", "fern", "scrub"]
	var faces_road: bool = kind in ["shack", "beach_house", "crate_stack", "hydrant"]
	var s0: float = _track.min_s() + 20.0
	var s1: float = _track.max_s() - 20.0
	var n: int = int((s1 - s0) * float(p["per_km"]) / 1000.0)
	var i: int = 0
	while i < n:
		var cs: float = _rng.randf_range(s0, s1)
		var cd: float = lerpf(float(d[0]), float(d[1]), pow(_rng.randf(), 1.7 if hug_road else 1.0))
		var sg: float = float(side) if side != 0 else (1.0 if _rng.randf() < 0.5 else -1.0)
		var members: int = _rng.randi_range(1, cluster) if cluster > 1 else 1
		for m: int in members:
			i += 1
			var s: float = cs
			var dd: float = cd
			if m > 0:
				s += _rng.randfn(0.0, 1.5)
				dd = maxf(float(d[0]), dd + _rng.randfn(0.0, 1.5))
			if _near_crossing(s, 12.0) and dd < 60.0:
				continue
			if dd < 0.7 and _track.has_guardrail(s, int(sg)):
				continue
			var x: float = sg * (_edge + dd)
			var gp: Vector3 = _track.ground_point(s, x)
			var up := Vector3.UP
			if afloat:
				gp.y = float(_venue.get("sea_level", 0.0))
			elif kind != "sea_stack":
				if _venue.has("sea_level") and gp.y < float(_venue["sea_level"]) + (1.2 if kind == "rock" else 3.0):
					continue
				up = (_track.ground_point(s, x + sg * 1.5) - gp).cross(_track.ground_point(s + 2.0, x) - gp).normalized()
				if up.y < 0.0:
					up = -up
				if 1.0 - up.y > max_slope * 0.5:
					continue
			var k: float = lerpf(float(sc[0]), float(sc[1]), pow(_rng.randf(), 1.5 if kind == "rock" else 1.0))
			var b := Basis(Vector3.UP, _rng.randf() * TAU)
			if faces_road:
				b = _stand(s, x, -sg * PI * 0.5 + _rng.randf_range(-0.2, 0.2)).basis
			b = b * Basis.from_scale(Vector3(k, k * _rng.randf_range(0.88, 1.12), k))
			if low:
				b = Basis(Quaternion(Vector3.UP, up)) * b
			gp.y -= sink * k
			_put(kind, s, Transform3D(b, gp), (tint[0] as Color).lerp(tint[1] as Color, _rng.randf()), reach)
			# stones a wheel can roll over are not obstacles
			if radius > 0.0 and dd - radius * k < SOLID_REACH and (kind != "rock" or k > 0.45):
				_track.add_obstacle(s, x, radius * k, kind, bool(p.get("breakable", false)))
				if bool(p.get("breakable", false)):
					_tag_last(s, x)


# ---------------------------------------------------------------- road furniture

func _marker_posts() -> void:
	var kind: String = "bollard" if String(_venue["terrain"]) == "city" else "marker_post"
	var s: float = -300.0
	while s < _track.length + 600.0:
		for sg: float in [-1.0, 1.0]:
			if _near_crossing(s, 11.0) or _track.has_guardrail(s, int(sg)):
				continue
			var x: float = sg * (_edge + 0.3)
			_put(kind, s, _stand(s, x, _rng.randf_range(-0.08, 0.08)), Color.WHITE, 420.0)
			_track.add_obstacle(s, x, 0.08, kind, true)
			_tag_last(s, x)
		s += POST_EVERY


func _guardrails() -> void:
	if not bool(_venue.get("guardrail", false)):
		return
	var steel := Color(0.60, 0.60, 0.59)
	# folded steel section: offset towards the road, height
	var prof: Array[Vector2] = [Vector2(0.0, 0.47), Vector2(0.07, 0.52), Vector2(0.07, 0.58), Vector2(0.01, 0.625), Vector2(0.07, 0.67), Vector2(0.07, 0.73), Vector2(0.0, 0.78)]
	for sg: float in [-1.0, 1.0]:
		var x: float = sg * (_edge + 0.42)
		var s: float = _track.min_s() + 8.0
		while s < _track.max_s() - 8.0:
			var sh := Shape.new()
			var stop: float = minf(s + CHUNK, _track.max_s() - 8.0)
			var origin: Vector3 = _track.sample((s + stop) * 0.5).origin
			while s < stop:
				if _track.has_guardrail(s, int(sg)) and _track.has_guardrail(s + 4.0, int(sg)):
					var t0: Transform3D = _track.sample(s)
					var t1: Transform3D = _track.sample(s + 4.0)
					for i: int in prof.size() - 1:
						var a: Vector3 = t0 * Vector3(x - sg * prof[i].x, prof[i].y, 0) - origin
						var b: Vector3 = t1 * Vector3(x - sg * prof[i].x, prof[i].y, 0) - origin
						var c: Vector3 = t1 * Vector3(x - sg * prof[i + 1].x, prof[i + 1].y, 0) - origin
						var e: Vector3 = t0 * Vector3(x - sg * prof[i + 1].x, prof[i + 1].y, 0) - origin
						sh.quad(a, b, c, e, steel, 0.0, 0.75)
						sh.quad(a, e, c, b, steel, 0.0, 0.75)
					_put("rail_post", s, Transform3D(t0.basis, t0 * Vector3(sg * (_edge + 0.52), 0, 0)), Color.WHITE, 350.0)
				s += 4.0
			if not sh.v.is_empty():
				_single(sh.mesh(_prop_mat, null), Transform3D(Basis.IDENTITY, origin), 700.0)


func _bend_signs() -> void:
	var s: float = 100.0
	while s < _track.length + 300.0:
		var k: float = _track.curvature(s)
		if absf(k) > 1.0 / 190.0 and not _near_crossing(s, 14.0):
			var sg: float = -signf(k)
			var x: float = sg * (_edge + 1.1)
			_put("chevron" if k > 0.0 else "chevron_left", s, _stand(s, x, sg * -0.35), Color.WHITE, 420.0)
			_track.add_obstacle(s, x, 0.1, "chevron", true)
			_tag_last(s, x)
			s += 16.0
		else:
			s += 4.0


func _utility_poles() -> void:
	var p: Dictionary = _venue["poles"]
	var x: float = float(p["side"]) * (_edge + float(p["d"]))
	var s: float = _track.min_s() + 20.0
	var last := Transform3D.IDENTITY
	var have: bool = false
	var wire_mat := StandardMaterial3D.new()
	wire_mat.albedo_color = Color(0.05, 0.05, 0.05)
	wire_mat.roughness = 0.6
	wire_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	while s < _track.max_s() - 20.0:
		var xf: Transform3D = _stand(s, x)
		_put("utility_pole", s, xf)
		_track.add_obstacle(s, x, 0.2, "utility_pole", false)
		if have:
			var im := SurfaceTool.new()
			im.begin(Mesh.PRIMITIVE_TRIANGLES)
			var origin: Vector3 = last.origin
			for wx: float in [-1.05, -0.4, 0.4, 1.05]:
				var a: Vector3 = last * Vector3(wx, 8.95, 0) - origin
				var b: Vector3 = xf * Vector3(wx, 8.95, 0) - origin
				var prev: Vector3 = a
				for i: int in range(1, 9):
					var f: float = i / 8.0
					var q: Vector3 = a.lerp(b, f) - Vector3(0, 3.6 * f * (1.0 - f), 0)
					for o: Vector3 in [Vector3(0, 0.013, 0), (b - a).cross(Vector3.UP).normalized() * 0.013]:
						for pt: Vector3 in [prev - o, prev + o, q + o, prev - o, q + o, q - o]:
							im.set_normal(Vector3.UP)
							im.add_vertex(pt)
					prev = q
			im.set_material(wire_mat)
			_single(im.commit(), Transform3D(Basis.IDENTITY, origin), 260.0, false)
		last = xf
		have = true
		s += float(p["every"])


func _lamps() -> void:
	var every: float = float(_venue["lamps"]["every"])
	var k: int = int(ceilf((_track.min_s() + 5.0) / every))
	while k * every < _track.max_s() - 5.0:
		var s: float = k * every
		var sg: float = lamp_side(k)
		var x: float = sg * (_edge + 0.25)
		_put("lamp", s, _stand(s, x, 0.0 if sg > 0.0 else PI), Color.WHITE, 1100.0)
		_track.add_obstacle(s, x, 0.14, "lamp", false)
		k += 1


func _label(parent: Node3D, text: String, pos: Vector3, height: float, max_w: float, ink: Color, reach: float) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = _font
	l.font_size = 128
	l.outline_size = 0
	var w: float = _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 128).x
	l.pixel_size = minf(height / 128.0, max_w / maxf(w, 1.0))
	l.modulate = ink
	l.shaded = not bool(_venue["night"])
	l.double_sided = false
	l.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	l.position = pos
	l.visibility_range_end = reach
	l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(l)


## Lattice gantry over the road with a sign board. Legs are solid.
func _gantry(s: float, text: String, finish: bool) -> void:
	var sh := Shape.new()
	var steel := Color(0.42, 0.43, 0.44)
	var half: float = _edge + 1.3
	for sg: float in [-1.0, 1.0]:
		sh.truss(Vector3(sg * half, -0.6, 0), Vector3(sg * half, 7.4, 0), 0.6, 8, 0.07, steel, Vector3.RIGHT)
		sh.box(Vector3(sg * half, -0.1, 0), Vector3(1.3, 0.6, 1.3), Color(0.50, 0.49, 0.47))
		_track.add_obstacle(s, sg * half, 0.6, "gantry", false)
	sh.truss(Vector3(-half, 7.0, 0), Vector3(half, 7.0, 0), 0.7, 20, 0.07, steel, Vector3.UP)
	var bw: float = 9.6
	var lit: float = 0.4 if bool(_venue["night"]) else 0.0
	sh.box(Vector3(0, 6.9, 0.48), Vector3(bw, 1.9, 0.08), Color(0.13, 0.13, 0.14), lit)
	if finish:
		for r: int in 2:
			for i: int in 24:
				if (i + r) % 2 == 0:
					for y: float in [7.65, 6.05]:
						sh.box(Vector3(-bw * 0.5 + (i + 0.5) * bw / 24.0, y + r * 0.2 - 0.1, 0.53), Vector3(bw / 24.0, 0.2, 0.02), Color(0.86, 0.85, 0.82), lit)
	else:
		for y: float in [7.70, 6.10]:
			sh.box(Vector3(0, y, 0.53), Vector3(bw, 0.10, 0.02), Color(0.72, 0.44, 0.20), lit)
	var mi: MeshInstance3D = _single(sh.mesh(_prop_mat, null), _track.sample(s), 1200.0)
	_label(mi, text, Vector3(0, 6.88, 0.56), 1.05, bw - 1.0, Color(0.90, 0.88, 0.82), 700.0)


# ---------------------------------------------------------------- structures over the road

func _overheads() -> void:
	var s: float = 420.0
	var i: int = 0
	while s < _track.length - 200.0:
		var tries: int = 0
		while tries < 20 and (_near_crossing(s, 45.0) or absf(_track.curvature(s)) > 0.004):
			s += 15.0
			tries += 1
		_overhead(_venue["overhead"], s, i)
		i += 1
		s += _rng.randf_range(float(_venue["overhead_every"][0]), float(_venue["overhead_every"][1]))


func _overhead(kind: String, s: float, i: int) -> void:
	var sh := Shape.new()
	var half: float = _edge + 2.6
	var frame: Transform3D = _track.sample(s)
	var steel := Color(0.43, 0.44, 0.45)
	var label: String = ""
	match kind:
		"sign_gantry":
			for sg: float in [-1.0, 1.0]:
				sh.tube(Vector3(sg * half, -1.0, 0), Vector3(sg * half, 7.6, 0), 0.20, 0.16, 12, steel, 0.6)
			for y: float in [6.6, 7.5]:
				sh.tube(Vector3(-half, y, 0), Vector3(half, y, 0), 0.09, 0.09, 10, steel, 0.6)
			for k: int in 13:
				var x: float = lerpf(-half, half, k / 12.0)
				sh.beam(Vector3(x, 6.6, 0), Vector3(x, 7.5, 0), 0.06, steel, 0.6)
			sh.box(Vector3(2.6, 6.95, 0.2), Vector3(5.4, 1.9, 0.06), Color(0.72, 0.72, 0.70))
			sh.box(Vector3(2.6, 6.95, 0.235), Vector3(5.2, 1.7, 0.02), Color(0.20, 0.31, 0.38))
			label = ["SALTPAN 12", "LAST WATER 40", "DRY SPOKE 8", "BONEYARD RD"][i % 4]
		"rock_arch":
			# overlapping blocks of stone read as one weathered arch
			for k: int in 17:
				var a: float = PI * k / 16.0
				var b := Basis(Vector3.BACK, a)
				var c := Vector3(cos(a) * (half + 5.0), sin(a) * 12.5 - 1.0, sin(k * 2.7) * 0.9)
				var m: Mesh = _rock_mesh(Vector3(3.1 + absf(cos(a)), 6.2, 3.4), 300 + k, 0.36, 14, 18, func(_h: float) -> float: return 1.0, 0.5)
				_put_mesh(m, frame * Transform3D(b, c - b * Vector3(0, 3.1, 0)), Color(0.60, 0.42, 0.32))
			for sg: float in [-1.0, 1.0]:
				_track.add_obstacle(s, sg * (half + 2.6), 2.4, "rock", false)
			return
		"timber_bridge":
			_timber_bridge(sh, half)
		"banner_span":
			for sg: float in [-1.0, 1.0]:
				sh.tube(Vector3(sg * half, -1.5, 0), Vector3(sg * half, 8.0, 0), 0.17, 0.12, 10, Color(0.70, 0.69, 0.67), 0.2)
			var prev := Vector3(-half, 7.8, 0)
			var cols: Array[Color] = [Color(0.64, 0.32, 0.26), Color(0.82, 0.79, 0.72), Color(0.26, 0.41, 0.47), Color(0.75, 0.59, 0.31)]
			for k: int in range(1, 25):
				var f: float = k / 24.0
				var q := Vector3(lerpf(-half, half, f), 7.8 - 3.2 * f * (1.0 - f), 0)
				sh.beam(prev, q, 0.025, Color(0.2, 0.2, 0.2))
				var tip: Vector3 = (prev + q) * 0.5 + Vector3(0, -0.52, 0.05)
				sh.tri(prev, tip, q, cols[k % 4])
				sh.tri(q, tip, prev, cols[k % 4])
				prev = q
		"pipe_bridge":
			var rust := Color(0.40, 0.33, 0.29)
			for sg: float in [-1.0, 1.0]:
				sh.truss(Vector3(sg * half, -0.3, 0), Vector3(sg * half, 6.8, 0), 1.0, 6, 0.10, steel, Vector3.RIGHT)
			sh.truss(Vector3(-half - 9.0, 7.4, 0), Vector3(half + 9.0, 7.4, 0), 1.5, 22, 0.10, steel, Vector3.UP)
			var paint: Array[Color] = [rust, Color(0.46, 0.47, 0.46), rust.darkened(0.2)]
			for k: int in 3:
				sh.tube(Vector3(-half - 9.0, 8.4, -0.6 + k * 0.6), Vector3(half + 9.0, 8.4, -0.6 + k * 0.6), 0.24, 0.24, 12, paint[k], 0.2)
			for x: float in [-4.5, 0.0, 4.5]:
				sh.box(Vector3(x, 6.45, 0.85), Vector3(0.5, 0.10, 0.16), Color(1.0, 0.30, 0.14), 4.0)
	for sg: float in [-1.0, 1.0]:
		_track.add_obstacle(s, sg * half, 0.4, kind, false)
	var mi: MeshInstance3D = _single(sh.mesh(_prop_mat, null), frame, 1000.0)
	if label != "":
		_label(mi, label, Vector3(2.6, 6.95, 0.26), 0.62, 4.6, Color(0.88, 0.89, 0.88), 450.0)


func _timber_bridge(sh: Shape, half: float) -> void:
	var wood := Color(0.42, 0.35, 0.29)
	var end: float = half + 6.0
	for sg: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			sh.tube(Vector3(sg * (half + 0.7), -2.0, z * 1.2), Vector3(sg * half, 6.2, z), 0.22, 0.19, 9, wood)
			sh.beam(Vector3(sg * half, 3.8, z), Vector3(sg * (half - 2.0), 6.1, z), 0.18, wood)
		sh.beam(Vector3(sg * (half + 0.5), 1.0, -1.1), Vector3(sg * half, 5.6, 1.0), 0.16, wood)
		sh.beam(Vector3(sg * (half + 0.5), 1.0, 1.1), Vector3(sg * half, 5.6, -1.0), 0.16, wood)
	for z: float in [-0.9, 0.9]:
		sh.tube(Vector3(-end, 6.3, z), Vector3(end, 6.3, z), 0.25, 0.25, 9, wood)
	for k: int in int(end * 2.0 / 0.32):
		sh.box(Vector3(-end + 0.16 + k * 0.32, 6.62, 0), Vector3(0.28, 0.09, 2.5), wood.lightened(_rng.randf_range(0.0, 0.12)))
	for z: float in [-1.15, 1.15]:
		sh.beam(Vector3(-end, 7.7, z), Vector3(end, 7.7, z), 0.12, wood)
		sh.beam(Vector3(-end, 7.2, z), Vector3(end, 7.2, z), 0.08, wood)
		for k: int in 12:
			var x: float = lerpf(-end, end, k / 11.0)
			sh.beam(Vector3(x, 6.5, z), Vector3(x, 7.75, z), 0.12, wood)


func _put_mesh(m: Mesh, xf: Transform3D, tint: Color) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = m
	mm.instance_count = 1
	mm.set_instance_transform(0, Transform3D.IDENTITY)
	mm.set_instance_color(0, tint)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.transform = xf
	mi.visibility_range_end = 1000.0
	add_child(mi)


func _billboards() -> void:
	var n: int = int(_track.length * float(_venue["billboards_per_km"]) / 1000.0)
	var night: bool = bool(_venue["night"])
	var gorge: bool = String(_venue["terrain"]) == "gorge"
	var first: int = _rng.randi_range(0, ADS.size() - 1)
	for i: int in n:
		var s: float = lerpf(170.0, _track.length - 120.0, (i + _rng.randf_range(0.25, 0.75)) / n)
		var sg: float = 1.0 if i % 2 == 0 else -1.0
		var tries: int = 0
		while tries < 12 and ((gorge and not _track.is_drop(s, int(sg))) or _near_crossing(s, 16.0)):
			sg = -sg
			s += 9.0
			tries += 1
		var ad: Array = ADS[(first + i) % ADS.size()]
		var x: float = sg * (_edge + (2.0 if night else (4.2 if gorge else 6.5)))
		var sh := Shape.new()
		var bg: Color = ad[2]
		var ink: Color = ad[3]
		var frame := Color(0.36, 0.34, 0.32)
		var glow: float = 0.3 if night else 0.0
		var base: float = 5.4 if night else (3.6 if gorge else 2.6)
		for px: float in ([0.0] if night else [-2.6, 0.0, 2.6]):
			sh.box(Vector3(px, base * 0.5 - 0.5, -0.2), Vector3(0.22, base + 7.0, 0.22), frame)
		sh.box(Vector3(0, base + 1.55, 0), Vector3(7.3, 3.3, 0.14), frame)
		sh.box(Vector3(0, base + 1.55, 0.08), Vector3(7.0, 3.0, 0.04), bg, glow)
		sh.box(Vector3(0, base + 0.42, 0.105), Vector3(6.7, 0.07, 0.01), ink, glow)
		sh.box(Vector3(0, base - 0.18, 0.45), Vector3(7.2, 0.05, 0.6), frame)
		if night:
			for px: float in [-2.2, 0.0, 2.2]:
				sh.beam(Vector3(px, base - 0.15, 0.2), Vector3(px, base - 0.05, 1.0), 0.05, frame)
				sh.box(Vector3(px, base, 1.0), Vector3(0.45, 0.12, 0.16), Color(1.0, 0.94, 0.80), 3.0)
		var mi: MeshInstance3D = _single(sh.mesh(_prop_mat, null), _stand(s, x, -sg * 0.28), FAR)
		_label(mi, String(ad[0]), Vector3(0, base + 1.95, 0.12), 1.05, 6.4, ink.darkened(0.25) if night else ink, 500.0)
		_label(mi, String(ad[1]), Vector3(0, base + 0.88, 0.12), 0.46, 6.2, ink.darkened(0.25) if night else ink, 260.0)
		_track.add_obstacle(s, x, 0.4, "billboard", false)


# ---------------------------------------------------------------- the city

func _city() -> void:
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	box.material = RoadAssets.shader_material("road_building")
	var tones: Array[Color] = [Color(0.45, 0.35, 0.31), Color(0.42, 0.41, 0.40), Color(0.50, 0.45, 0.40), Color(0.33, 0.35, 0.37), Color(0.38, 0.31, 0.27)]
	var groups: Dictionary[int, Array] = {}
	for layer: int in 3:
		for sg: float in [-1.0, 1.0]:
			var s: float = _track.min_s() + 30.0
			while s < _track.max_s() - 40.0:
				var w: float = _rng.randf_range(16.0, 36.0) * (1.0 + layer * 0.5)
				var dep: float = _rng.randf_range(14.0, 24.0) * (1.0 + layer * 0.4)
				var h: float = [_rng.randf_range(8.0, 24.0), _rng.randf_range(20.0, 52.0), _rng.randf_range(40.0, 110.0)][layer]
				var mid: float = s + w * 0.5
				if layer == 0 and _near_crossing(mid, w * 0.5 + 9.0):
					s += 6.0
					continue
				var d: float = 3.6 + _rng.randf() * 1.2 + dep * 0.5
				if layer > 0:
					d = (52.0 if layer == 1 else 170.0) + _rng.randf() * 30.0
				var stand: Transform3D = _stand(mid, 0.0)
				# sink by half the rise across the frontage so nothing floats on a grade
				var p: Vector3 = stand.origin + stand.basis.x * sg * (_edge + d)
				p.y -= absf(_track.grade(mid)) * w * 0.5 + 0.3
				var tone: Color = tones[_rng.randi() % tones.size()].darkened(_rng.randf_range(0.0, 0.25))
				var g: int = int(floorf(mid / (CHUNK * 2.0))) * 4 + layer
				if not groups.has(g):
					groups[g] = []
				groups[g].append([Transform3D(stand.basis, p), Vector3(w, h, dep), tone])
				if layer == 0:
					var roof := Transform3D(stand.basis, p + Vector3(0, h, 0))
					if _rng.randf() < 0.5:
						groups[g].append([roof, Vector3(w * 0.35, 2.6, dep * 0.4), tone.darkened(0.3)])
					groups[g].append([roof, Vector3(w + 0.5, 0.7, dep + 0.5), tone.darkened(0.15)])
				s += w + (_rng.randf_range(0.4, 7.0) if layer == 0 else _rng.randf_range(12.0, 60.0) * layer)
	var ranges: Array[float] = [900.0, 1300.0, 2400.0]
	for g: int in groups:
		var layer: int = posmod(g, 4)
		var list: Array = groups[g]
		var origin: Vector3 = (list[0][0] as Transform3D).origin
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = box
		mm.instance_count = list.size()
		for i: int in list.size():
			var xf: Transform3D = list[i][0]
			var sz: Vector3 = list[i][1]
			mm.set_instance_transform(i, Transform3D(xf.basis * Basis.from_scale(sz), xf.origin - origin + Vector3(0, sz.y * 0.5, 0)))
			mm.set_instance_color(i, list[i][2])
			mm.set_instance_custom_data(i, Color(sz.x, sz.y, sz.z, _rng.randf()))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.position = origin
		mi.visibility_range_end = ranges[layer]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if layer > 0 else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(mi)
	_cross_streets()


func _cross_streets() -> void:
	var tar: ShaderMaterial = RoadAssets.shader_material("road_prop")
	tar.set_shader_parameter("grime", 0.3)
	var col := Color(0.25, 0.255, 0.265)
	var paint := Color(0.70, 0.70, 0.68)
	for c: float in _track.crossings:
		var sh := Shape.new()
		var origin: Vector3 = _track.sample(c).origin
		var lift: Vector3 = Vector3(0, 0.025, 0) - origin
		for sg: float in [-1.0, 1.0]:
			var ds: Array[float] = [_track.half_width(c), _edge, _edge + 3.0, 25.0, 60.0, 130.0]
			for i: int in ds.size() - 1:
				var q: Array[Vector3] = [_track.ground_point(c - 5.5, sg * ds[i]) + lift, _track.ground_point(c - 5.5, sg * ds[i + 1]) + lift,
						_track.ground_point(c + 5.5, sg * ds[i + 1]) + lift, _track.ground_point(c + 5.5, sg * ds[i]) + lift]
				if sg < 0.0:
					q.reverse()
				sh.quad(q[0], q[1], q[2], q[3], col)
			# signals on the far-right corner for each direction of travel
			var x: float = sg * (_edge + 0.2)
			var ss: float = c + sg * 7.0
			_put("signal", ss, _stand(ss, x, 0.0 if sg > 0.0 else PI), Color.WHITE, 700.0)
			_track.add_obstacle(ss, x, 0.15, "signal", false)
			# pedestrian bars across the main road
			for k: int in 12:
				var px: float = -5.4 + k * 0.98
				var bar: Array[Vector3] = []
				for o: Vector2 in [Vector2(px - 0.24, -1.4), Vector2(px + 0.24, -1.4), Vector2(px + 0.24, 1.4), Vector2(px - 0.24, 1.4)]:
					bar.append(_track.sample(c + sg * 8.0 + o.y) * Vector3(o.x, 0.012, 0) - origin)
				sh.quad(bar[0], bar[1], bar[2], bar[3], paint)
		_single(sh.mesh(tar, null), Transform3D(Basis.IDENTITY, origin), 600.0, false)
