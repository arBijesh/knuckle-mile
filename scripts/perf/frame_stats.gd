class_name FrameStats
extends RefCounted
## Frame-time statistics, shared by the overlay and the benchmark. All inputs are milliseconds.

## Percentile p (0..1) of an already sorted array.
static func pct(sorted: PackedFloat32Array, p: float) -> float:
	if sorted.is_empty():
		return 0.0
	return sorted[clampi(ceili(p * sorted.size()) - 1, 0, sorted.size() - 1)]


static func mean(a: PackedFloat32Array, from := 0) -> float:
	if from >= a.size():
		return 0.0
	var sum := 0.0
	for i in range(from, a.size()):
		sum += a[i]
	return sum / (a.size() - from)


## median, p95, p99, worst (ms), avg_fps, and low1_fps: the frame rate over the slowest 1% of frames.
static func summary(ms: PackedFloat32Array) -> Dictionary:
	var s := ms.duplicate()
	s.sort()
	var avg := mean(s)
	var tail := maxi(1, ceili(s.size() * 0.01))
	var low := mean(s, s.size() - tail) if s.size() else 0.0
	return {
		"frames": s.size(), "median_ms": pct(s, 0.5), "p95_ms": pct(s, 0.95), "p99_ms": pct(s, 0.99),
		"worst_ms": pct(s, 1.0), "avg_fps": 1000.0 / avg if avg > 0.0 else 0.0,
		"low1_fps": 1000.0 / low if low > 0.0 else 0.0,
	}
