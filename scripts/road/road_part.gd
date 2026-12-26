class_name RoadPart
extends RefCounted
## Base of the files that build one group of things for Scenery (road_hardware, road_boards, road_crossings, town).
## Gives them the road and Scenery's own tools under the same names. They share Scenery's random numbers, so one extra
## _rng call moves everything built after it: new things should make a generator of their own.

var _sc: Scenery = null
var _track: RoadTrack = null
var _venue: Dictionary = {}
var _rng: RandomNumberGenerator = null
var _edge: float = 8.0
var _prop_mat: ShaderMaterial = null
var _font: Font = null
var _clump: FastNoiseLite = null


func _init(sc: Scenery) -> void:
	_sc = sc
	_track = sc._track
	_venue = sc._venue
	_rng = sc._rng
	_edge = sc._edge
	_prop_mat = sc._prop_mat
	_font = sc._font
	_clump = sc._clump


func _put(kind: String, s: float, xf: Transform3D, tint: Color = Color.WHITE, reach: float = Scenery.FAR) -> void:
	_sc._put(kind, s, xf, tint, reach)


func _tag_last(s: float, x: float) -> void:
	_sc._tag_last(s, x)


func _single(mesh: Mesh, xf: Transform3D, reach: float = Scenery.FAR, shadow: bool = true) -> MeshInstance3D:
	return _sc._single(mesh, xf, reach, shadow)


func _group(mesh: Mesh, list: Array) -> MultiMeshInstance3D:
	return _sc._group(mesh, list)


func _stand(s: float, x: float, yaw: float = 0.0) -> Transform3D:
	return _sc._stand(s, x, yaw)


func _near_crossing(s: float, r: float) -> bool:
	return _sc._near_crossing(s, r)
