extends Node
## Number plates: godot --headless --path . scenes/test_plates.tscn
## Every number has the shape of Tamil Nadu, the player's is his own, none comes twice in a race, front and rear are the same,
## and a number stays with its vehicle and with the plate that is torn off.

const PlayerNo := "TN 74 BD 2181"
var _bad := 0
var _shape := RegEx.new()


func _ready() -> void:
	_shape.compile(NumberPlates.PATTERN)
	_numbers()
	for venue: String in ["gullcoast", "ironside"]:
		for tier: int in [1, 3]:
			_race(venue, tier)
	_bikes()
	print("PLATES %s" % ("all good" if _bad == 0 else "%d FAILED" % _bad))
	get_tree().quit(1 if _bad > 0 else 0)


func _check(what: String, good: bool) -> void:
	if not good:
		_bad += 1
	print("PLATES %s: %s" % ["ok" if good else "FAILED", what])


func _numbers() -> void:
	var twice := {}
	var wrong := 0
	var kinds: Array = Traffic.KINDS.keys()
	for i: int in 20000:
		var no: String = NumberPlates.of_vehicle(7, i, kinds[i % kinds.size()])
		if _shape.search(no) == null or no == PlayerNo or NumberPlates.unpack(NumberPlates.pack(no)) != no:
			wrong += 1
		twice[no] = int(twice.get(no, 0)) + 1
	_check("20000 numbers have the right shape and survive the way to the shader, %d wrong" % wrong, wrong == 0)
	_check("%d different among 20000" % twice.size(), twice.size() > 19980)
	_check("the player's number", NumberPlates.unpack(NumberPlates.pack(PlayerNo)) == PlayerNo and NumberPlates.PLAYER == PlayerNo)


## A whole line-up with its officers and traffic.
func _race(venue: String, tier: int) -> void:
	var race := Race.new()
	race.autopilot = true
	add_child(race)
	race.setup(venue, tier, 1)
	var seen := {}
	var shape := true
	for b: BikeBase in race.bikes + race.police.officers:
		var no: String = NumberPlates.of_bike(b)
		var m: MeshInstance3D = NumberPlates.on_bike(b.visual)
		shape = shape and _shape.search(no) != null and m != null and _drawn(m) == no
		_check("%s rides %s" % [b.rider_name, no], not seen.has(no) and (no == PlayerNo) == b.is_player)
		seen[no] = true
	for i: int in race.traffic.vehicles.size():          # those too far away to be shown as well
		var no: String = NumberPlates.of_vehicle(race.traffic._rng.seed, i, race.traffic.vehicles[i].kind)
		shape = shape and _shape.search(no) != null and not seen.has(no)
		seen[no] = true
	var on_road: int = race.traffic.vehicles.size()
	var cars := 0
	race.traffic._update_visuals(0.0, 1000)
	for v: Traffic.Vehicle in race.traffic.vehicles:
		if v.node == null:
			continue
		cars += 1
		var no: String = v.node.get_meta("number")
		var plates: Array = v.node.get_meta("plates")
		shape = shape and no == NumberPlates.of_vehicle(race.traffic._rng.seed, race.traffic.vehicles.find(v), v.kind) and not plates.is_empty()
		for e: Array in plates:
			var p: Vector4 = (e[0] as MeshInstance3D).get_instance_shader_parameter(&"plate_no")
			shape = shape and NumberPlates.unpack(p) == no and (p.z > 0.5) != (v.kind in NumberPlates.PRIVATE)
		race.traffic._give(v)
	race.traffic._show_wait = 0.0
	race.traffic._update_visuals(0.0, 1000)
	for v: Traffic.Vehicle in race.traffic.vehicles:
		if v.node != null:
			shape = shape and v.node.get_meta("number") == NumberPlates.of_vehicle(race.traffic._rng.seed, race.traffic.vehicles.find(v), v.kind)
	_check("%s tier %d: %d vehicles, %d of them in sight, all numbers right, none twice, the same after they came back" % [venue, tier, on_road, cars], shape and on_road > 10 and cars > 0)
	race.free()


func _drawn(m: MeshInstance3D) -> String:
	var c: PackedFloat32Array = m.mesh.surface_get_arrays(0)[Mesh.ARRAY_CUSTOM0]
	return NumberPlates.unpack(Vector4(c[0], c[1], c[2], c[3]))


## Every bike of the shop: the number is on the panel, comes off with it and is there again after the repair.
func _bikes() -> void:
	var road := RoadTrack.new()
	add_child(road)
	road.build(Venues.get_venue("saltpan"), 3000.0, 7)
	for d: Dictionary in Bikes.CATALOGUE:
		var b := BikeBase.new()
		b.is_player = true
		add_child(b)
		b.setup(road, d, "You", 100.0, 0.0)
		var v: BikeVisual = b.visual
		var m: MeshInstance3D = NumberPlates.on_bike(v)
		var good: bool = m != null and _drawn(m) == PlayerNo
		v.damage._tear_off(v, "plate", 0)
		var piece: MeshInstance3D = LooseParts._self._pieces[posmod(LooseParts._self._next - 1, LooseParts.MAX)].node
		var last: int = piece.mesh.get_surface_count() - 1
		var c: PackedFloat32Array = piece.mesh.surface_get_arrays(last)[Mesh.ARRAY_CUSTOM0]
		good = good and not m.visible and last > 0 and NumberPlates.unpack(Vector4(c[0], c[1], c[2], c[3])) == PlayerNo
		good = good and piece.get_surface_override_material(last) == NumberPlates.material()
		v.reset_damage()
		_check("%s on %s: number on it, on the torn-off piece, and back after repair" % [d["id"], v._model], good and m.visible)
		b.free()
	road.free()
