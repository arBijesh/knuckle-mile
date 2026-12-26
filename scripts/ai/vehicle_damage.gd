extends RefCounted
## The marks a crash leaves on one traffic vehicle: dents pressed into its own body panels, scraped paint,
## cracks and broken lamps. The geometry comes from files baked by bake_dent_data.gd, so nothing is read back
## from the GPU, and it is worked out on a worker thread. Undamaged traffic keeps the shared meshes.

const DATA_DIR := "res://assets/models/traffic_dents"
const HULLS: Array[String] = ["Body", "Trailer"]
const TAILS: Array[String] = ["", "_lod1", "_lod2"]
const FINEST: Array[float] = [0.09, 0.14, 0.24]     ## longest triangle edge left inside a dent, per level of detail
const MAX_DENTS := 3
const REACH_IN := 0.7                               ## how far behind the panel things are still pushed
const BARE := 0.003                                 ## scrapes lie this far above the paint
## Trucks and buses: bumper (ahead) and under-run bar (behind). A hard hit bends it and leaves its struck end hanging.
const HEAVY := 6000.0                               ## kg, from here on a vehicle carries such bars
const THIN := 800.0                                 ## kg, below this it is a three-wheeler
const HANG_FROM := 0.12                             ## metres of dent that tear a bracket off
const BARS := {
	"truck_box": [AABB(Vector3(-1.3, 0.28, -3.36), Vector3(2.6, 0.48, 0.80)), AABB(Vector3(-1.3, 0.42, 3.10), Vector3(2.6, 0.26, 0.20))],
	"lorry": [AABB(Vector3(-1.3, 0.42, -3.84), Vector3(2.6, 0.38, 0.24)), AABB(Vector3(-1.3, 0.44, 3.62), Vector3(2.6, 0.18, 0.13))],
	"bus_town": [AABB(Vector3(-1.4, 0.28, -5.29), Vector3(2.8, 0.41, 0.52)), AABB(Vector3(-1.4, 0.38, 4.66), Vector3(2.8, 0.30, 0.61))],
	"bus_coach": [AABB(Vector3(-1.4, 0.28, -6.45), Vector3(2.8, 0.21, 0.85)), AABB(Vector3(-1.4, 0.30, 6.32), Vector3(2.8, 0.32, 0.36))],
}
## Never touched by a crash outside, so they are passed on as they are.
const INSIDE: Array[String] = ["Seat", "Skin", "Screens", "Wood", "Ply", "Carton", "Floor", "Light", "Engine_Cover"]

class Dent:
	var at := Vector3.ZERO      ## on the vehicle, x right, y up, -z ahead
	var dir := Vector3.ZERO     ## inward
	var along := Vector3.ZERO   ## across the struck face, level
	var ru := 0.3               ## half width and half height
	var rv := 0.4
	var depth := 0.0
	var found := false          ## at has been moved onto the real surface
	var phase := 0.0
	var wide := 1.0             ## scratches and broken lamps reach this much further than the dent
	var bar := AABB()           ## the bumper this hit tore loose at one end
	var hang := 0.0             ## how far that end drops
	var side := 1.0             ## which end, on x
	var thick := 0.15           ## so far behind the skin everything moves as far as the skin does

	## Turns the loose bumper about its other end.
	func drop(p: Vector3) -> Vector3:
		if hang == 0.0 or not bar.has_point(p):
			return p
		var t := hang / bar.size.x
		var out := side * p.x + bar.size.x * 0.5
		return Vector3(p.x, p.y - out * t, p.z - dir.z * out * t * 0.35)

	## Level distance from the middle of the hit, 1.0 at the rim of the scratches.
	func rim(p: Vector3) -> float:
		var o := p - at
		return INF if absf(o.dot(dir)) > 0.35 else Vector2(o.dot(along) / ru, o.y / rv).length() / wide

	func weight(p: Vector3) -> float:
		var o := p - at
		var u := o.dot(along) / ru
		var v := o.y / rv
		var r := u * u + v * v
		var d := o.dot(dir)
		if r >= 1.0 or d > REACH_IN or d < -0.35:
			return 0.0
		var w := (1.0 - r) * (1.0 - r) * (1.0 - smoothstep(thick, REACH_IN, d))
		return w * (1.0 + 0.22 * sin(o.dot(along) * 27.0 + phase) * cos(o.y * 21.0 + phase * 1.7))

	func box() -> AABB:
		var b := AABB(at - dir * 0.35, Vector3.ZERO).expand(at + dir * REACH_IN)
		for k: float in [-1.0, 1.0]:
			b = b.expand(b.position + along * ru * wide * k).expand(b.end + along * ru * wide * k)
		b.position.y = at.y - rv * wide
		b.size.y = rv * wide * 2.0
		return b

var dents: Array[Dent] = []
var meshes: Dictionary = {}     ## "lod/hull" -> [dented mesh, scuff mesh or null]
var lamp_broken := false
var version := 0                ## counts dents, so a finished job knows whether it is still the newest
var built := 0


## local: where the bike is in the vehicle's frame. Returns the dent, or null when this only repeats an older one.
func add(size: Vector3, mass: float, local: Vector3, end_on: bool, closing: float) -> Dent:
	var d := Dent.new()
	# A 200 kg bike marks a heavy truck far less than a light car.
	var soft := clampf(pow(1700.0 / mass, 0.3), 0.4, 1.1)
	var hard := pow(clampf((closing - 3.0) / 37.0, 0.0, 1.0), 0.7)
	if end_on:
		var z := signf(local.z) if local.z != 0.0 else -1.0
		d.at = Vector3(clampf(local.x, -size.y * 0.5 + 0.22, size.y * 0.5 - 0.22), 0.62, z * size.x * 0.5)
		d.dir = Vector3(0, 0, -z)
		d.along = Vector3.RIGHT
		d.depth = 0.20 * hard * soft
		if mass > HEAVY:                    # its bumper is thin steel on brackets, whatever stands behind it
			d.depth = maxf(d.depth, 0.26 * clampf((closing - 3.0) / 37.0, 0.0, 1.0))
			d.wide = 1.0 + clampf(d.depth * 3.0, 0.0, 0.5)
		d.ru = 0.27 + d.depth
		d.rv = 0.36 + d.depth
	else:
		var x := signf(local.x) if local.x != 0.0 else 1.0
		d.at = Vector3(x * size.y * 0.5, 0.72, clampf(local.z, -size.x * 0.5 + 0.5, size.x * 0.5 - 0.5))
		d.dir = Vector3(-x, 0, 0)
		d.along = Vector3.BACK
		if mass > HEAVY:                    # long thin side panels
			soft = maxf(soft, 0.8)
			d.wide = 1.0 + 0.6 * hard
		d.depth = 0.012 + 0.13 * hard * soft
		d.ru = 0.55 + d.depth
		d.rv = 0.26 + d.depth
	if mass < THIN:                         # a single sheet with the lining right behind it, which must not come through
		d.depth *= 0.75
		d.thick = 0.5
	d.phase = d.at.x * 5.0 + d.at.z * 3.0
	for old: Dent in dents:
		if old.dir.dot(d.dir) > 0.9 and absf((old.at - d.at).dot(d.along)) < 0.5:
			if d.depth <= old.depth + 0.02:
				return null
			dents.erase(old)
			break
	if dents.size() >= MAX_DENTS:           # the lightest mark gives way, never a deeper one
		var least := 0
		for i: int in dents.size():
			if dents[i].depth < dents[least].depth:
				least = i
		if d.depth <= dents[least].depth:
			return null
		dents.remove_at(least)
	dents.append(d)
	version += 1
	return d


## Everything slow. Runs on a worker thread and touches nothing the game is using.
static func work(kind: String, hits: Array[Dent], out: Dictionary) -> void:
	var data: Array[Dictionary] = []
	for t: String in TAILS:
		var path := "%s/%s%s.res" % [DATA_DIR, kind, t]
		var r: Resource = ResourceLoader.load_threaded_get(path) if ResourceLoader.exists(path) else null     # asked for by the caller
		data.append(r.get_meta("hulls") if r != null else {})
	var names: Dictionary = out["names"]
	for d: Dent in hits:
		if not d.found:
			if d.dir.z != 0.0 and BARS.has(kind):     # the bar is what a bike meets first
				var b: AABB = BARS[kind][0 if d.dir.z > 0.0 else 1]
				d.at.y = clampf(d.at.y, b.position.y + 0.05, b.end.y - 0.08)
			d.found = _touch(d, data[1] if not data[1].is_empty() else data[0], names, 1 if not data[1].is_empty() else 0)
	var live: Array[Dent] = hits.filter(func(d: Dent) -> bool: return d.found)
	out["meshes"] = {}
	out["lamp"] = false
	if live.is_empty():
		return
	var torn: Dictionary = {}        # each bar comes loose once, at the deepest hit: two drops would push it into the road
	for d: Dent in live:
		d.hang = 0.0
		if d.dir.z != 0.0 and (not torn.has(d.dir.z > 0.0) or d.depth > (torn[d.dir.z > 0.0] as Dent).depth):
			torn[d.dir.z > 0.0] = d
	for d: Dent in torn.values():
		if d.depth >= HANG_FROM and BARS.has(kind):
			d.bar = BARS[kind][0 if d.dir.z > 0.0 else 1]
			d.hang = minf(0.8 * d.depth + 0.06, d.bar.position.y - 0.09)
			d.side = signf(d.at.x) if absf(d.at.x) > 0.05 else (1.0 if sin(d.phase * 9.0) > 0.0 else -1.0)
	for lod: int in data.size():
		for hull: String in data[lod]:
			var made := _press(data[lod][hull], names.get("%d/%s" % [lod, hull], []), live, FINEST[lod], out)
			if not made.is_empty():
				out["meshes"]["%d/%s" % [lod, hull]] = made


static func _inside(n: String) -> bool:
	for k: String in INSIDE:
		if n.begins_with(k):
			return true
	return false


static func _is_lamp(n: String) -> bool:
	return n.begins_with("Lens") or n.begins_with("LED") \
			or (n.begins_with("Lamp") and not n in ["Lamp_Black", "Lamp_Wall", "Lamp_Chrome"])


## Moves the dent from the edge of the vehicle's box onto its real skin: bumpers curve and trailers sit high.
static func _touch(d: Dent, hulls: Dictionary, names: Dictionary, lod: int) -> bool:
	var near: PackedVector3Array = []
	for hull: String in hulls:
		var list: Array = hulls[hull]
		var called: Array = names.get("%d/%s" % [lod, hull], [])
		for q: int in list.size():
			if q < called.size() and _inside(called[q]):
				continue
			var v: PackedVector3Array = list[q][Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = list[q][Mesh.ARRAY_INDEX]
			for i: int in range(0, idx.size(), 3):
				var a := v[idx[i]]
				var b := v[idx[i + 1]]
				var c := v[idx[i + 2]]
				var ua := (a - d.at).dot(d.along)
				var ub := (b - d.at).dot(d.along)
				var uc := (c - d.at).dot(d.along)
				if minf(ua, minf(ub, uc)) > 0.5 or maxf(ua, maxf(ub, uc)) < -0.5:
					continue
				if minf((a - d.at).dot(d.dir), minf((b - d.at).dot(d.dir), (c - d.at).dot(d.dir))) > 1.0:
					continue
				near.append_array([a, b, c])
	var in_u := -signf((d.at).dot(d.along))
	for shift: float in [0.0, 0.15, 0.3, 0.45]:
		for y: float in [d.at.y, d.at.y - 0.12, d.at.y + 0.14, d.at.y + 0.3, d.at.y + 0.45, d.at.y + 0.6, d.at.y + 0.8]:
			var from := d.at + d.along * in_u * shift - d.dir * 0.6
			from.y = y
			var best := INF
			for i: int in range(0, near.size(), 3):
				var p: Variant = Geometry3D.ray_intersects_triangle(from, d.dir, near[i], near[i + 1], near[i + 2])
				if p != null:
					best = minf(best, ((p as Vector3) - from).dot(d.dir))
			if best < 1.1:
				d.at = from + d.dir * best
				return true
	if d.dir.x != 0.0:      # beside an open frame: handlebar and shoulder reach in to the pipes and beams
		for y: float in [1.40, 1.25, 0.9]:
			var from := Vector3(d.at.x, y, d.at.z) - d.dir * 0.6
			var best := INF
			for i: int in range(0, near.size(), 3):
				var p: Variant = Geometry3D.ray_intersects_triangle(from, d.dir, near[i], near[i + 1], near[i + 2])
				if p != null:
					best = minf(best, ((p as Vector3) - from).dot(d.dir))
			if best < 1.55:
				d.at = from + d.dir * best
				return true
	return false


## Returns [mesh, scuff mesh or null], or nothing when no dent reaches this hull.
static func _press(list: Array, called: Array, hits: Array[Dent], finest: float, out: Dictionary) -> Array:
	var boxes: Array[AABB] = []
	for d: Dent in hits:
		boxes.append(d.box())
	var touched := false
	var made: Array = []
	var sv: PackedVector3Array = []
	var sn: PackedVector3Array = []
	var su: PackedVector2Array = []
	var sc: PackedColorArray = []
	for q: int in list.size():
		var src: Array = list[q]
		var label: String = called[q] if q < called.size() else ""
		if _inside(label):
			made.append(src)
			continue
		var old: PackedInt32Array = src[Mesh.ARRAY_INDEX]
		var verts: PackedVector3Array = src[Mesh.ARRAY_VERTEX]
		var cut: PackedInt32Array = []      # triangles a dent reaches, three indices each
		var kept: PackedInt32Array = []
		for i: int in range(0, old.size(), 3):
			var a := verts[old[i]]
			var b := verts[old[i + 1]]
			var c := verts[old[i + 2]]
			var reached := false
			for bx: AABB in boxes:
				if minf(a.x, minf(b.x, c.x)) <= bx.end.x and maxf(a.x, maxf(b.x, c.x)) >= bx.position.x \
						and minf(a.z, minf(b.z, c.z)) <= bx.end.z and maxf(a.z, maxf(b.z, c.z)) >= bx.position.z \
						and minf(a.y, minf(b.y, c.y)) <= bx.end.y and maxf(a.y, maxf(b.y, c.y)) >= bx.position.y:
					reached = true
					break
			if reached:
				cut.append_array([old[i], old[i + 1], old[i + 2]])
			else:
				kept.append_array([old[i], old[i + 1], old[i + 2]])
		var loose := false
		for d: Dent in hits:
			if d.hang > 0.0:
				for p: Vector3 in verts:
					if d.bar.has_point(p):
						loose = true
						break
		if cut.is_empty() and not loose:
			made.append(src)
			continue
		touched = true
		var g := Panel3.new()
		g.take(src)
		var lamp := _is_lamp(label)
		var fine: PackedInt32Array = []
		for i: int in range(0, cut.size(), 3):
			if lamp:
				var mid := (verts[cut[i]] + verts[cut[i + 1]] + verts[cut[i + 2]]) / 3.0
				var gone := false
				for d: Dent in hits:
					gone = gone or (d.depth > 0.045 and d.weight(mid) > 0.12) or (d.hang > 0.0 and d.rim(mid) < 1.0)
				if gone:
					out["lamp"] = true
					continue
			g.split(cut[i], cut[i + 1], cut[i + 2], boxes, finest, 0, fine)
		var before := g.v.duplicate()
		var seen: Dictionary = {}
		for i: int in fine:
			if not seen.has(i):
				seen[i] = true
				g.push(i, hits)
		if loose:
			for d: Dent in hits:
				for i: int in before.size():
					g.v[i] += d.drop(before[i]) - before[i]
		if not lamp:
			for i: int in range(0, fine.size(), 3):
				_scuff(g, before, fine, i, hits, sv, sn, su, sc)
		kept.append_array(fine)
		if kept.is_empty():
			kept = [0, 0, 0]                # keeps the surface, and so every material slot, in place
		made.append(g.give(src, kept))
	if not touched:
		return []
	var mesh := ArrayMesh.new()
	for a: Array in made:
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	if sv.is_empty():
		return [mesh, null]
	var s: Array = []
	s.resize(Mesh.ARRAY_MAX)
	s[Mesh.ARRAY_VERTEX] = sv
	s[Mesh.ARRAY_NORMAL] = sn
	s[Mesh.ARRAY_TEX_UV] = su
	s[Mesh.ARRAY_COLOR] = sc
	var scuff := ArrayMesh.new()
	scuff.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, s)
	scuff.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, s)
	return [mesh, scuff]


## Copies a pressed triangle into the layer that carries scratches and cracks.
static func _scuff(g: Panel3, before: PackedVector3Array, idx: PackedInt32Array, i: int, hits: Array[Dent],
		sv: PackedVector3Array, sn: PackedVector3Array, su: PackedVector2Array, sc: PackedColorArray) -> void:
	for d: Dent in hits:
		var any := false
		var row: Array = []
		for k: int in 3:
			var p := idx[i + k]
			var o := before[p] - d.at
			var u := o.dot(d.along) / (d.ru * d.wide)
			var v := o.y / (d.rv * d.wide)
			var fade := clampf(1.3 * (1.0 - u * u - v * v), 0.0, 1.0)
			if g.n[p].dot(-d.dir) < 0.2 or o.dot(d.dir) > 0.3:
				return
			any = any or fade > 0.0
			var uv := Vector2(0.5 + u * 0.26, 0.5 + v * 0.42) if d.dir.x == 0.0 else Vector2(0.5 + v * 0.26, 0.5 + u * 0.42)
			row.append([g.v[p] + g.n[p] * BARE, g.n[p], uv, Color(1, 1, 1, fade * clampf(0.45 + d.depth * 6.0, 0.0, 1.0))])
		if any:
			for r: Array in row:
				sv.append(r[0])
				sn.append(r[1])
				su.append(r[2])
				sc.append(r[3])
			return


## One surface being cut finer and pushed in.
class Panel3:
	var v: PackedVector3Array
	var n: PackedVector3Array
	var uv: PackedVector2Array
	var tan: PackedFloat32Array

	func take(src: Array) -> void:
		v = (src[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()
		n = (src[Mesh.ARRAY_NORMAL] as PackedVector3Array).duplicate()
		if src[Mesh.ARRAY_TEX_UV] != null:
			uv = (src[Mesh.ARRAY_TEX_UV] as PackedVector2Array).duplicate()
		if src[Mesh.ARRAY_TANGENT] != null:
			tan = (src[Mesh.ARRAY_TANGENT] as PackedFloat32Array).duplicate()

	func give(src: Array, idx: PackedInt32Array) -> Array:
		var a: Array = []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = n
		if src[Mesh.ARRAY_TEX_UV] != null:
			a[Mesh.ARRAY_TEX_UV] = uv
		if src[Mesh.ARRAY_TANGENT] != null:
			a[Mesh.ARRAY_TANGENT] = tan
		a[Mesh.ARRAY_INDEX] = idx
		return a

	func _mix(list: Array[int]) -> int:
		var p := Vector3.ZERO
		var m := Vector3.ZERO
		var t := Vector2.ZERO
		for i: int in list:
			p += v[i]
			m += n[i]
			if not uv.is_empty():
				t += uv[i]
		v.append(p / list.size())
		n.append(m.normalized() if m.length_squared() > 1e-8 else n[list[0]])
		if not uv.is_empty():
			uv.append(t / list.size())
		if not tan.is_empty():
			for k: int in 4:
				tan.append(tan[list[0] * 4 + k])
		return v.size() - 1

	static func _near(a: Vector3, b: Vector3, boxes: Array[AABB]) -> bool:
		for bx: AABB in boxes:
			if minf(a.x, b.x) <= bx.end.x and maxf(a.x, b.x) >= bx.position.x and minf(a.y, b.y) <= bx.end.y \
					and maxf(a.y, b.y) >= bx.position.y and minf(a.z, b.z) <= bx.end.z and maxf(a.z, b.z) >= bx.position.z:
				return true
		return false

	## Whether an edge is halved depends on its two ends alone, so neighbours always agree and no gap opens.
	func split(a: int, b: int, c: int, boxes: Array[AABB], finest: float, deep: int, into: PackedInt32Array) -> void:
		var la := v[b].distance_squared_to(v[c]) if _near(v[b], v[c], boxes) else 0.0
		var lb := v[c].distance_squared_to(v[a]) if _near(v[c], v[a], boxes) else 0.0
		var lc := v[a].distance_squared_to(v[b]) if _near(v[a], v[b], boxes) else 0.0
		var most := maxf(la, maxf(lb, lc))
		if most > finest * finest and deep < 24:
			if most == lc:
				var m := _mix([a, b])
				split(a, m, c, boxes, finest, deep + 1, into)
				split(m, b, c, boxes, finest, deep + 1, into)
			elif most == la:
				var m := _mix([b, c])
				split(b, m, a, boxes, finest, deep + 1, into)
				split(m, c, a, boxes, finest, deep + 1, into)
			else:
				var m := _mix([c, a])
				split(c, m, b, boxes, finest, deep + 1, into)
				split(m, a, b, boxes, finest, deep + 1, into)
			return
		if most == 0.0 and deep < 6 and _covers(a, b, c, boxes):   # a large flat panel around the whole dent
			var m := _mix([a, b, c])
			split(a, b, m, boxes, finest, deep + 1, into)
			split(b, c, m, boxes, finest, deep + 1, into)
			split(c, a, m, boxes, finest, deep + 1, into)
			return
		into.append(a)
		into.append(b)
		into.append(c)

	func _covers(a: int, b: int, c: int, boxes: Array[AABB]) -> bool:
		for bx: AABB in boxes:
			var mid := bx.get_center()
			for axis: Vector3 in [Vector3.RIGHT, Vector3.BACK]:
				if Geometry3D.segment_intersects_triangle(mid - axis * 1.5, mid + axis * 1.5, v[a], v[b], v[c]) != null:
					return true
		return false

	## Moves one vertex inward and turns its normal and tangent with the panel.
	func push(i: int, hits: Array[Dent]) -> void:
		for d: Dent in hits:
			var p := v[i]
			var w := d.weight(p)
			if w == 0.0:
				continue
			const E := 0.004
			var slope := Vector3(d.weight(p + Vector3(E, 0, 0)) - d.weight(p - Vector3(E, 0, 0)),
					d.weight(p + Vector3(0, E, 0)) - d.weight(p - Vector3(0, E, 0)),
					d.weight(p + Vector3(0, 0, E)) - d.weight(p - Vector3(0, 0, E))) * (d.depth / (2.0 * E))
			var m := n[i]
			var stretch := 1.0 + d.dir.dot(slope)
			if absf(stretch) > 0.15:
				m = (m - slope * (d.dir.dot(m) / stretch)).normalized()
			if m.is_finite() and m.length_squared() > 0.5:
				n[i] = m
			v[i] = p + d.dir * d.depth * w
			if not tan.is_empty():
				var t := Vector3(tan[i * 4], tan[i * 4 + 1], tan[i * 4 + 2])
				t = (t - n[i] * n[i].dot(t)).normalized()
				if t.length_squared() > 0.5:
					tan[i * 4] = t.x
					tan[i * 4 + 1] = t.y
					tan[i * 4 + 2] = t.z


# --- materials ----------------------------------------------------------------------------------

static var _mats: Array[Material] = []

## [scratches down to primer and metal, dark cracks]. Standard materials, shared by every scrape.
static func scuff_materials() -> Array[Material]:
	if _mats.is_empty():
		var scrape := StandardMaterial3D.new()
		scrape.albedo_texture = load("res://assets/shaders/fx_scrape.png")
		scrape.metallic = 0.45
		scrape.roughness = 0.5
		var crack := StandardMaterial3D.new()
		crack.albedo_texture = ImageTexture.create_from_image(crack_image())
		crack.albedo_color = Color(0.02, 0.02, 0.022)
		crack.roughness = 0.9
		crack.render_priority = 1
		for m: StandardMaterial3D in [scrape, crack]:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.vertex_color_use_as_albedo = true
			_mats.append(m)
	return _mats


## Uneven cracks that wander outward from the middle, thinning as they go.
static func crack_image() -> Image:
	const N := 256
	var img := Image.create_empty(N, N, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 1, 1, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	for arm: int in 11:
		var turn := TAU * (arm + rng.randf_range(-0.35, 0.35)) / 11.0
		var p := Vector2(N, N) * 0.5 + Vector2.from_angle(turn) * rng.randf_range(2.0, 12.0)
		var steps := rng.randi_range(28, 88)
		for i: int in steps:
			turn += rng.randf_range(-0.28, 0.28)
			p += Vector2.from_angle(turn)
			var left := 1.0 - float(i) / steps
			var wide := 0.6 + 1.3 * left
			for y: int in range(int(p.y - 3), int(p.y + 4)):
				for x: int in range(int(p.x - 3), int(p.x + 4)):
					if x > 0 and y > 0 and x < N - 1 and y < N - 1:
						var a := clampf(wide + 0.5 - Vector2(x, y).distance_to(p), 0.0, 1.0) * minf(1.0, left * 2.5) * 0.9
						if a > img.get_pixel(x, y).a:
							img.set_pixel(x, y, Color(1, 1, 1, a))
	img.generate_mipmaps()
	return img


# --- loose pieces -------------------------------------------------------------------------------

## Torn-off strips of bumper and panel. A small fixed set: the oldest is used again.
class Pieces extends Node3D:
	const MOST := 12
	var track: Node3D
	var _all: Array[Dictionary] = []
	var _next := 0
	var _shapes: Array[Mesh] = []

	func throw(from: Vector3, vel: Vector3, mats: Array[Material], count: int) -> void:
		if _shapes.is_empty():
			for k: int in 4:
				_shapes.append(_shard(k))
		for i: int in count:
			if _all.size() < MOST:
				var m := MeshInstance3D.new()
				m.visibility_range_end = 90.0
				add_child(m)
				_all.append({"node": m})
			var e: Dictionary = _all[_next]
			_next = (_next + 1) % MOST
			var node: MeshInstance3D = e["node"]
			node.mesh = _shapes[i % _shapes.size()]
			node.material_override = mats[i % mats.size()]
			node.visible = true
			node.global_transform = Transform3D(Basis.from_euler(Vector3(randf(), randf(), randf()) * TAU),
					from + Vector3(randf_range(-0.25, 0.25), randf_range(-0.2, 0.25), randf_range(-0.25, 0.25)))
			e["vel"] = vel * randf_range(0.5, 0.95) + Vector3(randf_range(-2.5, 2.5), randf_range(1.0, 3.5), randf_range(-2.5, 2.5))
			e["spin"] = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized() * randf_range(5.0, 14.0)
			e["moving"] = true

	func step(dt: float) -> void:
		for e: Dictionary in _all:
			if not e.get("moving", false):
				continue
			var node: MeshInstance3D = e["node"]
			var vel: Vector3 = e["vel"]
			var spin: Vector3 = e["spin"]
			vel.y -= 9.81 * dt
			var p := node.global_position + vel * dt
			var g: Transform3D = track.sample(track.nearest_s(p)) if track.has_method("nearest_s") else Transform3D.IDENTITY
			var up := g.basis.y
			var high := (p - g.origin).dot(up) - 0.03
			if high < 0.0:
				p -= up * high
				var into := vel.dot(up)
				vel -= up * into * 1.25
				vel *= 0.72
				spin *= 0.6
				if vel.length() < 0.6:           # settles flat on the road
					e["moving"] = false
					var ahead := node.global_basis.x - up * node.global_basis.x.dot(up)
					if ahead.length() > 0.05:
						ahead = ahead.normalized()
						node.global_basis = Basis(ahead, up, ahead.cross(up))
			e["vel"] = vel
			e["spin"] = spin
			node.global_position = p
			if e["moving"] and spin.length() > 0.1:
				node.global_rotate(spin.normalized(), spin.length() * dt)

	func clear() -> void:
		for e: Dictionary in _all:
			(e["node"] as MeshInstance3D).visible = false
			e["moving"] = false

	## A bent strip with torn ends, drawn from both sides by giving it thickness.
	static func _shard(k: int) -> Mesh:
		var r := RandomNumberGenerator.new()
		r.seed = 90 + k
		var long: float = [0.62, 0.30, 0.20, 0.13][k]
		var wide: float = [0.10, 0.13, 0.08, 0.09][k]
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_smooth_group(-1)
		var rows: Array[PackedVector3Array] = []
		for i: int in 7:
			var t := i / 6.0
			var tear := 1.0 - 0.55 * pow(absf(t * 2.0 - 1.0), 3.0) * r.randf_range(0.5, 1.4)
			var y := 0.18 * long * (t - 0.5) * (t - 0.5) * 4.0 + r.randf_range(-0.004, 0.004)
			var z0 := -wide * 0.5 * tear * r.randf_range(0.8, 1.1)
			var z1 := wide * 0.5 * tear * r.randf_range(0.8, 1.1)
			var x := (t - 0.5) * long
			rows.append(PackedVector3Array([Vector3(x, y + 0.004, z0), Vector3(x, y + 0.004, z1), Vector3(x, y, z1), Vector3(x, y, z0)]))
		for i: int in 6:
			for j: int in 4:
				var a := rows[i][j]
				var b := rows[i][(j + 1) % 4]
				var c := rows[i + 1][(j + 1) % 4]
				var d := rows[i + 1][j]
				for p: Vector3 in [a, d, b, b, d, c]:
					st.add_vertex(p)
		st.generate_normals()
		return st.commit()
