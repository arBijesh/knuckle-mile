class_name LooseParts
extends Node3D
## Pieces that broke off a bike: they fly, bounce, slide and stay on the road for a while.
## One pool per race. They move in road coordinates (s, x, h) like the bikes, so they follow every bend.

const MAX := 24
const KEEP := 40.0             ## seconds before a piece is cleared away
const GRAVITY := 9.81
const DRAW_RANGE := 90.0

class Piece:
	var node: MeshInstance3D
	var half := Vector3.ONE
	var s := 0.0
	var x := 0.0
	var h := 0.0
	var v := Vector3.ZERO      # along the road, across it, up
	var turn := Basis.IDENTITY # in the road frame
	var axis := Vector3.RIGHT
	var spin := 0.0
	var age := INF
	var still := true

static var _self: LooseParts

var track: Node3D
var _pieces: Array[Piece] = []
var _next := 0


static func pool(p_track: Node3D, parent: Node) -> LooseParts:
	if not is_instance_valid(_self) or _self.is_queued_for_deletion() or not is_instance_valid(_self.track) or _self.track != p_track:
		if is_instance_valid(_self):
			_self.queue_free()
		_self = LooseParts.new()
		_self.name = "LooseParts"
		_self.track = p_track
		parent.add_child(_self)
	return _self


static func count() -> int:
	var n := 0
	if is_instance_valid(_self):
		for p in _self._pieces:
			n += 1 if p.age < KEEP else 0
	return n


func _ready() -> void:
	for i in MAX:
		var p := Piece.new()
		p.node = MeshInstance3D.new()
		p.node.visible = false
		p.node.visibility_range_end = DRAW_RANGE
		add_child(p.node)
		_pieces.append(p)
	set_physics_process(false)


## at: where the piece is now, in the world. s, x: the bike it comes from. v: along the road, across, up.
func throw(mesh: Mesh, mats: Array[Material], at: Transform3D, s: float, x: float, v: Vector3, spin: float) -> void:
	var p := _pieces[_next]
	_next = (_next + 1) % MAX
	p.node.mesh = mesh
	for i in mesh.get_surface_count():
		p.node.set_surface_override_material(i, mats[i])
	p.half = mesh.get_aabb().size * 0.5
	var frame: Transform3D = track.sample(s)
	var here := frame.affine_inverse() * at
	p.s = s - here.origin.z
	p.x = here.origin.x
	p.h = maxf(here.origin.y, 0.02)
	p.turn = here.basis.orthonormalized()
	p.v = v
	p.axis = Vector3(-1.0, randf_range(-0.6, 0.6), randf_range(-0.6, 0.6)).normalized()
	p.spin = spin
	p.age = 0.0
	p.still = false
	p.node.visible = true
	_place(p)
	set_physics_process(true)


static func clear_all() -> void:
	if is_instance_valid(_self):
		_self.clear()


func clear() -> void:
	for p in _pieces:
		p.age = INF
		p.still = true
		p.node.visible = false


func _physics_process(dt: float) -> void:
	if not is_instance_valid(track):       # the race is gone
		set_physics_process(false)
		queue_free()
		return
	var live := false
	for p in _pieces:
		if p.age >= KEEP:
			continue
		live = true
		p.age += dt
		if p.age >= KEEP:
			p.node.visible = false
		elif not p.still:
			_move(p, dt)
	if not live:
		set_physics_process(false)


func _ground(p: Piece) -> float:
	var g := 0.0
	if track.has_method("surface_offset"):
		g = track.surface_offset(p.s, p.x)
	var b := p.turn
	return g + absf(b.x.y) * p.half.x + absf(b.y.y) * p.half.y + absf(b.z.y) * p.half.z


func _move(p: Piece, dt: float) -> void:
	p.v.z -= GRAVITY * dt
	p.s += p.v.x * dt
	p.x += p.v.y * dt
	p.h += p.v.z * dt
	p.turn = (Basis(p.axis, p.spin * dt) * p.turn).orthonormalized()
	var floor_h := _ground(p)
	if p.h <= floor_h:
		p.h = floor_h
		var hard := -p.v.z
		p.v.z = hard * 0.32 if hard > 0.8 else 0.0
		var flat := Vector2(p.v.x, p.v.y)
		var slow := flat.move_toward(Vector2.ZERO, 7.0 * dt + hard * 0.25)
		p.v.x = slow.x
		p.v.y = slow.y
		p.spin = move_toward(p.spin, slow.length() * 0.8, 40.0 * dt + hard)
		if p.v.z == 0.0:
			# Settles on its widest side.
			p.spin = 0.0 if slow.length() < 3.0 else p.spin
			var thin := p.half.min_axis_index()
			var n: Vector3 = p.turn[thin]
			var up := Vector3.UP if n.y >= 0.0 else Vector3.DOWN
			var off := n.angle_to(up)
			if off > 0.01:
				var ax := n.cross(up)
				ax = ax.normalized() if ax.length() > 0.001 else Vector3.RIGHT
				p.turn = (Basis(ax, minf(off, 6.0 * dt)) * p.turn).orthonormalized()
				p.h = _ground(p)
			elif slow.length() < 0.05:
				p.still = true
	_place(p)


func _place(p: Piece) -> void:
	var frame: Transform3D = track.sample(p.s)
	p.node.global_transform = Transform3D(frame.basis * p.turn, frame * Vector3(p.x, p.h, 0.0))
