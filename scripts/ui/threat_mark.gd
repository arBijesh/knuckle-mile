class_name ThreatMark
extends Control
## A blow is coming from this side: three bend-sign arrows pointing at the player, lit one after another
## until it lands. Under them, only when it can be done, how to take the weapon out of the rival's hand.

const ARROW := Vector2(46, 128)
const STEP := 50.0
const FADE := 0.12

var side := 1                ## -1 on the left of the screen, 1 on the right
var from: Object             ## the attacker; the mark goes away when his swing is over
var _t := 0.0
var _windup := 0.45
var _until := 0.0
var _hint: PanelContainer
var _key: Label


static func make(on_side: int) -> ThreatMark:
	var m := ThreatMark.new()
	m.side = on_side
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.anchor_left = 0.5 + on_side * 0.245
	m.anchor_right = m.anchor_left
	m.anchor_top = 0.47
	m.anchor_bottom = 0.47
	m._hint = UIKit.panel(Color(UIKit.NIGHT, 0.78), 12)
	m._hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := UIKit.hbox(12)
	var cap := UIKit.panel(UIKit.PAINT, 4)
	m._key = UIKit.label("", 32, UIKit.INK, "display")
	m._key.custom_minimum_size.x = 36
	m._key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.add_child(m._key)
	row.add_child(cap)
	row.add_child(UIKit.label("Punch to grab", 30))
	m._hint.add_child(row)
	m._hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	m._hint.position.y = ARROW.y * 0.5 + 16.0
	m.add_child(m._hint)
	m.visible = false
	return m


func start(attacker: Object, windup: float, seconds: float, can_grab: bool) -> void:
	from = attacker
	_t = 0.0
	_windup = maxf(windup, 0.05)
	_until = maxf(seconds, _windup) + FADE
	_key.text = "J" if InputSetup.pad < 0 else "X"
	_hint.visible = can_grab
	modulate.a = 1.0
	visible = true
	queue_redraw()


func tick(dt: float) -> void:
	if not visible:
		return
	_t += dt
	# Weapon taken, or the rider went down: nothing is coming any more.
	if is_instance_valid(from) and String(from.get("attack_anim")) == "":
		_until = minf(_until, _t + FADE)
		from = null
	modulate.a = clampf((_until - _t) / FADE, 0.0, 1.0)
	visible = _t < _until
	queue_redraw()


func _draw() -> void:
	# The outermost arrow is lit from the start and the innermost just before the blow.
	var lit := 1 + int(clampf(_t / _windup, 0.0, 0.99) * 3.0)
	for i in 3:
		var x := (1 - i) * STEP * side
		var on := i < lit
		_arrow(x, 7.0, Color(UIKit.NIGHT, 0.85 if on else 0.45))
		_arrow(x, 0.0, UIKit.CORAL if on else Color(UIKit.CORAL, 0.22))


func _arrow(x: float, grow: float, c: Color) -> void:
	var w := ARROW.x * 0.5
	var h := ARROW.y * 0.5 + grow
	var thick := 13.0 + grow * 1.3
	var tip := -side * w
	draw_colored_polygon(PackedVector2Array([Vector2(x - tip - thick, -h), Vector2(x - tip + thick, -h), Vector2(x + tip + thick, 0),
		Vector2(x - tip + thick, h), Vector2(x - tip - thick, h), Vector2(x + tip - thick, 0)]), c)
