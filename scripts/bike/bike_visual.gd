class_name BikeVisual
extends Node3D
## Looks after everything you see of a bike and its rider: model loading (km_* GLB or the
## procedural fallback), livery, wheels, suspension, IK riding pose, attacks, crash and run.
## Reads BikeBase only, never writes to it.

const BIKE_DIR := "res://assets/models/bikes/"
const RIDER_DIR := "res://assets/models/riders/"
const FX := "res://assets/shaders/fx_"
const PARTS: Array[String] = ["Body", "Fork", "WheelF", "WheelR", "LightHead", "LightBrake"]
const ANCHORS: Array[String] = ["GripL", "GripR", "PegL", "PegR", "Seat"]
const SPRUNG: Array[String] = ["Slider", "Swing", "Shock"]     ## optional, move with the wheels; see tools/modeling/split_sprung.py
const MARKERS: Array[String] = ["SeatTop", "TailRail", "TailRailL", "TailRailR"]    ## optional
## Paint, accent, leather, leather accent, helmet.
const LIVERIES := {
	"": ["b3261e", "f2efe6", "141416", "b3261e", "f2efe6"],
	"Lorry Mani": ["3a4a34", "d8c48a", "2a211a", "6b4a2c", "3a4a34"],
	"Current Kala": ["e8c21a", "17181c", "17181c", "e8c21a", "e8c21a"],
	"Soda Kathir": ["2f6f8f", "e2672a", "202a33", "2f6f8f", "e2672a"],
	"Nila Vaani": ["ece7dc", "7a2e5d", "3a1d30", "ece7dc", "7a2e5d"],
	"Periya Ponni": ["6e1f1c", "c9a45c", "1b1615", "6e1f1c", "1b1615"],
	"Kanakku Master": ["8b9299", "20344f", "20344f", "aab0b6", "8b9299"],
	"Idi Yazhini": ["1f8f6b", "101312", "101312", "1f8f6b", "d9e6df"],
}
## Body, paint_primary, paint_secondary and other materials per shop bike, from docs/BIKE_LOOKS.md.
const LOOKS := {
	"theni": ["km_scooter", "8ebea1", "eee5cb", {"seat": "3a2a20"}],
	"kaalai": ["km_commuter", "1f4fa8", "e8a01c", {}],
	"kaapi": ["km_cafe", "4a2a1b", "eadfc8", {"seat": "8a5230"}],
	"ditchdog": ["km_classic", "8a9a5b", "e6dfcf", {"seat": "4a3222"}],
	"pinwheel": ["km_naked", "d9a11e", "16181b", {}],
	"plainsman": ["km_classic", "b5532f", "e6dfcf", {"seat": "5a3a24"}],
	"bellwether": ["km_cruiser", "40566f", "111214", {"chrome": "2a2b2e"}],
	"mudlark": ["km_adventure", "4f7f8c", "22262a", {}],
	"lightkeeper": ["km_adventure", "e6dfcf", "7a1f24", {"seat": "3b2a20"}],
	"hairpin": ["km_sport", "c43d4b", "f0ece2", {}],
	"nightjar": ["km_sport", "6a5a96", "0d0d10", {"metal": "3a3a40"}],
	"suzhal": ["km_suzhal", "b8400f", "2b2e33", {}],
}
## Forward lean of the back when upright and tucked in, and how far the toes point down.
const STANCE := {"km_naked": Vector3(0.40, 1.20, 0.18), "km_sport": Vector3(0.68, 1.42, 0.24),
	"km_cruiser": Vector3(0.06, 0.46, -0.45), "km_adventure": Vector3(0.16, 0.86, 0.10),
	"km_suzhal": Vector3(0.46, 1.24, 0.20), "km_classic": Vector3(0.18, 0.66, 0.04),
	"km_commuter": Vector3(0.14, 0.66, 0.06), "km_cafe": Vector3(0.54, 1.30, 0.22), "km_scooter": Vector3(0.10, 0.50, 0.0)}
## How far he climbs off to the inside of a fast bend, and which way each body's right grip points.
const HANG := {"km_naked": 0.85, "km_sport": 1.0, "km_cruiser": 0.35, "km_adventure": 0.6, "km_suzhal": 0.9, "km_classic": 0.50,
	"km_commuter": 0.6, "km_cafe": 0.75, "km_scooter": 0.28}
const GRIP_OUT := {"km_naked": Vector3(0.130, -0.010, 0.050), "km_sport": Vector3(0.118, -0.022, 0.045),
	"km_cruiser": Vector3(0.115, -0.014, 0.075), "km_adventure": Vector3(0.130, -0.008, 0.050),
	"km_suzhal": Vector3(0.130, -0.008, 0.052), "km_classic": Vector3(0.130, -0.003, 0.066),
	"km_commuter": Vector3(0.130, -0.004, 0.047), "km_cafe": Vector3(0.122, -0.016, 0.045), "km_scooter": Vector3(0.130, -0.002, 0.0275)}
## How far his hips slide back when he tucks in, metres; 0.15 where nothing is said.
const SLIDE := {"km_cruiser": 0.03, "km_commuter": 0.11, "km_cafe": 0.10, "km_scooter": 0.05}
const SCOOTER := "km_scooter"           ## feet flat on a board, knees together, and he steps through the middle
## Windup, active, cooldown: same clock as Combat.MOVES. Rivals wind up for at least RIVAL_WINDUP.
const SWING := {"punch": Vector3(0.10, 0.12, 0.35), "kick": Vector3(0.18, 0.12, 0.60),
	"pipe": Vector3(0.22, 0.15, 0.70), "chain": Vector3(0.22, 0.15, 0.70)}
const RIVAL_WINDUP := 0.45
const AXLE_Z := Vector2(0.72, 0.69)      ## front and rear axle distance from the middle
const AXLES := {"km_commuter": Vector2(0.685, 0.675), "km_cafe": Vector2(0.705, 0.695), "km_scooter": Vector2(0.665, 0.655)}
const TYRE := {"km_scooter": 0.236}     ## metres, for the spin; 0.31 for all others
const LOD_AT: Array[float] = [14.0, 45.0]   ## metres
const SHOCK_LONG := 0.307               ## metres between the mounts of the visible rear springs
const LINKS := 22
const LINK_GAP := 0.040
const OffBike := preload("res://scripts/bike/off_bike_pose.gd")

static var _mats: Dictionary = {}
static var _scenes: Dictionary = {}

var bike: BikeBase
var feel: GFeel                   ## the forces on it, see g_feel.gd
var using_glb_bike := false
var using_glb_rider := false
var damage := BikeDamage.new()    ## what crashes did to the look of the bike
var rider_root: Node3D
var _drawn_state := -1
var flag_mount: Node3D           ## at the tail beside the seat; also findable as "FlagMount"

var _lean: Node3D                 # rolls about the tyre contact line
var _tilt: Node3D                 # wheelies, stoppies, flight
var _sprung: Node3D               # moves on the suspension
var _node: Dictionary = {}        # part name -> Node3D
var _rest: Dictionary = {}        # part name -> rest Transform3D (local)
var _anchor: Dictionary = {}      # anchor name -> Node3D
var _seg: Dictionary = {}         # segment name -> MeshInstance3D
var _sport := true
var _model := ""                  # km_* body in use, "" for the built-in bike
var _axle := AXLE_Z
var _paint := Color.WHITE
var _brake_mats: Array[MeshInstance3D] = []
var _spot: SpotLight3D
var _headlight := false

var _spin := 0.0
var _heave := 0.0
var _seat_y := 0.0             # height of the saddle a moment ago
var _hip_y := 0.0              # his hips: their own weight on bent legs, a moment behind the bike
var _hip_v := 0.0
var _bow := 0.0                # chest, metres it sinks toward the bars after the hips
var _bow_v := 0.0
var _nod := 0.0                # the head goes last
var _given := Vector3.ZERO     # hips up, back and head bend the absorbing has put into _pose
var _lying := 0.0
var _ride_ready := false            # _pose holds a riding pose
var _clock := 0.0
var _bars := 0.0                  # drawn handlebar angle

var _pose := Pose.new()
var _want := Pose.new()
var _fresh := true
var _last_root := Transform3D.IDENTITY
var _off := OffBike.new()         # every pose away from the saddle
var _body: OffBike.Body           # last drawn pose while off the bike or blending back, in _last_root
var _from: OffBike.Body           # pose being blended out: in rider space, or in the world
var _from_world := false
var _mix := 0.0                   # 1 .. 0 share of _from
var _mix_len := 0.25
var _from_turn := Quaternion.IDENTITY   ## body turn since _from while he is thrown, kept past half a turn
var _lift := 0.0                   # see _rest_on_road()
var _limb_now: Dictionary = {}    # limb -> [upper bone seen from the body, lower bone seen from the upper]
var _limb_was: Dictionary = {}    # the same as last drawn
var _drawn_off := false           ## he was away from the saddle when last drawn
var _joint: Dictionary = {}       # segment name -> Transform3D in rider space

# Body measurements; replaced by the skeleton's own when a GLB rider is used.
var _arm := BikeMeshes.ARM
var _leg := BikeMeshes.LEG
var _shoulder := Vector3(BikeMeshes.SHOULDER, 0.47, 0.0)
var _hip := Vector3(BikeMeshes.HIP, -0.02, 0.0)
var _neck := Vector3(0, 0.508, -0.012)
var _skel: Skeleton3D
var _bones: Dictionary = {}       # segment name -> bone index
var _bone_rest: Dictionary = {}   # segment name -> Array[rest swing basis inverse, rest basis]
var _spine: Array[int] = []
var _fingers: Array = [[], []]    # per hand: [bone, open rotation, closed rotation]
var _curled: Array[float] = [-1.0, -1.0]
var _bends: Dictionary = {}       # limb -> where its elbow or knee points, seen from the body
var _step_dt := 0.0
var _seated := 0.0                # 1 in the saddle, fades within a moment of leaving it
var _hang := 0.0                  # -1 .. 1, off the inside of the saddle
var _tuck := 0.0                  # 0 upright .. 1 flat behind the clocks
var _sit := 0.0                   # sat up against the brakes
var _hold: Array[float] = [0.0, 0.0]   ## how firmly each hand is on its grip
var _hand_to: Array[Basis] = [Basis.IDENTITY, Basis.IDENTITY]   ## turn of the gripping hand from its rest, rider space
var _wrist: Array[Quaternion] = [Quaternion.IDENTITY, Quaternion.IDENTITY]   ## bend of the wrist while it holds
var _busy := -1                   # the arm that is swinging at somebody
var _palm: Array = []             # per hand: [rest frame of the palm inverse, wrist to knuckles]
var _bend_done: Dictionary = {}

var _pipe: MeshInstance3D
var _chain: MultiMeshInstance3D
var _cp := PackedVector3Array()
var _cq := PackedVector3Array()


const JOINT_SPEED := deg_to_rad(1300.0)   ## fastest a limb turns away from the saddle


class Pose:
	var pelvis := Vector3(0, 0.93, 0)
	var pitch := 0.0              ## torso forward lean
	var roll := 0.0               ## torso to the right
	var yaw := 0.0
	var tilt := 0.45              ## share of pitch taken by the pelvis
	var head_pitch := 0.0
	var head_yaw := 0.0
	var head_roll := 0.0
	var hand: Array[Vector3] = [Vector3(-0.22, 0.85, 0), Vector3(0.22, 0.85, 0)]   ## wrists
	var foot: Array[Vector3] = [Vector3(-0.11, 0.09, 0), Vector3(0.11, 0.09, 0)]   ## ankles
	var elbow: Array[Vector3] = [Vector3(-0.4, -0.2, 1), Vector3(0.4, -0.2, 1)]
	var knee: Array[Vector3] = [Vector3(-0.1, 0, -1), Vector3(0.1, 0, -1)]
	var toe: Array[float] = [0.0, 0.0]          ## + points the toes down
	var sole: Array[float] = [0.0, 0.0]         ## 1 = foot follows the shin (kick)
	var free := false                           ## away from the saddle: feet turn as in foot_q
	var foot_q: Array[Quaternion] = [Quaternion.IDENTITY, Quaternion.IDENTITY]
	var flat: Array[float] = [0.0, 0.0]         ## 1 = palm on the ground
	var curl: Array[float] = [1.0, 1.0]         ## fingers: 1 = round the grip

	func toward(o: Pose, k: float) -> void:
		pelvis = pelvis.lerp(o.pelvis, k)
		pitch = lerpf(pitch, o.pitch, k)
		roll = lerpf(roll, o.roll, k)
		yaw = lerpf(yaw, o.yaw, k)
		tilt = lerpf(tilt, o.tilt, k)
		head_pitch = lerpf(head_pitch, o.head_pitch, k)
		head_yaw = lerpf(head_yaw, o.head_yaw, k)
		head_roll = lerpf(head_roll, o.head_roll, k)
		for i in 2:
			hand[i] = hand[i].lerp(o.hand[i], k)
			foot[i] = foot[i].lerp(o.foot[i], k)
			elbow[i] = elbow[i].lerp(o.elbow[i], k)
			knee[i] = knee[i].lerp(o.knee[i], k)
			toe[i] = lerpf(toe[i], o.toe[i], k)
			sole[i] = lerpf(sole[i], o.sole[i], k)


## ---- building -----------------------------------------------------------------------------

func setup(p_bike: BikeBase) -> void:
	if bike == null:
		p_bike.state_changed.connect(_on_state)
	bike = p_bike
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_node.clear(); _rest.clear(); _anchor.clear(); _seg.clear(); _brake_mats.clear()
	_skel = null
	_spot = null               # the old one is already queued for deletion
	_fresh = true
	_sport = String(bike.stats.get("engine", "twin")) != "twin"
	_lean = _child(self, "Lean")
	_tilt = _child(_lean, "Tilt")
	_sprung = _child(_tilt, "Sprung")
	_build_bike()
	_build_rider()
	_off.measure(_arm, _leg, _shoulder, _hip, _neck)
	_build_weapons()
	damage.build(self)
	set_headlight(_headlight or _is_night())


## The bike looks new again. Also happens by itself when bike_health goes back to 100.
func reset_damage() -> void:
	damage.reset()


func _is_night() -> bool:
	if bike.track == null:
		return false
	var venue: Variant = bike.track.get("venue")
	return venue is Dictionary and not (venue as Dictionary).is_empty() and Graphics.is_night(venue)


## The livery used for a rider name; the player's bike takes its shop colour.
func livery() -> Array[Color]:
	var out: Array[Color] = []
	for c: String in LIVERIES.get(bike.rider_name, LIVERIES[""]):
		out.append(Color(c))
	if not LIVERIES.has(bike.rider_name) and bike.stats.has("color"):
		out[0] = Color(String(bike.stats["color"]))
		out[3] = out[0]
	var look: Array = LOOKS.get(String(bike.stats.get("id", "")), [])
	if not look.is_empty():
		out[0] = Color(String(look[1]))
		out[1] = Color(String(look[2]))
	return out


func set_headlight(on: bool) -> void:
	_headlight = on
	if _spot == null or not is_instance_valid(_spot):
		if not on:
			return
		_spot = SpotLight3D.new()
		_spot.spot_range = 70.0
		_spot.spot_angle = 26.0
		_spot.spot_attenuation = 0.6             # as bright far ahead, softer close by: a white truck must not bleach
		_spot.light_color = Color(1.0, 0.95, 0.86)
		_spot.position = Vector3(0, 0.86, -0.90)
		_spot.rotation.x = -0.05
		_spot.distance_fade_enabled = true       # distant rivals keep only the lit lens
		_spot.distance_fade_begin = 90.0
		_spot.distance_fade_length = 30.0
		if bike.is_player: # a pool on the road only: a lamp this bright would bleach the cars ahead
			var pool := SpotLight3D.new()
			pool.light_cull_mask = RoadTrack.ROAD_LAYER
			pool.spot_range = 75.0
			pool.spot_angle = 42.0
			pool.spot_angle_attenuation = 2.2
			pool.spot_attenuation = 0.0
			pool.light_specular = 0.2
			pool.light_volumetric_fog_energy = 0.0       # only Ultra has this fog: the lamp would fill the street with it
			pool.light_color = _spot.light_color
			pool.rotation.x = -0.02
			_spot.add_child(pool)
		_sprung.add_child(_spot)
	# Rivals ride on in the dark; the player keeps a weak beam, or a night race could not be finished.
	_spot.visible = on and (not damage.lamp_broken or bike.is_player)
	_spot.light_energy = (0.85 if damage.lamp_broken else 2.2) * (1.0 if bike.is_player else 0.6)
	for pool: SpotLight3D in _spot.get_children():
		pool.light_energy = 5.0 if damage.lamp_broken else 26.0
	if _node.has("LightHead"):
		for mi in _meshes(_node["LightHead"]):
			mi.set_instance_shader_parameter("lamp_on", (0.25 if on and bike.is_player else 0.0) if damage.lamp_broken else (1.0 if on else 0.18))


func _child(parent: Node, n: String) -> Node3D:
	var c := Node3D.new()
	c.name = n
	parent.add_child(c)
	return c


func _build_bike() -> void:
	var id := String(bike.stats.get("id", ""))
	var scene := _find_glb(BIKE_DIR, [LOOKS[id][0] if LOOKS.has(id) else id, "km_naked"], 0)
	using_glb_bike = false
	_model = ""
	_axle = AXLE_Z
	if scene != null:
		var root := scene.instantiate() as Node3D
		var found := {}
		for n in PARTS + SPRUNG + ANCHORS + MARKERS:
			var hit := root.find_child(n, true, false)
			if hit is Node3D:
				found[n] = hit
		if found.has("Body") and found.has("WheelF") and found.has("WheelR") and found.has("Seat"):
			using_glb_bike = true
			_model = scene.resource_path.get_file().get_basename()
			_axle = AXLES.get(_model, AXLE_Z)
			_sprung.add_child(root)
			for n: String in found:
				if n in PARTS or n in SPRUNG:
					_node[n] = found[n]
				else:
					_anchor[n] = found[n]
			_add_lods(scene.resource_path)
		else:
			push_warning("BikeVisual: %s lacks the expected nodes, using the built-in bike" % scene.resource_path)
			root.free()
	if not using_glb_bike:
		var parts := BikeMeshes.bike(String(bike.stats.get("engine", "twin")))
		var fork := _child(_sprung, "ForkPivot")
		fork.transform = parts["fork_xf"]
		var inv: Transform3D = (parts["fork_xf"] as Transform3D).affine_inverse()
		for n in PARTS:
			var mi := MeshInstance3D.new()
			mi.name = n
			mi.mesh = parts[n]
			if n == "Fork":
				fork.add_child(mi)
			elif n == "WheelF":
				fork.add_child(mi)
				mi.transform = inv * Transform3D(Basis.IDENTITY, BikeMeshes.AXLE_F)
			elif n == "LightHead" and not _sport:
				fork.add_child(mi)
				mi.transform = inv
			else:
				_sprung.add_child(mi)
				if n == "WheelR":
					mi.position = BikeMeshes.AXLE_R
			_node[n] = mi
		_node["Fork"] = fork
		var spots: Dictionary = parts["anchors"]
		for n in ANCHORS:
			var a := _child(fork if n.begins_with("Grip") else _sprung, n)
			a.transform = Transform3D(Basis.IDENTITY, spots[n])
			if n.begins_with("Grip"):
				a.transform = inv * a.transform
			_anchor[n] = a
	# A km_* model may bring its own FlagMount; otherwise it sits left of the seat's tail.
	flag_mount = _sprung.find_child("FlagMount", true, false) as Node3D
	if flag_mount == null:
		flag_mount = _child(_sprung, "FlagMount")
		var seat := _sprung.global_transform.affine_inverse() * (_anchor["Seat"] as Node3D).global_position if is_inside_tree() \
			else (_anchor["Seat"] as Node3D).position
		flag_mount.position = seat + Vector3(-0.115, 0.06 if _sport else -0.02, 0.42)
	for n: String in _node:
		_rest[n] = (_node[n] as Node3D).transform
	_apply_livery(_sprung, LOOKS.get(id, ["", "", "", {}])[3] if using_glb_bike else {})
	if _node.has("LightBrake"):
		_brake_mats = _meshes(_node["LightBrake"])
	NumberPlates.hang(self)


## Hangs the _lod1/_lod2 meshes of a km_* bike under the matching parts, switched by distance.
func _add_lods(path: String) -> void:
	var levels: Array[Dictionary] = []
	for i in [1, 2]:
		var file := path.replace(".glb", "_lod%d.glb" % i)
		if not ResourceLoader.exists(file):
			break
		var root := _scene(file).instantiate()
		var meshes := {}
		for n in PARTS + SPRUNG:
			var hit := root.find_child(n, true, false) as MeshInstance3D
			if hit != null:
				meshes[n] = hit.mesh
		root.free()
		if meshes.has("Body"):
			levels.append(meshes)
	if levels.is_empty():
		return
	for n in PARTS + SPRUNG:
		var near := _node.get(n) as MeshInstance3D
		if near == null:
			continue
		var last := near
		for i in levels.size():
			if not levels[i].has(n):
				if n in SPRUNG:        # further out it is one piece with the frame again
					last.visibility_range_end = LOD_AT[i]
					last.visibility_range_end_margin = 1.0
					break
				continue
			var far := MeshInstance3D.new()
			far.name = "%sLod%d" % [n, i + 1]
			far.mesh = levels[i][n]
			far.visibility_range_begin = LOD_AT[i]
			far.visibility_range_begin_margin = 1.0
			last.visibility_range_end = LOD_AT[i]
			last.visibility_range_end_margin = 1.0
			near.add_child(far)
			last = far


func _build_rider() -> void:
	rider_root = _child(self, "Rider")
	rider_root.top_level = true
	using_glb_rider = false
	var scene := _find_glb(RIDER_DIR, ["km_rider_" + str(Rival.person(bike.rider_name)["body"])], 0)     # whole name: "female" holds "male"
	if scene != null:
		var root := scene.instantiate() as Node3D
		rider_root.add_child(root)
		if _bind_skeleton(root):
			_bind_fingers(root)
			using_glb_rider = true
			_apply_livery(rider_root, {}, 0.05)
			return
		push_warning("BikeVisual: no usable skeleton in %s, using the built-in rider" % scene.resource_path)
		rider_root.remove_child(root)
		root.queue_free()
	var parts := BikeMeshes.rider()
	for n: String in ["pelvis", "chest", "head"]:
		_add_seg(n, parts[n])
	for i in 2:
		for n: String in ["upper_arm", "forearm", "thigh", "shin", "foot"]:
			_add_seg(n + str(i), parts[n])
	_apply_livery(rider_root)


func _add_seg(n: String, mesh: Mesh) -> void:
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = mesh
	rider_root.add_child(mi)
	_seg[n] = mi


func _build_weapons() -> void:
	var parts := BikeMeshes.rider()
	_pipe = MeshInstance3D.new()
	_pipe.mesh = parts["pipe"]
	_pipe.visible = false
	rider_root.add_child(_pipe)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = parts["link"]
	mm.instance_count = LINKS
	_chain = MultiMeshInstance3D.new()
	_chain.multimesh = mm
	_chain.visible = false
	_chain.material_override = _material("weapon", livery())
	rider_root.add_child(_chain)
	_pipe.material_override = null
	for i in _pipe.mesh.get_surface_count():
		_pipe.set_surface_override_material(i, _material((_pipe.mesh as ArrayMesh).surface_get_name(i), livery()))
	_cp.resize(LINKS)
	_cq.resize(LINKS)


static func _meshes(n: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		out.append_array(_meshes(c))
	return out


## Picks a km_*.glb whose name contains one of the wanted words, else one by index. Cached.
static func _find_glb(dir: String, words: Array, pick: int) -> PackedScene:
	if not _scenes.has(dir):
		var names: Array[String] = []
		var d := DirAccess.open(dir)
		if d != null:
			for f in d.get_files():
				var base := f.trim_suffix(".remap").trim_suffix(".import")
				if base.begins_with("km_") and base.get_extension() == "glb" and not base.to_lower().contains("lod") \
						and not names.has(base) and ResourceLoader.exists(dir + base):
					names.append(base)
		names.sort()
		_scenes[dir] = names
	var list: Array = _scenes[dir]
	if list.is_empty():
		return null
	var choice: String = list[pick % list.size()]
	for w: String in words:
		if w == "":
			continue
		var hit := list.filter(func(n: String) -> bool: return n.to_lower().contains(w.to_lower()))
		if not hit.is_empty():
			choice = hit[0]
			break
	return _scene(dir + choice)


## Loaded scenes are kept, so eight bikes load each model once.
static func _scene(path: String) -> PackedScene:
	if not _scenes.has(path):
		_scenes[path] = load(path) as PackedScene
	return _scenes[path]


## ---- materials ------------------------------------------------------------------------------

func _apply_livery(root: Node, own_colours := {}, grime := 0.25) -> void:
	var colours := livery()
	for mi in _meshes(root):
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var n := ""
			if mi.mesh is ArrayMesh:
				n = (mi.mesh as ArrayMesh).surface_get_name(i)
			var own := mi.mesh.surface_get_material(i)
			if own != null and own.resource_name != "":
				n = own.resource_name
			var mat := _material(n, colours, own, grime)
			if own_colours.has(n) and own is BaseMaterial3D:
				mat = _tinted(own, Color(String(own_colours[n])), 0.35 if n == "chrome" else -1.0)
			if mat != null:
				mi.set_surface_override_material(i, mat)


## Shared materials by name. A GLB keeps its own textured material for names not listed here.
static func _material(n: String, col: Array[Color], own: Material = null, grime := 0.25) -> Material:
	var m := n.to_lower()
	var tint := Color.BLACK
	if m.contains("paint_primary"):
		m = "paint"; tint = col[0]
	elif m.contains("paint_secondary"):
		m = "paint"; tint = col[1]
	elif m.contains("helmet_accent"):
		m = "paint"; tint = col[3]
	elif m.contains("helmet"):
		m = "paint"; tint = col[4]
	elif m.contains("leather_accent"):
		m = "leather"; tint = col[3]
	elif m.contains("leather_white"):
		m = "leather"; tint = Color("d8d4c8")
	elif m.contains("leather"):
		m = "leather"; tint = col[2]
	else:
		for known: String in ["visor", "glass", "light_head", "light_brake", "chrome", "rubber", "seat"]:
			if m.contains(known):
				m = known
				break
	var key := m + tint.to_html()
	if not m.begins_with("light_") and own is BaseMaterial3D \
			and ((own as BaseMaterial3D).albedo_texture != null or (own as BaseMaterial3D).vertex_color_use_as_albedo):
		# Textured model: keep its maps and tint only the coloured parts.
		if tint == Color.BLACK:
			return null
		if m == "leather":
			return _suit(own as BaseMaterial3D, tint, 1.0 if (own as BaseMaterial3D).albedo_texture != null else 0.14)
		if m == "paint":
			return _body_paint(own as BaseMaterial3D, tint, grime)
		return _tinted(own, tint)
	if not _mats.has(key):
		var made := _make(m, tint)
		if made == null:
			return null if own != null else _std(Color(0.05, 0.05, 0.055), 0.4, 0.5)
		_mats[key] = made
	return _mats[key]


## A shared recoloured copy that keeps the model's own maps and baked shading.
static func _tinted(own: Material, tint: Color, rough := -1.0) -> Material:
	var key := "own%s%s%.2f" % [own.get_instance_id(), tint.to_html(), rough]
	if not _mats.has(key):
		var copy := own.duplicate() as BaseMaterial3D
		copy.albedo_color = tint
		if rough >= 0.0:
			copy.roughness = rough
		_mats[key] = copy
	return _mats[key]


## Lacquered paint with the model's own maps, road dirt and stone chips.
static func _body_paint(own: BaseMaterial3D, tint: Color, grime: float) -> Material:
	var key := "body%s%s%.2f" % [own.get_instance_id(), tint.to_html(), grime]
	if not _mats.has(key):
		_mats[key] = _fx("body", {"normal_tex": own.normal_texture, "rough_tex": own.roughness_texture, "normal_depth": own.normal_scale,
				"tint": tint, "grime": grime}, tint, 0.35, 0.3, true)
	return _mats[key]


## The suit keeps the model's maps and gains leather grain and worn patches.
static func _suit(own: BaseMaterial3D, tint: Color, uv_scale: float) -> Material:
	var key := "suit%s%s" % [own.get_instance_id(), tint.to_html()]
	if not _mats.has(key):
		_mats[key] = _fx("suit", {"albedo_tex": own.albedo_texture, "normal_tex": own.normal_texture, "rough_tex": own.roughness_texture,
				"normal_depth": own.normal_scale, "tint": tint, "uv_scale": uv_scale, "own_scale": 1.0 if uv_scale == 1.0 else 2.6, "own_depth": 1.35 if uv_scale == 1.0 else 0.4, "gain": 37.0 if uv_scale == 1.0 else 1.0,
				"crumple": 1.0 if uv_scale == 1.0 else 0.5, "scuffs": 0.25 if uv_scale == 1.0 else 0.6}, tint, 0.0, 0.5)
	return _mats[key]


static func _make(m: String, tint: Color) -> Material:
	match m:
		"paint":
			return _fx("paint", {"base_color": tint, "dirt": 0.10}, tint, 0.45, 0.24, true)
		"leather":
			return _fx("fabric", {"base_color": tint, "rough": 0.46, "crease_depth": 0.16, "grain_depth": 0.22, "grain_scale": 9.0, "scuff": 0.12, "dirt": 0.06}, tint, 0.0, 0.5)
		"seat":
			return _fx("fabric", {"base_color": Color(0.02, 0.02, 0.022), "rough": 0.6, "dirt": 0.1}, Color(0.02, 0.02, 0.022), 0.0, 0.65)
		"glove", "boot":
			return _fx("fabric", {"base_color": Color(0.018, 0.017, 0.017), "rough": 0.42, "crease_depth": 0.15, "grain_depth": 0.25, "grain_scale": 9.0, "dirt": 0.10}, Color(0.02, 0.02, 0.02), 0.0, 0.5)
		"rubber", "tread":
			var c := Color(0.022, 0.022, 0.023) if m == "rubber" else Color(0.006, 0.006, 0.006)
			return _fx("fabric", {"base_color": c, "rough": 0.82, "sheen": 0.0, "spec": 0.3, "scuff": 0.1, "dirt": 0.25}, c, 0.0, 0.85)
		"visor":
			return _fx("visor", {}, Color(0.02, 0.022, 0.025), 0.6, 0.05, true)
		"glass":
			return _fx("glass", {"opacity": 0.30}, Color(0.08, 0.09, 0.1, 0.35), 0.0, 0.05)
		"light_head":
			return _fx("lens", {"lens_color": Color(1.0, 0.95, 0.88), "energy": 10.0}, Color(1, 0.96, 0.9), 0.0, 0.1)
		"light_brake":
			return _fx("lens", {"lens_color": Color(1.0, 0.04, 0.02), "energy": 5.0}, Color(0.6, 0.02, 0.01), 0.0, 0.2)
		"chrome":
			return _fx("metal", {"rough": 0.07}, Color(0.77, 0.78, 0.78), 1.0, 0.08)
		"metal", "disc":
			return _fx("metal", {"metal_color": Color(0.56, 0.57, 0.58), "rough": 0.30, "brushed": 0.6}, Color(0.56, 0.57, 0.58), 1.0, 0.3)
		"dark_metal", "chain", "spring":
			return _fx("metal", {"metal_color": Color(0.10, 0.10, 0.105), "rough": 0.42}, Color(0.10, 0.10, 0.105), 0.8, 0.45)
		"rim", "frame":
			return _fx("metal", {"metal_color": Color(0.055, 0.057, 0.062), "rough": 0.34}, Color(0.055, 0.057, 0.062), 0.7, 0.35)
		"engine":
			return _fx("metal", {"metal_color": Color(0.22, 0.22, 0.225), "rough": 0.50, "dirt": 0.3}, Color(0.22, 0.22, 0.225), 0.9, 0.5)
		"fork_tube":
			return _fx("metal", {"metal_color": Color(0.45, 0.30, 0.12), "rough": 0.26}, Color(0.45, 0.30, 0.12), 1.0, 0.28)
		"exhaust":
			return _fx("metal", {"metal_color": Color(0.42, 0.39, 0.36), "rough": 0.26, "brushed": 0.4, "heat": 0.35}, Color(0.42, 0.39, 0.36), 1.0, 0.28)
		"weapon":
			return _fx("metal", {"metal_color": Color(0.5, 0.49, 0.47), "rough": 0.34, "dirt": 0.25}, Color(0.5, 0.49, 0.47), 1.0, 0.35)
		"armour":
			return _std(Color(0.03, 0.03, 0.032), 0.1, 0.32)
		"caliper":
			return _std(Color(0.42, 0.30, 0.10), 0.7, 0.32)
		"amber":
			return _std(Color(0.8, 0.32, 0.02), 0.0, 0.15)
		"plate":
			return _std(Color(0.62, 0.60, 0.52), 0.0, 0.45)
	return null


static func _std(c: Color, metal: float, rough: float, coat := false) -> StandardMaterial3D:
	var s := StandardMaterial3D.new()
	s.albedo_color = c
	s.metallic = metal
	s.roughness = rough
	if coat:
		s.clearcoat_enabled = true
		s.clearcoat = 1.0
		s.clearcoat_roughness = 0.04
	if c.a < 1.0:
		s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return s


## fx_* shader if present, else a StandardMaterial3D of similar character.
static func _fx(kind: String, params: Dictionary, c: Color, metal: float, rough: float, coat := false) -> Material:
	var path := FX + kind + ".gdshader"
	var shader: Shader = load(path) if ResourceLoader.exists(path) else null
	if shader == null:
		return _std(c, metal, rough, coat)
	var mat := ShaderMaterial.new()
	mat.shader = shader
	for p: String in params:
		mat.set_shader_parameter(p, params[p])
	for t: Array in [["noise_tex", "noise.png"], ["flake_tex", "flake.png"], ["grain_tex", "leather_n.png"]]:
		if ResourceLoader.exists(FX + String(t[1])):
			mat.set_shader_parameter(t[0], load(FX + String(t[1])))
	return mat


## ---- per frame ------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if bike != null and bike.track != null and is_visible_in_tree():
		animate(delta)


func animate(dt: float) -> void:
	_clock += dt
	_step_dt = dt
	if feel == null or feel.bike != bike:
		feel = GFeel.of(bike)
	if not feel.led:
		feel.step(dt)
	_bend_done.clear()
	_limb_was = _limb_now.duplicate()
	damage.tick(dt)
	_animate_bike(dt)
	_animate_rider(dt)
	_animate_weapon(dt)
	_fresh = false


func _animate_bike(dt: float) -> void:
	var down := bike.rider_is_off()
	var top := maxf(1.0, float(bike.stats.get("top_speed", 60.0)))
	var v01 := clampf(bike.speed / top, 0.0, 1.1)

	# The bodywork rides on the fork and shock; the wheels stay on the road.
	# A pressed tyre flattens a little too.
	var front := -bike.fork * 1.10 if bike.fork > 0.0 else -bike.fork
	var rear := -bike.shock * 1.10 if bike.shock > 0.0 else -bike.shock
	_heave = lerpf(front, rear, _axle.x / (_axle.x + _axle.y))
	var dive := asin(clampf((front - rear) / (_axle.x + _axle.y), -0.3, 0.3))
	var tip := bike.pitch

	# lean is applied about the contact line; a fallen bike also rises by its half width.
	var fall := clampf(absf(bike.lean) / 1.42, 0.0, 1.0)
	_lying = move_toward(_lying, 1.0 if down else 0.0, dt * 5.0)
	fall = fall * fall * _lying
	_lean.transform = Transform3D(Basis(Vector3.UP, bike.bike_spin) * Basis(Vector3.BACK, -bike.lean),
		Vector3(0, 0.20 * fall, 0))
	# Pitch turns about whichever tyre is still on the ground, or the middle in the air.
	var pivot := Vector3(0, 0, 0.0 if bike.h > 0.0 else (_axle.y if tip > 0.0 else -_axle.x))
	if bike.h > 0.0:   # the low tyre never dips into the road, and touches down without a step
		var low := sin(absf(tip)) * (_axle.y if tip > 0.0 else _axle.x)
		pivot.y = maxf(0.0, low - bike.h)
	_tilt.transform = Transform3D(Basis.IDENTITY, pivot) * Transform3D(Basis(Vector3.RIGHT, tip), Vector3.ZERO) * Transform3D(Basis.IDENTITY, Vector3(0, 0, -pivot.z))
	_sprung.transform = Transform3D(Basis(Vector3.RIGHT, dive), Vector3(0, _heave, 0))

	var steer_angle := -bike.steer * lerpf(0.42, 0.035, smoothstep(0.0, 0.35, v01))
	steer_angle += sin(_clock * 38.0) * bike.wobble * 0.10 * clampf(bike.speed / 10.0, 0.0, 1.0)
	if down:
		# Lying down the bars fall to one side; he turns them straight as he lifts.
		steer_angle = -bike.crash_side * 0.45 * smoothstep(0.0, 1.0, absf(bike.lean) / 1.42)
	_bars = lerp_angle(_bars, steer_angle, 1.0 if _fresh or not down else 1.0 - exp(-12.0 * dt))
	_spin = fposmod(_spin + bike.speed * dt / float(TYRE.get(_model, 0.31)), TAU)
	if _node.has("Fork"):
		var f: Node3D = _node["Fork"]
		f.transform = (_rest["Fork"] as Transform3D) * Transform3D(Basis(Vector3.UP, _bars) * damage.twist, Vector3.ZERO)
	_place_wheel("WheelF", -bike.fork)
	_place_wheel("WheelR", -bike.shock)

	var glow := 1.0 if bike.brake + bike.rear_brake > 0.05 and bike.is_riding() else (0.10 if _headlight else 0.045)
	for mi in _brake_mats:
		mi.set_instance_shader_parameter("lamp_on", glow * 2.2)


## Spins a wheel and keeps it on the ground while the bodywork moves above it. The front one slides along the
## fork legs with the parts bolted to them, the rear one swings with its arm.
func _place_wheel(n: String, lift: float) -> void:
	if not _node.has(n):
		return
	var w: Node3D = _node[n]
	var rest: Transform3D = _rest[n]
	var parent := w.get_parent() as Node3D
	var up := _sprung.global_basis.y
	var local_up := parent.global_basis.inverse() * up
	if n == "WheelF" and parent == _node.get("Fork"):
		rest = Transform3D(damage.wheel_off(), Vector3.ZERO) * rest
	var at := rest.origin - local_up * lift
	if n == "WheelF" and _node.has("Slider"):
		var slide := Vector3(0, -lift / maxf(local_up.y, 0.5), 0)
		at = rest.origin + slide
		(_node["Slider"] as Node3D).position = slide
	elif n == "WheelR" and _node.has("Swing"):
		var arm: Node3D = _node["Swing"]
		var long := rest.origin - arm.position
		var l := Vector2(long.y, long.z).length()
		var turn := asin(clampf(long.y / l, -1.0, 1.0)) - asin(clampf((long.y - lift) / l, -1.0, 1.0))
		arm.basis = Basis(Vector3.RIGHT, turn)
		at = arm.position + arm.basis * long
		if _node.has("Shock"):
			var spring: Transform3D = _rest["Shock"]
			var foot := spring.origin - spring.basis.y * SHOCK_LONG        # its lower end is bolted to the arm
			var now := spring.origin - (arm.position + arm.basis * (foot - arm.position))
			(_node["Shock"] as Node3D).basis = Basis(Vector3.RIGHT, atan2(now.z, now.y)) * Basis.from_scale(Vector3(1, now.length() / SHOCK_LONG, 1))
	w.transform = Transform3D(rest.basis * Basis(Vector3.RIGHT, -_spin), at)


## ---- rider ----------------------------------------------------------------------------------

func _on_state(next: int) -> void:
	if next == BikeBase.State.CRASHED:
		damage.add(bike.crash_severity(), bike.crash_side, bike.crash_cause)
	# Blend out of the last drawn pose, so nothing ever pops.
	if _fresh or rider_root == null:
		return
	# Taking off, landing or crossing the line in the saddle: the riding pose is already smooth, and a
	# pose held in the world would leave him behind his own bike.
	if not _drawn_off and not bike.rider_is_off():
		return
	var was := _body if _body != null else _to_body(_pose)
	_from_world = next != BikeBase.State.CRASHED and bike.rider_is_off()
	_from = was.moved(_last_root if _from_world else _root_target().affine_inverse() * _last_root)
	_mix = 1.0
	_mix_len = 0.22
	_from_turn = Quaternion.IDENTITY
	if next == BikeBase.State.ON_FOOT:
		_off.gait.plant(was, _last_root)


## Where rider space is: on the bodywork while he sits, on the road under him otherwise.
func _root_target() -> Transform3D:
	return bike.rider_transform() if bike.rider_is_off() else _sprung.global_transform.orthonormalized()


func _animate_rider(dt: float) -> void:
	var body_now := bike.body_state()
	if body_now != _drawn_state and bike.state == BikeBase.State.BUSTED and body_now == BikeBase.State.ON_FOOT:
		_on_state(body_now)
	_drawn_state = body_now
	_drawn_off = bike.rider_is_off()
	_busy = -1 if bike.attack_anim in ["", "kick"] else (0 if bike.attack_side < 0 else 1)
	for i in 2:
		_hold[i] = move_toward(_hold[i], 0.0 if _drawn_off or i == _busy else 1.0, 1.0 if _fresh else dt / 0.18)
	_seated = move_toward(_seated, 0.0 if _drawn_off else 1.0, 1.0 if _fresh else dt / 0.25)
	var root := _root_target()
	_off.ground = root
	_mix = move_toward(_mix, 0.0, dt / _mix_len)
	if bike.rider_is_off():
		_body = _off_bike_body(dt)
		_ride_ready = false
	else:
		var rate := 14.0
		if not _ride_ready:
			_given = Vector3.ZERO
			_seat_y = INF
		_pose.pelvis -= Vector3(0, _given.x, minf(0.0, _given.x * -1.0))
		_pose.pitch -= _given.y
		_pose.head_pitch -= _given.z
		_ride_pose()
		if bike.attack_anim != "":
			_attack_pose()
			rate = 42.0
		_pose.toward(_want, 1.0 if _fresh or not _ride_ready else 1.0 - exp(-rate * dt))
		_absorb(dt)
		_pose.free = false
		_pose.curl = [1.0, 1.0]
		for i in 2:       # a hand that holds the grip moves with the bars, not after them
			_pose.hand[i] = _pose.hand[i].lerp(_want.hand[i], _hold[i])
		_ride_ready = true
		_body = _to_body(_pose) if _mix > 0.0 else null
	if _body != null and _mix > 0.0:
		var old := _from.moved(root.affine_inverse()) if _from_world else _from
		if bike.body_state() == BikeBase.State.CRASHED:
			# He may turn more than half round while blending: go on the same way, not back the short way.
			var turned := old.q.inverse() * _body.q
			_from_turn = -turned if turned.dot(_from_turn) < 0.0 else turned
			var share := smoothstep(0.0, 1.0, _mix)
			_body.toward_limbs(old, share, (old.q * Quaternion.IDENTITY.slerpni(_from_turn, 1.0 - share)).normalized())
			_off._above_ground(_body, -bike.rider_h)
		else:
			_body.toward(old, smoothstep(0.0, 1.0, _mix))
	rider_root.global_transform = root
	_last_root = root
	if _body != null:
		_solve_body(_body)
		_rest_on_road(dt)
	else:
		_solve(_pose)
	if using_glb_rider:
		_drive_skeleton()
	else:
		for n: String in _seg:
			(_seg[n] as MeshInstance3D).transform = _joint[n]


## Limbs turn only so fast, so a knee or elbow can lag behind the pose: then it carries him, instead of
## going through the road.
func _rest_on_road(dt: float) -> void:
	var low := 0.0
	if bike.body_state() == BikeBase.State.CRASHED:
		for n: String in ["shin0", "shin1", "forearm0", "forearm1"]:
			low = maxf(low, 0.05 - bike.rider_h - (_joint[n] as Transform3D).origin.y)
	_lift = clampf(low, maxf(0.0, _lift - 0.6 * dt), _lift + 3.0 * dt)
	if _lift > 0.0:
		for n: String in _joint:
			var t: Transform3D = _joint[n]
			t.origin.y += _lift
			_joint[n] = t


func _off_bike_body(dt: float) -> OffBike.Body:
	match bike.body_state():
		BikeBase.State.CRASHED:
			return _off.tumble(bike)
		BikeBase.State.REMOUNTING:
			_ride_pose()
			var saddle := _sprung.global_transform.orthonormalized()
			var ride := _to_body(_want).moved(_last_ground_inv() * saddle)
			return _off.remount(bike, dt, _clock, ride, saddle, _grips(), saddle * _rail(), _model == SCOOTER)
	if bike.pushing:
		var frame := _sprung.global_transform.orthonormalized()
		return _off.push(bike, dt, _clock, _grips(), frame * _rail())
	return _off.on_foot(dt, _clock)


func _last_ground_inv() -> Transform3D:
	return _off.ground.affine_inverse()


func _grips() -> Array[Vector3]:
	var space := _sprung.global_transform.orthonormalized()
	return [space * _anchor_in(space, "GripL", Vector3(-0.3, 0.95, -0.33)), space * _anchor_in(space, "GripR", Vector3(0.3, 0.95, -0.33))]


## Where a hand takes the tail, in the frame of the bodywork: the rail on the side he stands on.
func _rail() -> Vector3:
	var space := _sprung.global_transform.orthonormalized()
	var side := -bike.crash_side
	var n := "TailRailR" if side > 0.0 else "TailRailL"
	if _anchor.has(n):
		return _anchor_in(space, n, Vector3.ZERO)
	return _anchor_in(space, "Seat", Vector3(0, 0.8, 0.3)) + Vector3(side * 0.12, -0.04, 0.24)


## A riding pose in the form used off the bike.
func _to_body(p: Pose) -> OffBike.Body:
	var b := OffBike.Body.new()
	b.p = p.pelvis
	b.q = _pelvis_basis(p).get_rotation_quaternion()
	b.c = _chest_basis(p).get_rotation_quaternion()
	b.h = _head_basis(p).get_rotation_quaternion()
	for i in 2:
		b.hand[i] = p.hand[i]
		b.foot[i] = p.foot[i]
		b.elbow[i] = p.elbow[i]
		b.knee[i] = p.knee[i]
		b.curl[i] = 1.0
		b.fb[i] = _foot_basis(i, p.toe[i]).get_rotation_quaternion()
	return b


func _solve_body(b: OffBike.Body) -> void:
	_joint["pelvis"] = Transform3D(Basis(b.q), b.p)
	_joint["chest"] = Transform3D(Basis(b.c), b.p)
	_joint["head"] = Transform3D(Basis(b.h), b.p + b.c * _neck)
	_pose.free = true
	for i in 2:
		_pose.hand[i] = b.hand[i]
		_pose.foot[i] = b.foot[i]
		_pose.elbow[i] = b.elbow[i]
		_pose.knee[i] = b.knee[i]
		_pose.foot_q[i] = b.fb[i]
		_pose.flat[i] = b.flat[i]
		_pose.curl[i] = b.curl[i]
		var mirror := Vector3(-1.0 if i == 0 else 1.0, 1, 1)
		_solve_arm(i, b.p + b.c * (_shoulder * mirror), _pose)
		_solve_leg(i, b.p + b.q * (_hip * mirror), _pose)


func _anchor_in(space: Transform3D, n: String, fallback: Vector3) -> Vector3:
	if not _anchor.has(n):
		return fallback
	return space.affine_inverse() * (_anchor[n] as Node3D).global_position


func _ride_pose() -> void:
	var w := _want
	var space := _sprung.global_transform.orthonormalized()
	var top := maxf(1.0, float(bike.stats.get("top_speed", 60.0)))
	var v01 := clampf(bike.speed / top, 0.0, 1.0)
	var over := clampf(bike.lean / BikeBase.MAX_LEAN, -1.0, 1.0)
	# A body moves later and slower than a bike: into the tuck, off the side, up against the brakes.
	_hang = _ease(_hang, signf(over) * smoothstep(0.14, 0.72, absf(over) + (0.12 * absf(bike.steer) if over * bike.steer > 0.0 else 0.0)) * smoothstep(0.12, 0.4, v01) * float(HANG.get(_model, 0.7)) * (0.35 if _busy >= 0 else 1.0), 11.0 if _busy >= 0 else 5.5)
	_sit = _ease(_sit, bike.brake * smoothstep(0.03, 0.2, v01), 9.0)
	_tuck = _ease(_tuck, smoothstep(0.35, 0.85, v01) * (1.0 - absf(_hang) * 0.45) * (1.0 - bike.brake) * lerpf(0.45, 1.0, bike.throttle), 3.6)
	var tuck := _tuck
	# Power leaves his body behind on straight arms, the brakes throw it at the tank, bends and hollows press it down.
	var drive := clampf(feel.long, 0.0, 1.6)
	var stop := clampf(-feel.long, 0.0, 1.9)
	var load := clampf(absf(feel.lat), 0.0, 2.2)
	var press := clampf(feel.vert, -0.6, 1.0)
	var own := _clock + float(bike.rider_name.hash() % 97)       # no two riders breathe together
	var seat := _anchor_in(space, "Seat", Vector3(0, 0.8, 0.3))
	w.pelvis = seat + Vector3(over * 0.03 + _hang * 0.125, 0.105 - absf(_hang) * 0.025 - load * 0.006, float(SLIDE.get(_model, 0.15)) * tuck - 0.030 * _sit - 0.020 * stop + 0.040 * drive)
	var stance: Vector3 = STANCE.get(_model, Vector3(0.66, 1.06, 0.18) if _sport else Vector3(0.16, 0.62, 0.18))
	var low := stance.x
	var high := stance.y
	w.pitch = lerpf(low, high, tuck) - _sit * 0.02 - drive * 0.06 + stop * 0.17 + load * 0.035 + press * 0.10 - feel.nod * 0.05 + absf(_hang) * 0.16 + sin(own * 1.9) * 0.010
	w.pitch += sin(_clock * 31.0) * 0.012 * (v01 + bike.off_road)
	w.roll = over * 0.08 + _hang * 0.30 + sin(own * 0.83) * 0.012 + sin(_clock * 29.0) * bike.wobble * 0.05
	w.yaw = -over * 0.06 - _hang * 0.16
	w.tilt = 0.55
	w.head_pitch = clampf(lerpf(0.10, 0.26, tuck) - drive * 0.15 + stop * 0.13 + load * 0.05 + press * 0.14 - feel.nod * 0.14, -0.10, 0.55) + sin(own * 1.31) * 0.012
	# He looks through the bend, not at the front wheel, and keeps his eyes near the horizon.
	w.head_yaw = -over * 0.22 - _hang * 0.42 - bike.steer * 0.12 + sin(own * 0.47) * sin(own * 0.29) * lerpf(0.16, 0.04, v01)
	w.head_roll = -bike.lean * 0.50 - w.roll * 0.45 - clampf(feel.lat, -2.2, 2.2) * 0.05
	if bike is PlayerBike and (bike as PlayerBike).look_back:
		w.head_yaw = 1.25
		w.yaw = 0.30
	var parked := bike.speed < 0.5 and bike.state != BikeBase.State.AIRBORNE
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var grip := _anchor_in(space, "GripL" if i == 0 else "GripR", Vector3(side * 0.3, 0.95, -0.33))
		w.hand[i] = _grip_hand(i, side, grip, space, w)
		w.elbow[i] = Vector3(side * (lerpf(0.40, 0.52, tuck) + _sit * 0.25 + maxf(0.0, _hang * side) * 0.15), -0.85, 0.30)
		var peg := _anchor_in(space, "PegL" if i == 0 else "PegR", Vector3(side * 0.19, 0.4, 0.27))
		w.foot[i] = peg + Vector3(side * 0.012, 0.088, 0.068)
		w.toe[i] = stance.z
		# The inside knee opens into the bend, the other one holds on to the tank.
		var open := maxf(0.0, _hang * side)
		w.knee[i] = Vector3(side * (lerpf(0.20, 0.10, tuck) + open * 2.4 - maxf(0.0, -_hang * side) * 0.12), 0.35 - open * 0.25, -1.0)
		if _model == SCOOTER:       # no tank to hold: both knees stay close together behind the shield, also in bends
			w.knee[i] = Vector3(side * (-0.10 + open * 0.55), 0.62, -1.0)
		w.sole[i] = 0.0
	if parked:
		w.foot[0] = Vector3(-0.27, 0.088 - _sprung.position.y, 0.10)
		w.toe[0] = 0.0
		w.knee[0] = Vector3(-0.5, 0.2, -1.0)
	_fit_torso(w)


## He is a second weight on springs of his own. In the air he stands on the pegs; when the tyres land the hips go on
## down on bending knees, then the chest over bending elbows, the head last, and all come back up after the bike.
## Hands and feet stay where they are: they are placed on the bars and pegs of the moving bike.
func _absorb(dt: float) -> void:
	var y := bike.h + _heave
	if absf(y - _seat_y) > 1.0 or dt <= 0.0:
		_seat_y = y
		_hip_y = y
		_hip_v = 0.0
		_bow = 0.0
		_bow_v = 0.0
		_nod = 0.0
	var flying := bike.h > 0.0
	var stand := (0.07 if _model in ["km_sport", SCOOTER] else 0.11) if flying else 0.03 * bike.off_road * clampf(bike.speed / 10.0, 0.0, 1.0)
	var steps := clampi(ceili(dt / 0.006), 1, 12)
	var part := minf(dt, 0.07) / steps
	var from := _seat_y
	var seat_v := clampf((y - from) / maxf(dt, 0.001), -12.0, 12.0)
	for i in steps:
		var seat := lerpf(from, y, (i + 1.0) / steps)
		var was := _hip_v
		# The legs brace harder the nearer he comes to the saddle.
		var brace := 15.0 + 40.0 * smoothstep(0.09, 0.0, _hip_y - seat) * float(_hip_v < seat_v)
		_hip_v += ((seat + stand - _hip_y) * 100.0 + (seat_v - _hip_v) * brace - (BikeBase.AIR_GRAVITY if flying else 0.0)) * part
		_hip_y += _hip_v * part
		if _hip_y < seat - 0.015:             # the saddle
			_hip_y = seat - 0.015
			_hip_v = maxf(_hip_v, seat_v)
		elif _hip_y > seat + 0.19:            # straight legs
			_hip_y = seat + 0.19
			_hip_v = minf(_hip_v, seat_v)
		_bow_v += (-_bow * 85.0 - _bow_v * 10.0) * part - clampf(_hip_v - was + (BikeBase.AIR_GRAVITY * part if flying else 0.0), -1.0, 1.0) * 0.55
		_bow = clampf(_bow + _bow_v * part, -0.20, 0.07)
		_nod = lerpf(_nod, _bow, 1.0 - exp(-11.0 * part))
	_seat_y = y
	var pitch := _pose.pitch
	_given = Vector3(_hip_y - y, 0.0, -_nod * 1.9)
	_pose.pelvis += Vector3(0, _given.x, minf(0.0, _given.x * -1.0))       # rising takes him forward
	_pose.pitch += -_bow * 1.8 + _given.x * 0.9
	_pose.head_pitch += _given.z
	_fit_torso(_pose)
	_given.y = _pose.pitch - pitch


## x: 0 upright .. 1 flat behind the clocks, y: sat up against the brakes. For the wind he hears.
func posture() -> Vector2:
	return Vector2(_tuck, _sit)


func _ease(was: float, to: float, rate: float) -> float:
	return to if _fresh or not _ride_ready else lerpf(was, to, 1.0 - exp(-rate * _step_dt))


## The wrist of a hand closed round its grip: palm on the rubber, knuckles over the bar. Also sets the turn of the hand.
func _grip_hand(i: int, side: float, grip: Vector3, space: Transform3D, w: Pose) -> Vector3:
	if _palm.is_empty():
		return grip + Vector3(-side * 0.008, 0.032, 0.064)
	var out: Vector3 = GRIP_OUT.get(_model, Vector3.RIGHT) * Vector3(side, 1, 1)
	out = (space.basis.inverse() * (_anchor["GripL" if i == 0 else "GripR"] as Node3D).global_basis.orthonormalized() * out).normalized()
	var ahead := Vector3.UP.cross(out).normalized() * side
	var from := w.pelvis + _chest_basis(w) * (_shoulder * Vector3(side, 1, 1))
	var tip := 0.30 + 0.5 * asin(clampf((grip - from).normalized().y, -1.0, 1.0)) - (0.22 * bike.throttle if i == 1 else 0.0)
	var along := ahead.rotated(out * side, clampf(tip, -0.30, 0.34))
	var back := (Vector3.UP - along * along.y).normalized()
	_hand_to[i] = Basis(along, back, along.cross(back)) * (_palm[i][0] as Basis)
	return grip - along * float(_palm[i][1]) * 0.80 + back * 0.034


## Leans the torso until both wrists are within reach of the bars.
func _fit_torso(w: Pose) -> void:
	var reach := (_arm.x + _arm.y) * 0.925
	var was := 0.0
	for pass_i in 14:
		var cb := _chest_basis(w)
		var far := 0.0
		for i in 2:
			var side := -1.0 if i == 0 else 1.0
			var sh := w.pelvis + cb * (_shoulder * Vector3(side, 1, 1))
			far = maxf(far, sh.distance_to(w.hand[i]))
		if far <= reach:
			if pass_i > 0 and was > far:      # land exactly on the reach, not on the next step
				w.pitch -= 0.06 * clampf((reach - far) / (was - far), 0.0, 1.0)
			return
		was = far
		w.pitch += 0.06


## x: windup amount, y: strike amount, z: overall 0..1 envelope.
func _swing_env() -> Vector3:
	var c: Vector3 = SWING.get(bike.attack_anim, SWING["punch"])
	if not bike.is_player:
		c.x = maxf(c.x, RIVAL_WINDUP)
	var total := c.x + c.y + c.z
	var t := bike.attack_t * total
	if t < c.x:
		var p := smoothstep(0.0, 1.0, t / c.x)
		return Vector3(p, 0.0, p)
	if t < c.x + c.y:
		var p := clampf((t - c.x) / (c.y * 0.6), 0.0, 1.0)
		p = 1.0 - (1.0 - p) * (1.0 - p)
		return Vector3(1.0 - p, p, 1.0)
	var back := 1.0 - smoothstep(0.12, 0.85, (t - c.x - c.y) / c.z)
	return Vector3(0.0, back, back)


func _attack_pose() -> void:
	var w := _want
	var side := float(signi(bike.attack_side)) if bike.attack_side != 0 else 1.0
	var i := 1 if side > 0.0 else 0
	var e := _swing_env()
	var rest_hand := w.hand[i]
	match bike.attack_anim:
		"kick":
			var rest_foot := w.foot[i]
			var chamber := Vector3(side * 0.24, w.pelvis.y - 0.10, -0.04)
			var strike := Vector3(side * 0.93, w.pelvis.y - 0.14, -0.06)
			w.foot[i] = _blend3(rest_foot, chamber, strike, e)
			w.knee[i] = w.knee[i].lerp(Vector3(side * 0.7, 0.8, -0.8), e.z)
			w.sole[i] = e.y
			w.toe[i] = lerpf(w.toe[i], -0.25, e.z)
			w.roll -= side * 0.34 * e.y + side * 0.12 * e.x
			w.pelvis.x -= side * 0.05 * e.y
			w.head_yaw = lerpf(w.head_yaw, -side * 0.9, e.z)
		"pipe", "chain":
			var wind := Vector3(side * 0.42, w.pelvis.y + 0.86, 0.20)
			var strike := Vector3(side * 0.72, w.pelvis.y + 0.16, -0.24)
			if bike.attack_anim == "chain":
				var a := _clock * 17.0 * side
				wind = Vector3(side * 0.34 + cos(a) * 0.09, w.pelvis.y + 0.84, 0.05 + sin(a) * 0.09)
				strike = Vector3(side * 0.70, w.pelvis.y + 0.34, -0.12)
			w.hand[i] = _blend3(rest_hand, wind, strike, e)
			w.elbow[i] = w.elbow[i].lerp(Vector3(side, -0.2, 0.7), e.z)
			w.roll += side * (0.32 * e.y - 0.10 * e.x)
			w.pitch = lerpf(w.pitch, minf(w.pitch, 0.42), e.z)
			w.yaw = lerpf(w.yaw, side * (0.38 * e.x - 0.42 * e.y), e.z)
			w.head_yaw = lerpf(w.head_yaw, -side * 0.85, e.z)
		_:
			var cock := Vector3(side * 0.34, w.pelvis.y + 0.30, 0.22)
			var strike := Vector3(side * 0.80, w.pelvis.y + 0.36, -0.10)
			w.hand[i] = _blend3(rest_hand, cock, strike, e)
			w.elbow[i] = w.elbow[i].lerp(Vector3(side * 0.6, -0.5, 1.0), e.z)
			w.roll += side * (0.30 * e.y - 0.06 * e.x)
			w.pitch = lerpf(w.pitch, minf(w.pitch, 0.48), e.z)
			w.yaw = lerpf(w.yaw, side * (0.42 * e.x - 0.55 * e.y), e.z)
			w.head_yaw = lerpf(w.head_yaw, -side * 0.95, e.z)
	if bike.attack_anim != "kick":        # the other hand stays on the bar: he sits closer rather than let go
		var o := 1 - i
		var sh := w.pelvis + _chest_basis(w) * (_shoulder * Vector3(-side, 1, 1))
		var gap := w.hand[o] - sh
		w.pelvis += gap.normalized() * maxf(0.0, gap.length() - (_arm.x + _arm.y) * 0.925)


static func _blend3(rest: Vector3, wind: Vector3, strike: Vector3, e: Vector3) -> Vector3:
	var at := wind
	if e.x + e.y > 0.0:
		at = wind.lerp(strike, e.y / (e.x + e.y))
	return rest.lerp(at, e.z)


## ---- IK -------------------------------------------------------------------------------------

static func _chest_basis(p: Pose) -> Basis:
	return Basis(Vector3.UP, p.yaw) * Basis(Vector3.BACK, -p.roll) * Basis(Vector3.RIGHT, -p.pitch)


static func _pelvis_basis(p: Pose) -> Basis:
	return Basis(Vector3.UP, p.yaw * 0.4) * Basis(Vector3.BACK, -p.roll * 0.5) * Basis(Vector3.RIGHT, -p.pitch * p.tilt)


static func _head_basis(p: Pose) -> Basis:
	return Basis(Vector3.UP, p.yaw * 0.5 + p.head_yaw) * Basis(Vector3.BACK, -(p.roll * 0.4 + p.head_roll)) * Basis(Vector3.RIGHT, -p.head_pitch)


static func _foot_basis(i: int, toe: float) -> Basis:
	return Basis(Vector3.UP, 0.12 if i == 0 else -0.12) * Basis(Vector3.RIGHT, -toe)


## Shortest-arc basis whose +Y runs along the limb toward its parent joint.
static func _swing(y: Vector3) -> Basis:
	if y.y < -0.9995:
		return Basis(Vector3.RIGHT, PI)
	return Basis(Quaternion(Vector3.UP, y))


## The same, measured from the limb above, so nothing spins on its axis when he is upside down.
static func _swing_from(parent: Basis, y: Vector3) -> Basis:
	return parent * _swing((parent.inverse() * y).normalized())


## Eases into full stretch, and keeps a limb from folding flat, so the middle joint never snaps.
static func _reach(from: Vector3, to: Vector3, bones: Vector2, fold: float) -> Vector3:
	var d := to - from
	var l := d.length()
	if l < 0.001:
		return to
	var full := bones.x + bones.y
	var soft := full * 0.94
	var least := full * fold
	if l > soft:
		return from + d / l * (soft + full * 0.055 * (1.0 - exp(-(l - soft) / (full * 0.055))))
	if l < least * 1.5:
		return from + d / l * (least + (l * l) / (least * 4.5))
	return to


## The direction an elbow or knee points may turn only so fast.
func _steady(limb: String, part: String, along: Vector3, pole: Vector3, limited: bool) -> Vector3:
	var body: Basis = (_joint[part] as Transform3D).basis
	var axis := along.normalized()
	var want := pole - axis * pole.dot(axis)
	if want.length() < 0.001:
		want = body.z - axis * body.z.dot(axis)
	want = want.normalized()
	if limited and _bends.has(limb):
		var was: Vector3 = body * (_bends[limb] as Vector3)
		was = (was - axis * was.dot(axis)).normalized()
		if was.length() > 0.5:
			var turn := was.signed_angle_to(want, axis)
			var most := 0.0 if _bend_done.has(limb) else (20.0 if bike.state == BikeBase.State.CRASHED else 9.0) * _step_dt
			if absf(turn) > most:
				want = was.rotated(axis, clampf(turn, -most, most))
	_bend_done[limb] = true
	_bends[limb] = body.inverse() * want
	return want


## Lays the two bones of a limb. Away from the saddle no joint turns faster than a body can.
func _place_limb(limb: String, body: String, upper: String, lower: String, root: Vector3, mid: Vector3, end: Vector3, l1: float, limited: bool) -> void:
	var frame: Basis = (_joint[body] as Transform3D).basis
	var a := (frame.inverse() * (root - mid)).normalized()
	var was: Array = _limb_was.get(limb, [])
	limited = limited and not was.is_empty()
	if limited:
		a = _turn_toward(was[0], a)
	var up := frame * _swing(a)
	var b := (up.inverse() * (mid - end)).normalized()
	if limited:
		b = _turn_toward(was[1], b)
	_limb_now[limb] = [a, b]
	_joint[upper] = Transform3D(up, root)
	_joint[lower] = Transform3D(up * _swing(b), root - up.y * l1)


func _turn_toward(was: Vector3, want: Vector3) -> Vector3:
	var angle := was.angle_to(want)
	var most := JOINT_SPEED * _step_dt
	if angle <= most or angle < 0.0001:
		return want
	var axis := was.cross(want)
	if axis.length() < 0.0001:
		axis = was.cross(Vector3.RIGHT if absf(was.x) < 0.9 else Vector3.BACK)
	return was.rotated(axis.normalized(), most)


## Middle joint of a two-bone limb.
static func _elbow_at(a: Vector3, b: Vector3, l1: float, l2: float, pole: Vector3) -> Vector3:
	var d := b - a
	var dist := clampf(d.length(), absf(l1 - l2) + 0.01, (l1 + l2) * 0.999)
	var dir := d.normalized() if d.length() > 0.001 else Vector3.DOWN
	var along := (l1 * l1 - l2 * l2 + dist * dist) / (2.0 * dist)
	var out := sqrt(maxf(0.0, l1 * l1 - along * along))
	var bend := pole - dir * pole.dot(dir)
	if bend.length() < 0.001:
		bend = dir.cross(Vector3.RIGHT)
	return a + dir * along + bend.normalized() * out


func _solve(p: Pose) -> void:
	var cb := _chest_basis(p)
	var pb := _pelvis_basis(p)
	_joint["pelvis"] = Transform3D(pb, p.pelvis)
	_joint["chest"] = Transform3D(cb, p.pelvis)
	_joint["head"] = Transform3D(_head_basis(p), p.pelvis + cb * _neck)
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var mirror := Vector3(side, 1, 1)
		var sh := p.pelvis + cb * (_shoulder * mirror)
		# Reaching pulls the shoulder a little toward the target.
		var pull := p.hand[i] - sh
		sh += pull.normalized() * clampf(pull.length() - (_arm.x + _arm.y) * 0.9, 0.0, 0.0 if using_glb_rider else 0.07)
		_solve_arm(i, sh, p)
		_solve_leg(i, p.pelvis + pb * (_hip * mirror), p)


func _solve_arm(i: int, sh: Vector3, p: Pose) -> void:
	var goal := _reach(sh, p.hand[i], _arm, 0.34)
	var el := _elbow_at(sh, goal, _arm.x, _arm.y, _steady("arm%d" % i, "chest", goal - sh, p.elbow[i], p.free))
	_place_limb("arm%d" % i, "chest", "upper_arm%d" % i, "forearm%d" % i, sh, el, goal, _arm.x, p.free or bike.protected)


func _solve_leg(i: int, hip: Vector3, p: Pose) -> void:
	var goal := _reach(hip, p.foot[i], _leg, 0.16)
	var kn := _elbow_at(hip, goal, _leg.x, _leg.y, _steady("leg%d" % i, "pelvis", goal - hip, p.knee[i], p.free))
	_place_limb("leg%d" % i, "pelvis", "thigh%d" % i, "shin%d" % i, hip, kn, goal, _leg.x, p.free or bike.protected)
	var shin := (_joint["shin%d" % i] as Transform3D).basis
	var ank: Vector3 = (_joint["shin%d" % i] as Transform3D).origin - shin.y * _leg.y
	if p.free:
		# The ankle turns no faster than the other joints.
		var turn := shin.get_rotation_quaternion().inverse() * p.foot_q[i]
		var was: Quaternion = _limb_was.get("foot%d" % i, [turn])[0]
		turn = was.slerp(turn, minf(1.0, JOINT_SPEED * _step_dt / maxf(was.angle_to(turn), 0.001))).normalized()
		_limb_now["foot%d" % i] = [turn]
		p.foot_q[i] = (shin.get_rotation_quaternion() * turn).normalized()
		_joint["foot%d" % i] = Transform3D(Basis(p.foot_q[i]), ank)
		return
	_limb_now.erase("foot%d" % i)
	var fb := _foot_basis(i, p.toe[i])
	_joint["foot%d" % i] = Transform3D(fb.slerp(shin.orthonormalized(), clampf(p.sole[i], 0.0, 1.0)), ank)


## ---- skinned rider --------------------------------------------------------------------------

const BONE_WORDS := {
	"pelvis": ["pelvis", "hips", "hip"], "head": ["head"], "neck": ["neck"],
	"upper_arm": ["upperarm", "upper_arm", "arm"], "forearm": ["forearm", "lowerarm", "lower_arm"],
	"hand": ["hand", "wrist"], "thigh": ["thigh", "upperleg", "upleg", "upper_leg"],
	"shin": ["shin", "calf", "lowerleg", "lower_leg", "leg"], "foot": ["foot", "ankle"],
}

func _bind_skeleton(root: Node) -> bool:
	var found := root.find_children("*", "Skeleton3D", true, false)
	if found.is_empty():
		return false
	_skel = found[0]
	_bones.clear()
	_spine.clear()
	for b in _skel.get_bone_count():
		var n := _skel.get_bone_name(b).to_lower().replace(" ", "_")
		if n.contains("twist") or n.contains("end") or n.contains("finger") or n.contains("thumb"):
			continue
		if n.contains("spine") or n.contains("chest") or n.contains("torso"):
			_spine.append(b)
			continue
		var side := ""
		if n.contains("left") or n.ends_with("_l") or n.ends_with(".l") or n.begins_with("l_"):
			side = "0"
		elif n.contains("right") or n.ends_with("_r") or n.ends_with(".r") or n.begins_with("r_"):
			side = "1"
		for part: String in ["forearm", "upper_arm", "hand", "thigh", "shin", "foot", "neck", "head", "pelvis"]:
			var hit := false
			for word: String in BONE_WORDS[part]:
				hit = hit or n.contains(word)
			if hit:
				var key := part + side
				if not _bones.has(key):
					_bones[key] = b
				break
	for need: String in ["pelvis", "head", "upper_arm0", "forearm0", "hand0", "thigh0", "shin0", "foot0", "upper_arm1", "forearm1", "hand1", "thigh1", "shin1", "foot1"]:
		if not _bones.has(need):
			push_warning("BikeVisual: rider skeleton has no bone for " + need)
			return false
	# Turn the model to face -Z if its left arm is on +X.
	var g := func(k: String) -> Vector3: return _skel.get_bone_global_rest(_bones[k]).origin
	var to_model := Transform3D.IDENTITY
	var walk: Node = _skel
	while walk != root.get_parent() and walk is Node3D:
		to_model = (walk as Node3D).transform * to_model
		walk = walk.get_parent()
	if (to_model * (g.call("upper_arm0") as Vector3)).x > 0.0:
		(root as Node3D).transform = Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO) * (root as Node3D).transform
		to_model = Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO) * to_model
	_skel.set_meta("to_model", to_model)
	var at := func(k: String) -> Vector3: return to_model * (g.call(k) as Vector3)
	_arm = Vector2(at.call("upper_arm1").distance_to(at.call("forearm1")), at.call("forearm1").distance_to(at.call("hand1")))
	_leg = Vector2(at.call("thigh1").distance_to(at.call("shin1")), at.call("shin1").distance_to(at.call("foot1")))
	var pelvis: Vector3 = at.call("pelvis")
	_shoulder = (at.call("upper_arm1") as Vector3) - pelvis
	_hip = (at.call("thigh1") as Vector3) - pelvis
	_neck = (at.call("neck") if _bones.has("neck") else at.call("head")) - pelvis
	var next := {"upper_arm": "forearm", "forearm": "hand", "thigh": "shin", "shin": "foot"}
	for k: String in _bones:
		var rest_b := (to_model * _skel.get_bone_global_rest(_bones[k])).basis.orthonormalized()
		var part := k.trim_suffix("0").trim_suffix("1")
		var canon := Basis.IDENTITY
		if next.has(part):
			canon = _swing(((at.call(k) as Vector3) - (at.call(next[part] + k.right(1)) as Vector3)).normalized())
		_bone_rest[k] = [canon.inverse(), rest_b]
	_palm.clear()
	for i in 2:
		var side := "Left" if i == 0 else "Right"
		var knuckle: Array[Vector3] = []
		for f: String in ["Index", "Middle", "Ring", "Little"]:
			var b := _skel.find_bone(side + f + "Proximal")
			if b >= 0:
				knuckle.append(to_model * _skel.get_bone_global_rest(b).origin)
		var collar := _skel.find_bone(side + "Shoulder")
		if knuckle.size() < 4 or collar < 0:
			_palm.clear()
			break
		var along: Vector3 = (knuckle[0] + knuckle[1] + knuckle[2] + knuckle[3]) * 0.25 - at.call("hand%d" % i)
		var x := along.normalized()
		var back := (knuckle[0] - knuckle[3]).cross(x)
		back = (back - x * back.dot(x)).normalized() * (signf(back.x) * (-1.0 if i == 0 else 1.0))
		_palm.append([Basis(x, back, x.cross(back)).inverse(), along.length(), collar, (to_model * _skel.get_bone_global_rest(collar)).basis.orthonormalized()])
	return true


## The roll about its own length that turns a bone's bending side to where the elbow or knee points.
func _roll(k: String, part: String, limb: String, rest_front: Vector3, share: float) -> Basis:
	var now: Basis = (_joint[k] as Transform3D).basis * (_bone_rest[k][0] as Basis)
	var y: Vector3 = (_joint[k] as Transform3D).basis.y
	var front := now * rest_front
	var want: Vector3 = (_joint[part] as Transform3D).basis * (_bends[limb] as Vector3)
	front -= y * front.dot(y)
	want -= y * want.dot(y)
	if front.length() < 0.05 or want.length() < 0.05:
		return now
	return Basis(y, front.signed_angle_to(want, y) * share) * now


## Turns each bone by the difference between its solved and its rest direction. Bone lengths
## stay the skeleton's own.
func _drive_skeleton() -> void:
	var to_model: Transform3D = _skel.get_meta("to_model")
	var inv := to_model.affine_inverse()
	var chest: Transform3D = _joint["chest"]
	var pelvis: Transform3D = _joint["pelvis"]
	var p_idx: int = _bones["pelvis"]
	_set_bone(p_idx, inv, pelvis.basis * (_bone_rest["pelvis"][1] as Basis), pelvis.origin, true)
	for j in _spine.size():
		var b := _spine[j]
		var turn := Basis(Quaternion(pelvis.basis).slerp(Quaternion(chest.basis), float(j + 1) / _spine.size()))
		_set_bone(b, inv, turn * (to_model * _skel.get_bone_global_rest(b)).basis.orthonormalized(), Vector3.ZERO, false)
	if _bones.has("neck"):
		var mid := Basis(Quaternion(chest.basis).slerp(Quaternion((_joint["head"] as Transform3D).basis), 0.5))
		_set_bone(_bones["neck"], inv, mid * (_bone_rest["neck"][1] as Basis), Vector3.ZERO, false)
	_set_bone(_bones["head"], inv, (_joint["head"] as Transform3D).basis * (_bone_rest["head"][1] as Basis), Vector3.ZERO, false)
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var fore := Basis.IDENTITY
		var hold := smoothstep(0.0, 1.0, _hold[i])
		if not _palm.is_empty():     # reaching for the bars brings the shoulder blade round
			_set_bone(_palm[i][2], inv, chest.basis * Basis(Vector3.UP, side * hold * (0.17 + 0.12 * _tuck)) * (_palm[i][3] as Basis), Vector3.ZERO, false)
		# The bending spine moves the shoulders, so solve the arms again from where they are.
		var sh: Vector3 = to_model * _skel.get_bone_global_pose(_bones["upper_arm%d" % i]).origin
		_solve_arm(i, sh, _pose)
		var hip: Vector3 = to_model * _skel.get_bone_global_pose(_bones["thigh%d" % i]).origin
		_solve_leg(i, hip, _pose)
		for part: String in ["upper_arm", "forearm", "thigh", "shin", "foot"]:
			var k := part + str(i)
			var turn := (_joint[k] as Transform3D).basis * (_bone_rest[k][0] as Basis)
			if part != "foot" and not _palm.is_empty():
				var arm := part.ends_with("arm")
				turn = _roll(k, "chest" if arm else "pelvis", ("arm%d" if arm else "leg%d") % i, Vector3(side * 0.35, 0, 1) if arm else Vector3(side * 0.10, 0, -1), hold if arm else _seated)
			if part == "forearm":
				fore = turn
			_set_bone(_bones[k], inv, turn * (_bone_rest[k][1] as Basis), Vector3.ZERO, false)
		# The hand closes round the grip, follows the forearm, or lies flat when it carries weight on the ground.
		var hb := fore * (_bone_rest["hand%d" % i][1] as Basis)
		if hold > 0.0 and not _palm.is_empty():
			if not _drawn_off and i != _busy:
				_wrist[i] = (hb.inverse() * (_hand_to[i] * (_bone_rest["hand%d" % i][1] as Basis))).get_rotation_quaternion()
			var held := hb * Basis(Quaternion.IDENTITY.slerp(_wrist[i], hold))
			# Most of the turn happens in the forearm, as in a real arm, so the sleeve does not wring at the cuff.
			var q := (held * hb.inverse()).get_rotation_quaternion()
			var axis: Vector3 = (_joint["forearm%d" % i] as Transform3D).basis.y.normalized()
			var twist := wrapf(2.0 * atan2(Vector3(q.x, q.y, q.z).dot(axis), q.w), -PI, PI)
			var bone: int = _bones["forearm%d" % i]
			_set_bone(bone, inv, Basis(axis, twist * 0.6) * fore * (_bone_rest["forearm%d" % i][1] as Basis), Vector3.ZERO, false)
			hb = held
		if _pose.free and _pose.flat[i] > 0.0:
			var along: Vector3 = -(_joint["forearm%d" % i] as Transform3D).basis.y
			var level := Vector3(along.x, 0.0, along.z) + Vector3(0, 0, -0.35)
			if level.length() > 0.05:
				hb = Basis.IDENTITY.slerp(Basis(Quaternion(along, level.normalized())), _pose.flat[i]) * hb
		_set_bone(_bones["hand%d" % i], inv, hb, Vector3.ZERO, false)
		_curl_fingers(i, _pose.curl[i])


## Closed finger rotations come from an animation in the rider model: fingers_grip, or a riding pose.
func _bind_fingers(root: Node) -> void:
	_fingers = [[], []]
	_curled = [-1.0, -1.0]
	var players := root.find_children("*", "AnimationPlayer", true, false)
	if players.is_empty():
		return
	var player := players[0] as AnimationPlayer
	player.stop()
	var pick := ""
	for n: String in player.get_animation_list():
		if n.contains("fingers_grip") or (pick == "" and n.contains("ride_naked")):
			pick = n
	if pick == "":
		return
	var anim := player.get_animation(pick)
	for i in anim.get_track_count():
		if anim.track_get_type(i) != Animation.TYPE_ROTATION_3D or anim.track_get_key_count(i) == 0:
			continue
		var bone := String(anim.track_get_path(i).get_concatenated_subnames())
		var low := bone.to_lower()
		var idx := _skel.find_bone(bone)
		var is_finger := false
		for word: String in ["thumb", "index", "middle", "ring", "little"]:
			is_finger = is_finger or low.contains(word)
		if idx < 0 or not is_finger:
			continue
		var right := low.contains("right") or low.ends_with("_r") or low.ends_with(".r")
		(_fingers[1 if right else 0] as Array).append([idx, _skel.get_bone_rest(idx).basis.get_rotation_quaternion(), anim.track_get_key_value(i, 0)])


func _curl_fingers(i: int, amount: float) -> void:
	if absf(amount - _curled[i]) < 0.01:
		return
	_curled[i] = amount
	for f: Array in _fingers[i]:
		_skel.set_bone_pose_rotation(f[0], (f[1] as Quaternion).slerp(f[2], amount))


func _set_bone(idx: int, inv: Transform3D, model_basis: Basis, origin: Vector3, move: bool) -> void:
	var parent := _skel.get_bone_parent(idx)
	var pg := _skel.get_bone_global_pose(parent) if parent >= 0 else Transform3D.IDENTITY
	var gb := (inv.basis * model_basis).orthonormalized()
	_skel.set_bone_pose_rotation(idx, (pg.basis.orthonormalized().inverse() * gb).get_rotation_quaternion())
	if move:
		_skel.set_bone_pose_position(idx, pg.affine_inverse() * (inv * origin))


## ---- weapons --------------------------------------------------------------------------------

func _animate_weapon(dt: float) -> void:
	var kind := bike.weapon
	var swinging := bike.attack_anim == "pipe" or bike.attack_anim == "chain"
	if swinging:
		kind = bike.attack_anim
	_pipe.visible = kind == "pipe"
	_chain.visible = kind == "chain"
	if kind == "":
		return
	var chest: Transform3D = _joint["chest"]
	var side := 1.0 if bike.attack_side >= 0 else -1.0
	var i := 1 if side > 0.0 else 0
	var fore: Transform3D = _joint["forearm%d" % i]
	var fist := fore * Vector3(0, -_arm.y - 0.055, -0.005)
	var e := _swing_env() if swinging else Vector3.ZERO
	if kind == "pipe":
		if not swinging or e.z < 0.12:
			# Slung across the back.
			_pipe.transform = chest * Transform3D(Basis(Vector3.BACK, 0.72), Vector3(-0.21, 0.42, 0.172))
		else:
			var raised := Vector3(side * 0.10, 0.80, 0.60)
			var struck := Vector3(side * 0.95, -0.12, -0.35)
			var dir := raised.slerp(struck, clampf(e.y, 0.0, 1.0)).normalized()
			_pipe.transform = Transform3D(_swing(-dir), fist)
		return
	var mm := _chain.multimesh
	if not swinging:
		# Worn like a sash, shoulder to hip.
		for j in LINKS:
			var a := TAU * j / LINKS
			var on := chest * (Basis(Vector3.BACK, 0.75) * Vector3(cos(a) * 0.205, 0, sin(a) * 0.150) + Vector3(0, 0.27, 0.0))
			_cp[j] = on
			_cq[j] = on
		_place_links(mm, true, chest)
		return
	# Verlet rope in rider space: the fist whips it round, the wind pulls it back.
	var steps := 3
	var h := minf(dt, 0.033) / steps
	for st in steps:
		for j in range(1, LINKS):
			var was := _cp[j]
			var pull := Vector3(0, -9.0, 5.0)
			if e.x > 0.3:
				pull += Vector3(cos(_clock * 17.0 * side - j * 0.10), 0.35, sin(_clock * 17.0 * side - j * 0.10)) * 60.0
			pull += Vector3(side * 190.0, -75.0, -30.0) * e.y
			_cp[j] += (_cp[j] - _cq[j]) * 0.965 + pull * h * h
			_cq[j] = was
		_cp[0] = fist
		for it in 8:
			for j in range(1, LINKS):
				var d := _cp[j] - _cp[j - 1]
				var off := d * (1.0 - LINK_GAP / maxf(d.length(), 0.0001))
				if j == 1:
					_cp[j] -= off
				else:
					_cp[j] -= off * 0.5
					_cp[j - 1] += off * 0.5
			_cp[0] = fist
	_place_links(mm, false, chest)


func _place_links(mm: MultiMesh, loop: bool, chest: Transform3D) -> void:
	for j in LINKS:
		var a := _cp[j]
		var b := _cp[(j + 1) % LINKS] if loop else _cp[mini(j + 1, LINKS - 1)]
		if not loop and j == LINKS - 1:
			b = a + (a - _cp[j - 1])
		var y := (b - a).normalized() if a.distance_to(b) > 0.0001 else Vector3.UP
		var t := Transform3D(_swing(y) * Basis(Vector3.UP, PI * 0.5 * (j % 2)), (a + b) * 0.5)
		if loop:
			t.basis = t.basis.scaled_local(Vector3(1, a.distance_to(b) / LINK_GAP, 1))
		mm.set_instance_transform(j, t)
