class_name BikeDamage
extends RefCounted
## What a bike looks like after its crashes: scraped paint and bare metal, a broken headlight,
## bars knocked out of line, and mirrors, panels, indicators, screen and number plate torn off.
## Damage adds up through the race. Belongs to a BikeVisual, which calls build() and tick().

const SHADER := "shader_type spatial;
render_mode blend_mix, depth_draw_never, diffuse_burley, specular_schlick_ggx;
// Lies over the bike's own materials. wear: scrapes on the left, on the right, at the front, cracks.
instance uniform vec4 wear = vec4(0.0);
uniform sampler2D noise_tex : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 op;
varying vec3 on;
void vertex() { op = VERTEX; on = NORMAL; }
void fragment() {
	vec3 n = normalize(on);
	float side = max(smoothstep(0.02, 0.6, -n.x) * wear.x, smoothstep(0.02, 0.6, n.x) * wear.y);
	side = max(side, smoothstep(0.35, 0.9, -n.z) * wear.z);
	// Whatever sticks out on that side, also seen from above: tank shoulder, edge of the tail.
	side = max(side, 0.8 * max(smoothstep(0.03, 0.13, -op.x) * wear.x, smoothstep(0.03, 0.13, op.x) * wear.y));
	// The tail, which the rider behind and the camera see most.
	side = max(side, smoothstep(0.3, 0.9, n.z) * 0.85 * mix(wear.x, wear.y, smoothstep(-0.06, 0.06, op.x)));
	float streak = texture(noise_tex, vec2(op.z * 0.55 + op.x * 0.3, op.y * 7.0)).r;
	float patchy = texture(noise_tex, op.zy * 1.7 + op.x * 0.4).g;
	float fine = texture(noise_tex, vec2(op.z * 1.3, op.y * 26.0)).r;
	float v = streak * 0.45 + patchy * 0.4 + fine * 0.15;
	float cut = mix(0.78, 0.34, clamp(side, 0.0, 1.0));
	float bare = smoothstep(cut, cut + 0.05, v) * step(0.01, side);
	float edge = smoothstep(cut - 0.07, cut, v) * step(0.01, side);
	float c = texture(noise_tex, op.xy * 1.9 + op.z).r + 0.35 * texture(noise_tex, op.yx * 5.3).g;
	float crack = (1.0 - smoothstep(0.0, 0.018 + fwidth(c), abs(c - 0.66))) * wear.w;
	ALBEDO = mix(mix(vec3(0.06, 0.055, 0.05), vec3(0.42, 0.42, 0.41) * (0.65 + 0.6 * fine), bare), vec3(0.75), crack);
	METALLIC = bare * 0.7 * (1.0 - crack);
	ROUGHNESS = mix(0.8, 0.48, bare);
	ALPHA = clamp(max(max(bare * 0.92, edge * 0.55), crack * 0.85), 0.0, 1.0);
}"

## Pieces that are separate in the models. Boxes in the part's own metres: surface name ("" = any), from, to.
## Entries with "side" exist left and right; the box is given for the right.
const PIECES := {
	"km_suzhal": [
		{"id": "mirror", "on": "Fork", "side": true, "tough": 0.20, "box": [["plastic", Vector3(0.30, 0.28, -0.08), Vector3(0.465, 0.36, -0.02)], ["chrome", Vector3(0.30, 0.28, -0.06), Vector3(0.465, 0.36, -0.02)]]},
		{"id": "blinker", "on": "Fork", "side": true, "tough": 0.32, "box": [["light_signal", Vector3(0.02, -1, -1), Vector3(1, 1, 1)]]},
		{"id": "rear blinker", "on": "Body", "side": true, "tough": 0.45, "box": [["light_signal", Vector3(0.02, 0, 0), Vector3(1, 2, 2)]]},
		{"id": "lower panel", "on": "Body", "side": true, "tough": 0.50, "box": [["paint_primary", Vector3(0.15, 0.49, -0.49), Vector3(0.225, 0.81, -0.18)]]},
		{"id": "panel", "on": "Body", "side": true, "tough": 0.88, "box": [["paint_primary", Vector3(0.14, 0.775, -0.515), Vector3(0.235, 0.90, 0.075)], ["plate", Vector3(0.14, 0.775, -0.515), Vector3(0.245, 0.90, 0.075)], ["metal", Vector3(0.17, 0.79, -0.25), Vector3(0.245, 0.84, -0.02)]]},
		{"id": "plate", "on": "Body", "side": false, "tough": 0.75, "box": [["", Vector3(-0.10, 0.63, 0.845), Vector3(0.10, 0.75, 0.895)]]}],
	"km_classic": [
		{"id": "mirror", "on": "Fork", "side": true, "tough": 0.20, "box": [["chrome", Vector3(0.21, 0.20, -0.13), Vector3(0.44, 0.42, -0.01)]]},
		{"id": "blinker", "on": "Fork", "side": true, "tough": 0.32, "box": [["light_signal", Vector3(0.12, -0.14, -0.11), Vector3(0.20, -0.06, -0.05)], ["chrome", Vector3(0.098, -0.135, -0.10), Vector3(0.19, -0.065, -0.035)]]},
		{"id": "rear blinker", "on": "Body", "side": true, "tough": 0.45, "box": [["light_signal", Vector3(0.06, 0.55, 0.98), Vector3(0.14, 0.63, 1.03)], ["chrome", Vector3(0.03, 0.55, 0.94), Vector3(0.14, 0.63, 1.00)]]},
		{"id": "saree guard", "on": "Body", "side": true, "tough": 0.40, "box": [["chrome", Vector3(0.177, 0.35, 0.47), Vector3(0.197, 0.715, 0.885)]]},
		{"id": "panel", "on": "Body", "side": true, "tough": 0.60, "box": [["paint_primary", Vector3(0.06, 0.47, 0.15), Vector3(0.16, 0.69, 0.39)], ["paint_secondary", Vector3(0.13, 0.47, 0.15), Vector3(0.16, 0.69, 0.39)], ["chrome", Vector3(0.138, 0.47, 0.15), Vector3(0.165, 0.69, 0.39)], ["metal_dark", Vector3(0.150, 0.565, 0.255), Vector3(0.170, 0.595, 0.280)]]},
		{"id": "plate", "on": "Body", "side": false, "tough": 0.75, "box": [["", Vector3(-0.11, 0.405, 1.05), Vector3(0.11, 0.53, 1.10)]]}],
	"km_commuter": [
		{"id": "mirror", "on": "Fork", "side": true, "tough": 0.20, "box": [["plastic", Vector3(0.285, 0.28, -0.13), Vector3(0.42, 0.40, -0.05)], ["chrome", Vector3(0.285, 0.315, -0.11), Vector3(0.415, 0.395, -0.06)]]},
		{"id": "blinker", "on": "Fork", "side": true, "tough": 0.32, "box": [["light_signal", Vector3(0.09, -0.09, -0.145), Vector3(0.18, -0.045, -0.09)], ["plastic", Vector3(0.092, -0.09, -0.145), Vector3(0.18, -0.045, -0.09)]]},
		{"id": "rear blinker", "on": "Body", "side": true, "tough": 0.45, "box": [["light_signal", Vector3(0.04, 0.675, 0.955), Vector3(0.13, 0.715, 1.005)], ["plastic", Vector3(0.041, 0.675, 0.955), Vector3(0.13, 0.715, 1.005)]]},
		{"id": "saree guard", "on": "Body", "side": true, "tough": 0.40, "box": [["metal_dark", Vector3(0.166, 0.395, 0.438), Vector3(0.19, 0.66, 0.84)]]},
		{"id": "shoulder", "on": "Body", "side": true, "tough": 0.55, "box": [["paint_primary", Vector3(0.095, 0.625, -0.34), Vector3(0.142, 0.7695, -0.128)], ["plastic", Vector3(0.112, 0.655, -0.31), Vector3(0.142, 0.735, -0.235)]]},
		{"id": "panel", "on": "Body", "side": true, "tough": 0.65, "box": [["paint_primary", Vector3(0.0875, 0.465, 0.072), Vector3(0.15, 0.728, 0.457)], ["plate", Vector3(0.105, 0.50, 0.115), Vector3(0.15, 0.68, 0.385)], ["paint_secondary", Vector3(0.105, 0.50, 0.115), Vector3(0.15, 0.68, 0.385)], ["plastic", Vector3(0.122, 0.565, 0.155), Vector3(0.155, 0.655, 0.32)], ["chrome", Vector3(0.108, 0.475, 0.095), Vector3(0.147, 0.705, 0.43)]]},
		{"id": "screen", "on": "Fork", "side": false, "tough": 0.70, "box": [["glass", Vector3(-0.105, -0.002, -0.235), Vector3(0.105, 0.16, -0.166)]]},
		{"id": "plate", "on": "Body", "side": false, "tough": 0.75, "box": [["", Vector3(-0.108, 0.545, 1.015), Vector3(0.108, 0.653, 1.060)]]}],
	"km_cafe": [
		{"id": "mirror", "on": "Fork", "side": true, "tough": 0.20, "box": [["chrome", Vector3(0.370, 0.040, -0.030), Vector3(0.470, 0.170, 0.105)]]},
		{"id": "blinker", "on": "Fork", "side": true, "tough": 0.32, "box": [["light_signal", Vector3(0.11, -0.14, -0.12), Vector3(0.20, -0.06, -0.05)], ["chrome", Vector3(0.100, -0.135, -0.105), Vector3(0.19, -0.065, -0.035)]]},
		{"id": "rear blinker", "on": "Body", "side": true, "tough": 0.45, "box": [["light_signal", Vector3(0.05, 0.70, 0.84), Vector3(0.13, 0.77, 0.90)], ["chrome", Vector3(0.028, 0.703, 0.826), Vector3(0.125, 0.768, 0.871)]]},
		{"id": "panel", "on": "Body", "side": true, "tough": 0.60, "box": [["paint_primary", Vector3(0.100, 0.494, 0.140), Vector3(0.142, 0.716, 0.436)], ["paint_secondary", Vector3(0.130, 0.494, 0.140), Vector3(0.142, 0.716, 0.436)], ["chrome", Vector3(0.132, 0.494, 0.140), Vector3(0.145, 0.716, 0.436)]]},
		{"id": "plate", "on": "Body", "side": false, "tough": 0.75, "box": [["plate", Vector3(-0.105, 0.44, 1.02), Vector3(0.105, 0.61, 1.11)], ["plastic", Vector3(-0.105, 0.44, 1.02), Vector3(0.105, 0.61, 1.11)], ["metal", Vector3(-0.105, 0.44, 1.02), Vector3(0.105, 0.61, 1.11)], ["metal_dark", Vector3(-0.105, 0.42, 1.02), Vector3(0.105, 0.63, 1.11)], ["light_brake", Vector3(-0.05, 0.42, 1.02), Vector3(0.05, 0.50, 1.11)]]}],
	"km_scooter": [
		{"id": "mirror", "on": "Fork", "side": true, "tough": 0.20, "box": [["chrome", Vector3(0.246, 0.384, -0.12), Vector3(0.358, 0.49, -0.047)]]},
		{"id": "blinker", "on": "Body", "side": true, "tough": 0.32, "box": [["light_signal", Vector3(0.148, 0.79, -0.396), Vector3(0.207, 0.853, -0.366)], ["chrome", Vector3(0.14, 0.787, -0.39), Vector3(0.211, 0.857, -0.349)]]},
		{"id": "rear blinker", "on": "Body", "side": true, "tough": 0.45, "box": [["light_signal", Vector3(0.089, 0.485, 0.869), Vector3(0.134, 0.54, 0.915)], ["chrome", Vector3(0.067, 0.48, 0.847), Vector3(0.134, 0.544, 0.914)]]},
		{"id": "panel", "on": "Body", "side": true, "tough": 0.55, "box": [["paint_primary", Vector3(0.098, 0.304, 0.154), Vector3(0.242, 0.673, 0.888)], ["rubber", Vector3(0.095, 0.300, 0.150), Vector3(0.212, 0.676, 0.892)], ["paint_secondary", Vector3(0.18, 0.38, 0.34), Vector3(0.246, 0.60, 0.56)], ["plastic", Vector3(0.18, 0.38, 0.19), Vector3(0.246, 0.60, 0.56)], ["chrome", Vector3(0.18, 0.38, 0.19), Vector3(0.246, 0.61, 0.80)], ["metal_dark", Vector3(0.185, 0.45, 0.75), Vector3(0.225, 0.49, 0.79)]]},
		{"id": "screen", "on": "Fork", "side": false, "tough": 0.70, "box": [["glass", Vector3(-0.108, 0.264, -0.163), Vector3(0.108, 0.468, -0.075)], ["plastic", Vector3(-0.108, 0.263, -0.165), Vector3(0.108, 0.468, -0.075)]]},
		{"id": "plate", "on": "Body", "side": false, "tough": 0.75, "box": [["", Vector3(-0.11, 0.317, 0.951), Vector3(0.11, 0.426, 0.99)]]},
		{"id": "spare", "on": "Body", "side": false, "tough": 0.92, "box": [["", Vector3(-0.245, 0.53, 0.815), Vector3(0.245, 1.02, 1.06)]]}],
	"km_naked": [
		{"id": "mirror", "on": "Fork", "side": true, "tough": 0.20, "box": [["plastic", Vector3(0.32, 0.31, -0.12), Vector3(0.45, 0.40, -0.04)], ["chrome", Vector3(0.31, 0.31, -0.10), Vector3(0.44, 0.40, -0.04)]]},
		{"id": "blinker", "on": "Fork", "side": true, "tough": 0.32, "box": [["light_signal", Vector3(0.02, -1, -1), Vector3(1, 1, 1)]]},
		{"id": "rear blinker", "on": "Body", "side": true, "tough": 0.45, "box": [["light_signal", Vector3(0.02, 0, 0), Vector3(1, 2, 2)]]},
		{"id": "panel", "on": "Body", "side": true, "tough": 0.55, "box": [["paint_primary", Vector3(0.14, 0.63, -0.43), Vector3(0.22, 0.90, 0.02)]]},
		{"id": "plate", "on": "Body", "side": false, "tough": 0.75, "box": [["", Vector3(-0.10, 0.60, 0.85), Vector3(0.10, 0.72, 0.93)]]}],
	"km_sport": [
		{"id": "mirror", "on": "Body", "side": true, "tough": 0.20, "box": [["paint_secondary", Vector3(0.16, 0.93, -0.62), Vector3(0.42, 1.12, -0.50)], ["chrome", Vector3(0.27, 1.04, -0.54), Vector3(0.42, 1.12, -0.50)]]},
		{"id": "blinker", "on": "Body", "side": true, "tough": 0.32, "box": [["light_signal", Vector3(0.02, 0, -2), Vector3(1, 2, 0)], ["plastic", Vector3(0.20, 0.78, -0.67), Vector3(0.28, 0.82, -0.62)]]},
		{"id": "rear blinker", "on": "Body", "side": true, "tough": 0.45, "box": [["light_signal", Vector3(0.02, 0, 0), Vector3(1, 2, 2)]]},
		{"id": "lower panel", "on": "Body", "side": true, "tough": 0.50, "box": [["paint_primary", Vector3(0.18, 0.40, -0.42), Vector3(0.24, 0.452, -0.04)]]},
		{"id": "screen", "on": "Body", "side": false, "tough": 0.70, "box": [["glass", Vector3(-0.21, 0.89, -0.77), Vector3(0.21, 1.13, -0.39)]]},
		{"id": "plate", "on": "Body", "side": false, "tough": 0.75, "box": [["", Vector3(-0.10, 0.65, 0.93), Vector3(0.10, 0.78, 1.0)]]},
		{"id": "panel", "on": "Body", "side": true, "tough": 0.95, "box": [["paint_primary", Vector3(0.16, 0.458, -0.61), Vector3(0.25, 0.86, 0.04)]]}],
	"km_cruiser": [
		{"id": "mirror", "on": "Fork", "side": true, "tough": 0.20, "box": [["plastic", Vector3(0.265, 0.235, -0.135), Vector3(0.40, 0.32, -0.065)], ["chrome", Vector3(0.265, 0.245, -0.115), Vector3(0.40, 0.32, -0.065)]]},
		{"id": "blinker", "on": "Fork", "side": true, "tough": 0.32, "box": [["light_signal", Vector3(0.02, -1, -1), Vector3(1, 1, 1)], ["plastic", Vector3(0.13, -0.15, -0.09), Vector3(0.22, -0.11, -0.05)]]},
		{"id": "rear blinker", "on": "Body", "side": true, "tough": 0.45, "box": [["light_signal", Vector3(0.02, 0, 0), Vector3(1, 2, 2)], ["plastic", Vector3(0.12, 0.48, 1.09), Vector3(0.20, 0.52, 1.14)]]},
		{"id": "panel", "on": "Body", "side": true, "tough": 0.55, "box": [["paint_primary", Vector3(0.145, 0.51, -0.08), Vector3(0.17, 0.62, 0.04)]]},
		{"id": "plate", "on": "Body", "side": false, "tough": 0.75, "box": [["", Vector3(-0.10, 0.32, 1.17), Vector3(0.10, 0.45, 1.22)]]}],
	"km_adventure": [
		{"id": "mirror", "on": "Fork", "side": true, "tough": 0.20, "box": [["plastic", Vector3(0.275, 0.355, -0.175), Vector3(0.42, 0.45, -0.10)], ["chrome", Vector3(0.28, 0.36, -0.16), Vector3(0.41, 0.45, -0.10)]]},
		{"id": "blinker", "on": "Fork", "side": true, "tough": 0.32, "box": [["light_signal", Vector3(0.02, -1, -1), Vector3(1, 1, 1)]]},
		{"id": "rear blinker", "on": "Body", "side": true, "tough": 0.45, "box": [["light_signal", Vector3(0.02, 0, 0), Vector3(1, 2, 2)]]},
		{"id": "hand guard", "on": "Fork", "side": true, "tough": 0.42, "box": [["plastic", Vector3(0.20, 0.17, -0.17), Vector3(0.44, 0.33, 0.04)]]},
		{"id": "screen", "on": "Body", "side": false, "tough": 0.70, "box": [["glass", Vector3(-0.15, 1.09, -0.70), Vector3(0.15, 1.43, -0.51)]]},
		{"id": "plate", "on": "Body", "side": false, "tough": 0.75, "box": [["", Vector3(-0.10, 0.57, 1.02), Vector3(0.10, 0.71, 1.08)]]},
		{"id": "panel", "on": "Body", "side": true, "tough": 0.90, "box": [["paint_primary", Vector3(0.13, 0.62, -0.59), Vector3(0.23, 1.06, 0.05)], ["paint_secondary", Vector3(0.13, 0.59, -0.33), Vector3(0.21, 0.88, 0.08)]]}],
}
const WARM_FRAMES := 90        ## the scrape layer is drawn this long at the start, so macOS prepares it
const SMOKE_BELOW := 35.0
const SMOKE_RANGE := 70.0
const MAX_TWIST := 0.20        ## radians the bars can end up out of line
const MAX_BEND := 0.09         ## radians the fork can end up leaning

static var _overlay: ShaderMaterial
static var _cuts: Dictionary = {}     # source mesh -> {"base": Mesh, "parts": {id: [Mesh, centre, source surfaces]}}

var wear := Vector4.ZERO       ## scrapes left, right, front; cracks in the lamp
var twist := Basis.IDENTITY    ## bars against the front wheel
var lamp_broken := false
var gone: Dictionary = {}      ## ids of the pieces that came off
var hurt := Vector2.ZERO       ## added-up severity, left and right

var _v: WeakRef
var _pieces: Array = []        # [id, side sign or 0, tough, part node name]
var _shells: Array = []        # [MeshInstance3D, source mesh, node name]
var _hung: Dictionary = {}     # id -> Array[MeshInstance3D]; the first is the nearest level
var _open := false             # meshes swapped for base + pieces
var _falling: Array = []       # [seconds, id, side]
var _health := 100.0
var _warm := 0
var _smoke := 0.0


func build(v: BikeVisual) -> void:
	_v = weakref(v)
	_health = v.bike.bike_health
	_pieces.clear()
	_shells.clear()
	_hung.clear()
	_open = false
	_clean()
	if v.bike.track == null:           # garage and title bikes never crash
		return
	for n: String in ["Body", "Fork", "Slider", "Swing", "Shock", "LightHead"]:
		if v._node.has(n):
			var root: Node3D = v._node[n]
			if root is MeshInstance3D:
				_shells.append([root, (root as MeshInstance3D).mesh, n])
			for c in root.get_children():
				if c is MeshInstance3D and (String(c.name).begins_with(n)):
					_add_levels(c, n)
	if v.using_glb_bike:
		var found := {}
		for e: Array in _shells:
			if e[2] != "LightHead":
				_cut(e[1], v._model, e[2], (e[0] as Node).name != e[2])
				if _cuts.has(e[1]):
					found.merge(_cuts[e[1]]["parts"])
		for d: Dictionary in PIECES.get(v._model, []):
			for side: int in ([-1, 1] if d["side"] else [0]):
				if found.has(_id(d["id"], side)):       # some bikes carry a cover on one side only
					_pieces.append([_id(d["id"], side), side, d["tough"], d["on"]])
	_warm = WARM_FRAMES
	_lay(true)


func _add_levels(m: MeshInstance3D, n: String) -> void:
	_shells.append([m, m.mesh, n])
	for c in m.get_children():
		if c is MeshInstance3D and String(c.name).begins_with(n):
			_add_levels(c, n)


static func _id(what: String, side: int) -> String:
	return what if side == 0 else "%s %s" % ["left" if side < 0 else "right", what]


## Everything back as new.
func reset() -> void:
	_falling.clear()
	_clean()
	if _open:
		for list: Array in _hung.values():
			for m: MeshInstance3D in list:
				if is_instance_valid(m):
					m.free()
		_hung.clear()
		for e: Array in _shells:
			_swap(e[0], e[1])
		_open = false
	_lay(false)
	var v: BikeVisual = _v.get_ref()
	if v != null:
		v.set_headlight(v._headlight)
		NumberPlates.show_on(v, true)


## How far the front wheel stays behind the bars: it leans with the bent fork and takes half of their turn.
func wheel_off() -> Basis:
	var e := twist.get_euler()
	return twist.inverse() * Basis.from_euler(Vector3(0.0, e.y * 0.5, e.z))


func _clean() -> void:
	wear = Vector4.ZERO
	twist = Basis.IDENTITY
	lamp_broken = false
	gone.clear()
	hurt = Vector2.ZERO


## strength 0..1, side the bike lies on.
func add(strength: float, side: float, cause: String) -> void:
	var v: BikeVisual = _v.get_ref()
	if v == null or v.bike.track == null:
		return
	var head_on := cause in ["traffic", "solid", "scenery", "obstacle"]
	var hit := clampf(strength + (0.2 if head_on else 0.0), 0.08, 1.2)
	var i := 0 if side < 0.0 else 1
	hurt[i] += hit
	wear[i] = minf(1.0, wear[i] + 0.25 + hit * 0.45)
	wear[1 - i] = minf(1.0, wear[1 - i] + hit * 0.10)
	wear.z = minf(1.0, wear.z + (0.45 if head_on else 0.12) * hit)
	if hit > 0.3:
		var a := twist.get_euler().y - side * randf_range(0.10, 0.15) * hit
		var r := twist.get_euler().z + side * randf_range(0.045, 0.07) * hit
		twist = Basis.from_euler(Vector3(0.0, clampf(a, -MAX_TWIST, MAX_TWIST), clampf(r, -MAX_BEND, MAX_BEND)))
	if not lamp_broken and hit * randf_range(0.8, 1.2) > (0.55 if head_on else 0.8):
		lamp_broken = true
		wear.w = 1.0
		v.set_headlight(v._headlight)
	for p: Array in _pieces:
		if gone.has(p[0]) or _waiting(p[0]):
			continue
		var load_on: float = maxf(hurt.x, hurt.y) * 0.8 if p[1] == 0 else (hurt.x if p[1] < 0 else hurt.y)
		if load_on * randf_range(0.8, 1.2) >= p[2]:
			_falling.append([randf_range(0.02, 0.10) + float(p[2]) * randf_range(0.2, 0.7), p[0], p[1]])
	_lay(true)


func _waiting(id: String) -> bool:
	for f: Array in _falling:
		if f[1] == id:
			return true
	return false


func tick(dt: float) -> void:
	var v: BikeVisual = _v.get_ref() if _v != null else null
	if v == null or v.bike.track == null:
		return
	var b := v.bike
	if b.bike_health != _health:
		if b.bike_health >= 99.9 and _health < 99.9:
			reset()
		elif b.bike_health < _health and b.is_riding():     # bumps that did not bring it down
			var rub := minf((_health - b.bike_health) * 0.012, 0.1)
			wear.x = minf(1.0, wear.x + rub)
			wear.y = minf(1.0, wear.y + rub)
			_lay(true)
		_health = b.bike_health
	if _warm > 0:
		_warm -= 1
		if _warm == 0 and wear == Vector4.ZERO:
			_lay(false)
	for i in range(_falling.size() - 1, -1, -1):
		_falling[i][0] -= dt
		if _falling[i][0] <= 0.0:
			_tear_off(v, _falling[i][1], _falling[i][2])
			_falling.remove_at(i)
	if b.bike_health < SMOKE_BELOW and b.is_inside_tree():
		_smoke -= dt
		if _smoke <= 0.0:
			_smoke = lerpf(0.09, 0.22, b.bike_health / SMOKE_BELOW)
			var cam := b.get_viewport().get_camera_3d()
			if cam != null and cam.global_position.distance_to(b.global_position) < SMOKE_RANGE:
				var t := v._sprung.global_transform
				Fx.spawn(&"smoke", t * Vector3(0.0, 0.5, 0.1), Vector3.UP, 0.10 + 0.12 * (1.0 - b.bike_health / SMOKE_BELOW),
					-b.global_basis.z * b.speed, Color(0.30, 0.30, 0.31))


## ---- scrapes --------------------------------------------------------------------------------

func _lay(on: bool) -> void:
	if _overlay == null:
		var s := Shader.new()
		s.code = SHADER
		_overlay = ShaderMaterial.new()
		_overlay.shader = s
		_overlay.set_shader_parameter("noise_tex", load("res://assets/shaders/fx_noise.png"))
	for e: Array in _shells:
		if not String((e[0] as Node).name).ends_with("Lod2"):
			_wear_on(e[0], on, e[2] == "LightHead")
	for list: Array in _hung.values():
		if not list.is_empty():
			_wear_on(list[0], on, false)


func _wear_on(m: MeshInstance3D, on: bool, lamp: bool) -> void:
	if not is_instance_valid(m):
		return
	m.material_overlay = _overlay if on else null
	m.set_instance_shader_parameter(&"wear", wear if lamp else Vector4(wear.x, wear.y, wear.z, 0.0))


## ---- pieces ---------------------------------------------------------------------------------

## Splits a mesh once per model: what stays, and each piece on its own, centred.
static func _cut(mesh: Mesh, model: String, on: String, coarse: bool) -> void:
	if mesh == null or _cuts.has(mesh) or not mesh is ArrayMesh:
		return
	var src := mesh as ArrayMesh
	var boxes := {}                       # surface name -> [[id, AABB]]
	var pad := 0.006 if coarse else 0.004
	for d: Dictionary in PIECES.get(model, []):
		if d["on"] != on:
			continue
		for side: int in ([-1, 1] if d["side"] else [0]):
			for q: Array in d["box"]:
				var lo: Vector3 = q[1]
				var hi: Vector3 = q[2]
				if side < 0:
					var keep := lo.x
					lo.x = -hi.x
					hi.x = -keep
				if not boxes.has(q[0]):
					boxes[q[0]] = []
				boxes[q[0]].append([_id(d["id"], side), AABB(lo, hi - lo).grow(pad)])
	var base := ArrayMesh.new()
	var made := {}                        # id -> Array of [arrays, format, material, source surface]
	for i in src.get_surface_count():
		var arrays := src.surface_get_arrays(i)
		var own := src.surface_get_material(i)
		var n := src.surface_get_name(i)
		if own != null and own.resource_name != "":
			n = own.resource_name
		var flags := src.surface_get_format(i) & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES
		var inside: Array = boxes.get(n, []) + boxes.get("", [])
		if not inside.is_empty():
			arrays = _split(arrays, inside, made, flags, own, i)
		base.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
		base.surface_set_material(i, own)
		base.surface_set_name(i, src.surface_get_name(i))
	var parts := {}
	for id: String in made:
		var box := AABB()
		for k in (made[id] as Array).size():
			var pts: PackedVector3Array = made[id][k][0][Mesh.ARRAY_VERTEX]
			for j in pts.size():
				box = AABB(pts[j], Vector3.ZERO) if k == 0 and j == 0 else box.expand(pts[j])
		var centre := box.get_center()
		var m := ArrayMesh.new()
		var from: Array[int] = []
		for k in (made[id] as Array).size():
			var a: Array = made[id][k][0]
			var pts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			for j in pts.size():
				pts[j] -= centre
			a[Mesh.ARRAY_VERTEX] = pts
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, made[id][k][1])
			m.surface_set_material(k, made[id][k][2])
			from.append(made[id][k][3])
		parts[id] = [m, centre, from]
	_cuts[mesh] = {"base": base, "parts": parts}


## Takes whole loose shells only: a triangle joined to anything outside its box stays on the bike.
static func _split(arrays: Array, boxes: Array, made: Dictionary, flags: int, own: Material, surface: int) -> Array:
	var pts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	if idx.is_empty():
		return arrays
	var label := PackedByteArray()
	label.resize(pts.size())
	for j in pts.size():
		for k in boxes.size():
			if (boxes[k][1] as AABB).has_point(pts[j]):
				label[j] = k + 1
				break
	var stay := PackedInt32Array()
	var maybe: Array[PackedInt32Array] = []
	maybe.resize(boxes.size() + 1)
	var fixed := {}                       # corner positions that belong to the rest of the bike
	for t in range(0, idx.size(), 3):
		var a := label[idx[t]]
		if a != 0 and a == label[idx[t + 1]] and a == label[idx[t + 2]]:
			maybe[a].append(t)
			continue
		for c in 3:
			stay.append(idx[t + c])
			if label[idx[t + c]] != 0:
				fixed[pts[idx[t + c]].snappedf(0.0002)] = true
	for k in range(1, maybe.size()):
		var changed := not fixed.is_empty()
		while changed:
			changed = false
			var left := PackedInt32Array()
			for t in maybe[k]:
				var p0 := pts[idx[t]].snappedf(0.0002)
				var p1 := pts[idx[t + 1]].snappedf(0.0002)
				var p2 := pts[idx[t + 2]].snappedf(0.0002)
				if fixed.has(p0) or fixed.has(p1) or fixed.has(p2):
					fixed[p0] = true; fixed[p1] = true; fixed[p2] = true
					for c in 3:
						stay.append(idx[t + c])
					changed = true
				else:
					left.append(t)
			maybe[k] = left
		if maybe[k].is_empty():
			continue
		var id: String = boxes[k - 1][0]
		if not made.has(id):
			made[id] = []
		made[id].append([_subset(arrays, maybe[k]), flags, own, surface])
	if stay.is_empty():                   # keeps the surface numbers as they were
		stay = PackedInt32Array([idx[0], idx[0], idx[0]])
	var out := arrays.duplicate()
	out[Mesh.ARRAY_INDEX] = stay
	return out


static func _subset(arrays: Array, tris: PackedInt32Array) -> Array:
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var count := (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var new_of := {}
	var old := PackedInt32Array()
	var order := PackedInt32Array()
	for t in tris:
		for c in 3:
			var j := idx[t + c]
			if not new_of.has(j):
				new_of[j] = old.size()
				old.append(j)
			order.append(new_of[j])
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	for a in Mesh.ARRAY_MAX:
		if arrays[a] == null or a == Mesh.ARRAY_INDEX:
			continue
		var from: Variant = arrays[a]
		var width: int = from.size() / count
		var to: Variant = from.slice(0, 0)
		for j in old:
			for w in width:
				to.append(from[j * width + w])
		out[a] = to
	out[Mesh.ARRAY_INDEX] = order
	return out


func _swap(m: MeshInstance3D, mesh: Mesh) -> void:
	var mats: Array[Material] = []
	for i in m.mesh.get_surface_count():
		mats.append(m.get_surface_override_material(i))
	m.mesh = mesh
	for i in mats.size():
		m.set_surface_override_material(i, mats[i])


## From now on the bike is drawn as its base plus the pieces that still hold.
func _open_up() -> void:
	_open = true
	for e: Array in _shells:
		var m: MeshInstance3D = e[0]
		if not _cuts.has(e[1]) or not is_instance_valid(m):
			continue
		var cut: Dictionary = _cuts[e[1]]
		for id: String in cut["parts"]:
			var p: Array = cut["parts"][id]
			var c := MeshInstance3D.new()
			c.mesh = p[0]
			c.position = p[1]
			for k in (p[2] as Array).size():
				c.set_surface_override_material(k, m.get_surface_override_material(p[2][k]))
			c.visibility_range_begin = m.visibility_range_begin
			c.visibility_range_begin_margin = m.visibility_range_begin_margin
			c.visibility_range_end = m.visibility_range_end
			c.visibility_range_end_margin = m.visibility_range_end_margin
			m.add_child(c)
			if not _hung.has(id):
				_hung[id] = []
			_hung[id].append(c)
		_swap(m, cut["base"])
	_lay(true)


func _tear_off(v: BikeVisual, id: String, side: int) -> void:
	if not _open:
		_open_up()
	gone[id] = true
	if id == "plate":
		NumberPlates.show_on(v, false)
	var list: Array = _hung.get(id, [])
	_hung.erase(id)
	for i in list.size():
		var m: MeshInstance3D = list[i]
		if i == 0 and v.bike.is_inside_tree():
			var mats: Array[Material] = []
			for k in m.mesh.get_surface_count():
				mats.append(m.get_active_material(k))
			var b := v.bike
			var pool := LooseParts.pool(b.track, b.get_parent())
			var out := float(side) if side != 0 else b.crash_side
			var go := maxf(b.speed, 2.0) * randf_range(0.75, 1.05)
			var piece: Mesh = NumberPlates.with_number(v, m, mats) if id == "plate" else m.mesh
			pool.throw(piece, mats, m.global_transform.orthonormalized(), b.s, b.x,
				Vector3(go, b.lateral_v * 0.6 + out * randf_range(0.6, 2.6), randf_range(1.0, 3.2)), clampf(go * 0.9, 4.0, 22.0))
		m.queue_free()
