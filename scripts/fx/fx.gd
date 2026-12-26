class_name Fx
extends Node3D
## One-call effects. Fx.spawn(&"sparks", pos, normal, 0.8). One GPU particle node per kind, fed by manual
## emission, so a burst costs no new nodes and each kind is a single draw.
## Call Fx.attach(race_node) once and `await Fx.prewarm(camera)` behind the loading screen.

## count: particles at strength 1. inherit: share of the body's velocity. bounce: chips land at spawn height.
const KINDS := {
	&"sparks": {"amount": 1024, "count": 70, "life": 0.85, "speed": 9.0, "spread": 0.75, "inherit": 0.55, "life_var": 0.75,
		"draw": "fx_spark", "process": {"size_start": 0.0038, "size_end": 0.0015, "drag": 0.9, "bounce": 0.45, "stretch": 0.014, "stretch_max": 0.30}, "light": 5.0},
	&"smoke": {"amount": 420, "count": 5, "life": 1.9, "speed": 1.0, "spread": 0.9, "inherit": 0.18, "life_var": 0.4,
		"color": Color(0.74, 0.74, 0.76), "draw": "fx_smoke", "mat": {"opacity": 0.42, "soft_m": 0.4},
		"process": {"size_start": 0.16, "size_end": 1.35, "drag": 2.2, "gravity": Vector3(0, 0.55, 0), "spin": 0.7}},
	&"dust": {"amount": 420, "count": 6, "life": 2.4, "speed": 1.8, "spread": 0.9, "inherit": 0.20, "life_var": 0.4,
		"color": Color(0.52, 0.42, 0.31), "draw": "fx_smoke", "mat": {"opacity": 0.40, "soft_m": 0.5},
		"process": {"size_start": 0.22, "size_end": 1.9, "drag": 2.6, "gravity": Vector3(0, 0.12, 0), "spin": 0.5}},
	# A boot landing in dusty leathers: denser and paler than road dust, and it stays with the riders for a moment.
	&"puff": {"amount": 256, "count": 9, "life": 0.95, "speed": 2.2, "spread": 0.8, "inherit": 0.5, "life_var": 0.3,
		"color": Color(0.66, 0.57, 0.45), "draw": "fx_smoke", "mat": {"opacity": 0.75, "soft_m": 0.25},
		"process": {"size_start": 0.14, "size_end": 0.85, "drag": 1.3, "gravity": Vector3(0, -0.6, 0), "spin": 0.9}},
	&"spray": {"amount": 420, "count": 6, "life": 0.7, "speed": 3.0, "spread": 0.6, "inherit": 0.35, "life_var": 0.3,
		"color": Color(0.70, 0.74, 0.78), "draw": "fx_smoke", "mat": {"opacity": 0.16, "soft_m": 0.3},
		"process": {"size_start": 0.10, "size_end": 0.80, "drag": 2.0, "gravity": Vector3(0, -3.0, 0), "spin": 0.4}},
	&"gravel": {"amount": 512, "count": 14, "life": 1.3, "speed": 4.5, "spread": 0.7, "inherit": 0.35, "life_var": 0.3,
		"color": Color(0.33, 0.29, 0.24), "draw": "fx_chip", "mat": {"rough": 0.9},
		"process": {"size_start": 0.022, "size_end": 0.022, "grow_curve": 1.0, "drag": 0.3, "bounce": 0.30, "tumble": 1.0, "spin": 24.0}},
	&"debris": {"amount": 384, "count": 16, "life": 2.6, "speed": 5.0, "spread": 0.9, "inherit": 0.55, "life_var": 0.3,
		"color": Color(0.045, 0.045, 0.05), "draw": "fx_chip", "mat": {"rough": 0.42},
		"process": {"size_start": 0.045, "size_end": 0.045, "grow_curve": 1.0, "drag": 0.35, "bounce": 0.36, "tumble": 1.0, "spin": 18.0}},
	&"glass": {"amount": 512, "count": 40, "life": 1.8, "speed": 4.0, "spread": 0.9, "inherit": 0.55, "life_var": 0.3,
		"color": Color(0.55, 0.62, 0.62), "draw": "fx_chip", "mat": {"rough": 0.06, "metal": 0.35},
		"process": {"size_start": 0.012, "size_end": 0.012, "grow_curve": 1.0, "drag": 0.3, "bounce": 0.30, "tumble": 1.0, "spin": 26.0}},
	&"exhaust": {"amount": 200, "count": 1, "life": 0.7, "speed": 1.2, "spread": 0.25, "inherit": 0.5, "life_var": 0.3,
		"color": Color(0.55, 0.56, 0.60), "draw": "fx_smoke", "mat": {"opacity": 0.08, "soft_m": 0.2},
		"process": {"size_start": 0.04, "size_end": 0.45, "drag": 2.5, "gravity": Vector3(0, 0.5, 0), "spin": 0.6}},
}
## Compound effects built from the kinds above: [kind, strength factor].
const COMBOS := {
	&"impact": [[&"sparks", 0.8], [&"debris", 0.6], [&"dust", 0.35]],
	&"crash": [[&"sparks", 1.0], [&"debris", 1.0], [&"glass", 0.7], [&"dust", 0.8]],
	&"scrape": [[&"sparks", 0.35]],
	&"landing": [[&"dust", 0.6], [&"smoke", 0.5]],
	&"hit": [[&"dust", 0.12]],
	&"blow": [[&"dust", 0.9], [&"gravel", 0.9], [&"debris", 0.25]],   # grit and dust knocked off the leathers
	&"kick": [[&"puff", 1.4], [&"gravel", 1.0], [&"debris", 0.4]],
	&"dirt": [[&"dust", 0.5], [&"gravel", 0.6]],
	&"bump": [[&"sparks", 0.25], [&"debris", 0.2], [&"dust", 0.15]],
	&"skid": [[&"smoke", 0.7]],
}
const SKID_MAX := 1024
const DECAL_MAX := 20
const FLASH_MAX := 3
const HEAT_MAX := 8
const STEPS := 12              ## portions of the first start
const NO_COLOR := Color(0, 0, 0, 0)

## Set by Graphics.apply(): on wet roads dust turns into spray.
static var wet_ground: bool = false
## Set by Graphics.apply(): how dark the road gets under a vehicle.
static var ground_shade: float = 0.75:
	set(v):
		ground_shade = v
		if _shade_mat != null:
			_shade_mat.set_shader_parameter("amount", v)
static var _shade_mat: ShaderMaterial
static var _shade_mesh: PlaneMesh

static var _self: Fx
static var _warned: Dictionary = {}

var _systems: Dictionary = {}
var _skid_mm: MultiMesh
var _skid_mat: ShaderMaterial
var _skid_next: int = 0
var _skid_last: Dictionary = {} # wheel id -> {pos, strength, time}
var _decals: Array[Decal] = []
var _decal_next: int = 0
var _flashes: Array[OmniLight3D] = []
var _flash_next: int = 0
var _heats: Array[MeshInstance3D] = []
var _clock: float = 0.0
var _rng := RandomNumberGenerator.new()


## Creates the effect nodes under parent. Safe to call again after a scene change.
static func attach(parent: Node) -> Fx:
	if is_instance_valid(_self) and not _self.is_queued_for_deletion():
		if _self.get_parent() == parent:
			return _self
		_self.queue_free()
	_self = Fx.new()
	_self.name = "Fx"
	parent.add_child(_self)
	return _self


## Kinds: sparks smoke dust spray gravel debris glass exhaust; combos: impact crash scrape bump skid landing hit blow kick dirt.
## strength 0..1. velocity is the moving body's world velocity (sparks and debris carry on along it).
## color overrides the puff or chip colour (for example the venue's dust); alpha 0 keeps the default.
static func spawn(kind: StringName, pos: Vector3, normal: Vector3 = Vector3.UP, strength: float = 1.0,
		velocity: Vector3 = Vector3.ZERO, color: Color = NO_COLOR) -> void:
	if not _usable() or strength <= 0.0:
		return
	if COMBOS.has(kind):
		for part: Array in COMBOS[kind]:
			# A blow happens between two moving riders: its dust starts at their full speed.
			var carried: Vector3 = velocity / float(KINDS[part[0]]["inherit"]) if kind in [&"blow", &"kick"] else velocity
			_self._emit(part[0], pos, normal, strength * float(part[1]), carried, color if part[0] == &"dust" else NO_COLOR)
	elif KINDS.has(kind):
		_self._emit(kind, pos, normal, strength, velocity, color)
	elif not _warned.has(kind):
		_warned[kind] = true
		push_warning("Fx.spawn: unknown kind '%s'" % kind)


## Lays a continuous tyre mark. Call every tick while a tyre slides, with a stable id per wheel.
static func skid(id: int, pos: Vector3, normal: Vector3, width: float = 0.13, strength: float = 1.0, soft_ground: bool = false) -> void:
	if _usable():
		_self._skid(id, pos, normal, width, strength, soft_ground)


## Ends a mark so the next skid() with this id starts a new one.
static func skid_end(id: int) -> void:
	if is_instance_valid(_self):
		_self._skid_last.erase(id)


## Fresh scratches on a surface; along is the scrape direction.
static func scrape_mark(pos: Vector3, normal: Vector3, along: Vector3, length: float = 1.6, strength: float = 1.0) -> void:
	if _usable():
		_self._scrape(pos, normal, along, length, strength)


## Shimmer behind an exhaust: parent the returned node to the bike and drive it with set_heat(). At most 8 show.
static func heat_haze(size: float = 0.35) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	m.mesh = q
	m.material_override = _shader_mat("fx_heat", {})
	m.scale = Vector3.ONE * size
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.visibility_range_end = 25.0
	if is_instance_valid(_self):
		var live: Array[MeshInstance3D] = []
		for h: Variant in _self._heats:
			if is_instance_valid(h):
				live.append(h)
		m.visible = live.size() < HEAT_MAX
		if m.visible:
			live.append(m)
		_self._heats = live
	return m


## Dark patch under a vehicle that ties it to the road. Parent it to the body at ground level (y = 0).
## footprint: width and length in metres. Under a bike in the air it stays on the road (see _ground_shades).
static func contact_shadow(footprint: Vector2, strength: float = 0.85) -> MeshInstance3D:
	if _shade_mat == null:
		_shade_mat = _shader_mat("fx_ground_shade", {})
		_shade_mat.render_priority = -8
		_shade_mesh = PlaneMesh.new()
		_shade_mesh.size = Vector2.ONE
	_shade_mat.set_shader_parameter("amount", ground_shade)
	var d := MeshInstance3D.new()
	d.mesh = _shade_mesh
	d.material_override = _shade_mat
	d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	d.extra_cull_margin = 4.0
	d.visibility_range_end = 100.0
	d.set_instance_shader_parameter(&"foot", Vector4(footprint.x, footprint.y, strength, 0.0))
	d.set_meta(&"foot", Vector4(footprint.x, footprint.y, strength, 0.0))
	d.add_to_group(&"fx_shades")
	return d


static func set_heat(node: MeshInstance3D, strength: float) -> void:
	node.set_instance_shader_parameter(&"strength", strength)


## Draws every effect once in front of the camera so its shaders are compiled. Run under the loading screen.
## With a progress callable (step, steps) the scene is shown in portions, one a frame, so the window keeps
## answering while macOS prepares the shaders for the first time. Step 1 is the caller's own.
static func prewarm(camera: Camera3D, progress := Callable()) -> void:
	if not _usable() or camera == null:
		return
	var tree: SceneTree = _self.get_tree()
	if progress.is_valid():
		await _show_in_portions(progress)
		if not _usable() or not is_instance_valid(camera):
			return
	var p: Vector3 = camera.global_position - camera.global_basis.z * 6.0
	for i: int in 3:
		for kind: StringName in KINDS:
			spawn(kind, p, Vector3.UP, 0.3)
		skid(-1, p + Vector3(i, 0, 0), Vector3.UP, 0.1, 0.05)
		scrape_mark(p, Vector3.UP, Vector3.RIGHT, 0.5, 0.05)
		await tree.process_frame
	var lamps: Array[Node3D] = [FxLamp.headlight(FxLamp.Mode.FULL, true), FxLamp.tail_light(), heat_haze(0.1)]
	for l: Node3D in lamps:
		_self.add_child(l)
		l.global_position = p
	var stand_ins: Node3D = _self._traffic_stand_ins()
	_self.add_child(stand_ins)
	stand_ins.global_position = p
	for i: int in 4:
		await tree.process_frame
	lamps.append(stand_ins)
	for l: Node3D in lamps:
		if is_instance_valid(l):
			l.queue_free()
	if is_instance_valid(_self):
		_self.clear()


static func _show_in_portions(progress: Callable) -> void:
	var tree: SceneTree = _self.get_tree()
	var parts: Array[Node3D] = []
	for c: Node in _self.get_parent().get_children():
		if c is RoadTrack:                        # by far the most materials, so piece by piece
			for d: Node in c.get_children():
				if d is Scenery:
					parts.append_array(_shown(d.get_children()))
				else:
					parts.append_array(_shown([d]))
		elif c != _self:
			parts.append_array(_shown([c]))
	for n: Node3D in parts:
		n.visible = false
	var each: int = ceili(parts.size() / float(STEPS - 2))
	for step: int in range(2, STEPS + 1):
		progress.call(step, STEPS)
		await tree.process_frame                  # the new text is on screen before the work starts
		for n: Variant in parts.slice((step - 2) * each, (step - 1) * each):
			if is_instance_valid(n):
				n.visible = true
		await tree.process_frame


static func _shown(nodes: Array) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for n: Node in nodes:
		if n is VisualInstance3D or n is BikeBase or n is Traffic or n.get_class() == "Node3D":
			if (n as Node3D).visible and not n is Light3D:
				out.append(n)
	return out


## Thumbnail copies of every vehicle model and the traffic paint. Vehicles that are far away at the start would
## otherwise compile their shaders mid-race. Empty when the scene has no Traffic.
func _traffic_stand_ins() -> Node3D:
	var root := Node3D.new()
	var traffic: Traffic = null
	for c: Node in get_parent().get_children():
		if c is Traffic:
			traffic = c
	if traffic == null:
		return root
	var paint: Material = Traffic.VehicleLook._paint(Traffic.PAINTS[0], 0.3)
	for kind: String in traffic.kinds_here():
		for tail: String in ["", "_lod1", "_lod2"]:
			var path: String = "%s/%s%s.glb" % [Traffic.MODEL_DIR, kind, tail]
			if not ResourceLoader.exists(path):
				continue
			var n := (load(path) as PackedScene).instantiate() as Node3D
			if n == null:
				continue
			n.scale = Vector3.ONE * 0.02
			root.add_child(n)
			for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
				for i: int in m.mesh.get_surface_count():
					var own: Material = m.mesh.surface_get_material(i)
					if own != null and own.resource_name.begins_with("Paint"):
						m.set_surface_override_material(i, paint)
	return root


## Removes marks and stops everything in flight (call between races).
func clear() -> void:
	for s: GPUParticles3D in _systems.values():
		s.restart()
		s.emitting = false
	_skid_last.clear()
	for i: int in SKID_MAX:
		_skid_mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
	for d: Decal in _decals:
		d.visible = false


static func _usable() -> bool:
	if is_instance_valid(_self) and _self.is_inside_tree():
		return true
	if not _warned.has(&"_attach"):
		_warned[&"_attach"] = true
		push_warning("Fx.attach(parent) has not been called; effects are off")
	return false


static func _shader_mat(shader: String, params: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/%s.gdshader" % shader)
	for k: String in params:
		m.set_shader_parameter(k, params[k])
	m.set_shader_parameter("noise_tex", load("res://assets/shaders/fx_noise.png"))
	return m


func _ready() -> void:
	_rng.randomize()
	for kind: StringName in KINDS:
		_systems[kind] = _make_system(KINDS[kind])
	_make_skids()
	var tex: Texture2D = load("res://assets/shaders/fx_scrape.png")
	for i: int in DECAL_MAX:
		var d := Decal.new()
		d.texture_albedo = tex
		d.upper_fade = 0.1
		d.lower_fade = 0.1
		d.normal_fade = 0.5
		d.distance_fade_enabled = true
		d.distance_fade_begin = 50.0
		d.distance_fade_length = 20.0
		d.visible = false
		add_child(d)
		_decals.append(d)
	for i: int in FLASH_MAX:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.68, 0.36)
		l.omni_range = 7.0
		l.light_energy = 0.0
		l.visible = false
		add_child(l)
		_flashes.append(l)


func _exit_tree() -> void:
	if _self == self:
		_self = null
		_shade_mat = null
		_shade_mesh = null


func _process(delta: float) -> void:
	_clock += delta
	_skid_mat.set_shader_parameter("now", _clock)
	for l: OmniLight3D in _flashes:
		if l.visible:
			l.light_energy *= exp(-delta * 16.0)
			l.visible = l.light_energy > 0.02
	_ground_shades()
	if wet_ground:
		_lamp_reflections()


## The patch under a bike stays on the road when the bike leaves it: the gap between the two shows the height.
func _ground_shades() -> void:
	for d: Node in get_tree().get_nodes_in_group(&"fx_shades"):
		var b := d.get_parent() as BikeBase
		if b == null:
			continue
		var up: float = maxf(b.h, 0.0)
		if absf(up - float(d.get_meta(&"up", 0.0))) > 0.01:
			d.set_meta(&"up", up)
			(d as Node3D).position.y = -up
			var foot: Vector4 = d.get_meta(&"foot")
			foot.w = up
			(d as MeshInstance3D).set_instance_shader_parameter(&"foot", foot)


## Hands the lamps of the nearest bikes and cars to the wet road, which draws their long reflections.
func _lamp_reflections() -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	var race: Node = get_parent()
	var track: RoadTrack = race.get("track") as RoadTrack
	if cam == null or track == null or track._road_mat == null or not race.get("player") is BikeBase:
		return
	var at: float = (race.get("player") as BikeBase).s - 7.0
	var found: Array[Vector4] = [] # metres right, metres along the road, height, + red / - white strength
	for b: BikeBase in race.get("bikes"):
		if b.s > at and b.s < at + 90.0 and not b.rider_is_off():
			found.append(Vector4(b.x, b.s - 0.9, 0.75 + b.h, 1.0 + b.brake * 1.5))
	var traffic := race.get("traffic") as Traffic
	if traffic != null:
		for v: Traffic.Vehicle in traffic.between(at, at + 140.0):
			if v.across == 0:
				var red: float = (2.0 if v.braking else 1.0) if v.dir > 0 else -1.0
				for side: float in [-0.36, 0.36]:
					found.append(Vector4(v.x + side * v.half_wid * 2.0, v.s - v.half_len, 0.8, red))
	found.sort_custom(func(a: Vector4, b: Vector4) -> bool: return a.y < b.y)
	found.resize(mini(found.size(), 12))
	track._road_mat.set_shader_parameter("tail_count", found.size())
	found.resize(12)
	track._road_mat.set_shader_parameter("tails", found)


func _make_system(k: Dictionary) -> GPUParticles3D:
	var s := GPUParticles3D.new()
	var smoky: bool = k["draw"] == "fx_smoke"
	s.amount = k["amount"]
	s.lifetime = k["life"]
	s.emitting = false
	s.local_coords = false
	s.fixed_fps = 0
	s.draw_order = GPUParticles3D.DRAW_ORDER_VIEW_DEPTH if smoky else GPUParticles3D.DRAW_ORDER_INDEX
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	s.custom_aabb = AABB(Vector3.ONE * -20000.0, Vector3.ONE * 40000.0) # never culled; idle systems skip simulation
	s.process_material = _shader_mat("fx_particles", k["process"])
	var m: ShaderMaterial = _shader_mat(k["draw"], k.get("mat", {}))
	if smoky:
		m.set_shader_parameter("atlas", load("res://assets/shaders/fx_smoke.png"))
	s.draw_pass_1 = _chip_mesh() if k["draw"] == "fx_chip" else QuadMesh.new()
	s.material_override = m
	add_child(s)
	return s


## An irregular shard, so debris never reads as cubes.
static func _chip_mesh() -> ArrayMesh:
	var p: Array[Vector3] = [Vector3(-0.5, -0.2, -0.3), Vector3(0.45, -0.25, -0.42), Vector3(0.2, -0.15, 0.5),
		Vector3(-0.28, 0.22, -0.1), Vector3(0.3, 0.12, -0.05), Vector3(-0.35, -0.05, 0.38)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for f: Array in [[0, 1, 3], [1, 4, 3], [1, 2, 4], [2, 5, 3], [2, 3, 4], [5, 0, 3], [0, 5, 2], [0, 2, 1]]:
		for i: int in f:
			st.add_vertex(p[i])
	st.generate_normals()
	return st.commit()


func _emit(kind: StringName, pos: Vector3, normal: Vector3, strength: float, velocity: Vector3, color: Color) -> void:
	if wet_ground and kind == &"dust":
		kind = &"spray"
		color = NO_COLOR
	var k: Dictionary = KINDS[kind]
	var s: GPUParticles3D = _systems[kind]
	var st: float = clampf(strength, 0.0, 1.5)
	var want: float = float(k["count"]) * st
	var n: int = int(want) + (1 if _rng.randf() < want - floorf(want) else 0)
	var col: Color = color if color.a > 0.0 else k.get("color", Color.WHITE)
	col.a = clampf(0.45 + 0.55 * st, 0.0, 1.0)
	var spread: float = k["spread"]
	var speed: float = float(k["speed"]) * (0.5 + 0.5 * st)
	const FLAGS: int = GPUParticles3D.EMIT_FLAG_POSITION | GPUParticles3D.EMIT_FLAG_VELOCITY | GPUParticles3D.EMIT_FLAG_COLOR | GPUParticles3D.EMIT_FLAG_CUSTOM
	var dt: float = minf(get_process_delta_time(), 0.033)
	for i: int in n:
		var rnd := Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn()).normalized()
		var dir: Vector3 = (normal * (1.0 - spread * 0.5) + rnd * spread).normalized()
		if dir.dot(normal) < 0.0:
			dir = dir.bounce(normal)
		var v: Vector3 = dir * speed * _rng.randf_range(0.3, 1.25) + velocity * float(k["inherit"]) * _rng.randf_range(0.6, 1.2)
		# Spread along this frame's travel so fast bikes leave a trail, not a string of beads.
		var p: Vector3 = pos + rnd * 0.05 - velocity * dt * _rng.randf()
		var custom := Color(_rng.randf_range(1.0 - float(k["life_var"]), 1.0), pos.y, _rng.randf(), _rng.randf_range(0.7, 1.3))
		s.emit_particle(Transform3D(Basis.IDENTITY, p), v, col, custom, FLAGS)
	if k.has("light") and st > 0.25:
		var l: OmniLight3D = _flashes[_flash_next]
		_flash_next = (_flash_next + 1) % FLASH_MAX
		l.global_position = pos + normal * 0.35
		l.light_energy = float(k["light"]) * st
		l.visible = true


func _make_skids() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
		st.set_normal(Vector3.UP)
		st.set_uv(v)
		st.add_vertex(Vector3(v.x - 0.5, 0.0, 0.5 - v.y)) # UV.y = 1 at the newest end (-Z)
	_skid_mm = MultiMesh.new()
	_skid_mm.transform_format = MultiMesh.TRANSFORM_3D
	_skid_mm.use_custom_data = true
	_skid_mm.mesh = st.commit()
	_skid_mm.instance_count = SKID_MAX
	_skid_mm.custom_aabb = AABB(Vector3.ONE * -20000.0, Vector3.ONE * 40000.0)
	_skid_mat = _shader_mat("fx_skid", {})
	var node := MultiMeshInstance3D.new()
	node.multimesh = _skid_mm
	node.material_override = _skid_mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	for i: int in SKID_MAX:
		_skid_mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))


func _skid(id: int, pos: Vector3, normal: Vector3, width: float, strength: float, soft: bool) -> void:
	var last: Dictionary = _skid_last.get(id, {})
	if last.is_empty() or _clock - float(last["time"]) > 0.25 or pos.distance_squared_to(last["pos"]) > 36.0:
		_skid_last[id] = {"pos": pos, "strength": 0.0, "time": _clock}
		return
	var from: Vector3 = last["pos"]
	var seg: Vector3 = pos - from
	var length: float = seg.length()
	if length < 0.35:
		last["time"] = _clock
		return
	var z: Vector3 = -seg / length
	var x: Vector3 = normal.cross(z).normalized()
	var y: Vector3 = z.cross(x)
	var s: float = clampf(strength, 0.0, 1.0)
	var b := Basis(x * width, y, z * (length + 0.02))
	_skid_mm.set_instance_transform(_skid_next, Transform3D(b, (pos + from) * 0.5 + normal * 0.012))
	_skid_mm.set_instance_custom_data(_skid_next, Color(s, _clock, clampf(float(last["strength"]) / maxf(s, 0.01), 0.0, 1.0), (2.0 if soft else 0.0) + _rng.randf() * 0.4))
	_skid_next = (_skid_next + 1) % SKID_MAX
	_skid_last[id] = {"pos": pos, "strength": s, "time": _clock}


func _scrape(pos: Vector3, normal: Vector3, along: Vector3, length: float, strength: float) -> void:
	var z: Vector3 = (along - normal * along.dot(normal)).normalized()
	if z.length_squared() < 0.5:
		return
	var d: Decal = _decals[_decal_next]
	_decal_next = (_decal_next + 1) % DECAL_MAX
	d.global_transform = Transform3D(Basis(normal.cross(z).normalized(), normal, z), pos)
	d.size = Vector3(0.7, 0.4, length)
	d.modulate = Color(1, 1, 1, clampf(strength, 0.0, 1.0))
	d.visible = true
