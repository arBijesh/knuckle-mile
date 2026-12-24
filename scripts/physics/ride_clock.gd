class_name RideClock
extends RefCounted
## Turns uneven frame times into whole 120 Hz ticks, so riding is the same at any frame rate.
## Use one clock for the whole race and give every tick the same input within a frame.
## Not needed when bikes are stepped from _physics_process with 120 physics ticks per second.

const HZ := 120
const TICK := 1.0 / HZ
const MAX_TICKS := 12          ## a long hitch slows the game down rather than jumping it

var _left := 0.0


## Ticks to run for this frame.
func ticks(delta: float) -> int:
	if not is_finite(delta) or delta <= 0.0:
		return 0
	_left += delta * HZ
	var n := int(_left + 0.0001)
	_left -= n
	if n > MAX_TICKS:
		_left = 0.0
		return MAX_TICKS
	return n


## 0..1 of the way to the next tick, for smoothing what is drawn.
func blend() -> float:
	return clampf(_left, 0.0, 1.0)
