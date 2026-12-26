extends RefCounted
## Everything the rider does away from the saddle: tumble, get up, run, lift the bike, climb on.
## Poses are given as targets for pelvis, chest, head, wrists and ankles in the space of
## BikeBase.rider_transform() ("ground space": origin on the road under him, -Z = the way he faces).
## Feet on the ground are kept in world space by Gait, so they cannot slide.

const BALL := Vector3(0, -0.085, -0.13)     ## ball of the foot as seen from the ankle

## Offsets into a key: one flat array per key, so every channel is interpolated the same way.
const CH := {"p": [0, 3], "pel": [3, 4], "ch": [7, 4], "hd": [11, 4], "hl": [15, 3], "hr": [18, 3],
	"fl": [21, 3], "fr": [24, 3], "toe": [27, 2], "flat": [29, 2], "ku": [31, 1], "kb": [32, 1]}
const SIZE := 33
## Orientations are [yaw, roll, forward pitch, twist about the long axis]. x > 0 is his right.
const FROM_FRONT := [
	[0.0, {"p": [0, .125, 0], "pel": [0, 0, 1.53, 0], "ch": [0, 0, 1.56, 0], "hd": [.75, 0, 1.40, 0], "hl": [-.46, .06, -.66], "hr": [.46, .06, -.42],
		"fl": [-.17, .11, .86], "fr": [.15, .11, .86], "toe": [2.3, 2.3], "flat": [1, 1], "ku": [-.3], "kb": [1]}],
	[0.22, {"p": [0, .13, .01], "ch": [0, 0, 1.45, 0], "hd": [.15, 0, 1.0, 0], "hl": [-.36, .06, -.38], "hr": [.36, .06, -.38]}],
	[0.48, {"p": [0, .34, .10], "pel": [0, 0, 1.28, 0], "ch": [0, 0, 1.18, 0], "hd": [0, 0, .75, 0], "fr": [.14, .15, .55], "toe": [1.9, 1.5], "kb": [.5]}],
	[0.72, {"p": [0, .47, .13], "pel": [0, 0, 1.12, 0], "ch": [0, 0, 1.22, 0], "hd": [0, 0, .55, 0], "fr": [.13, .085, -.12], "fl": [-.13, .13, .56], "toe": [1.3, 0], "kb": [0]}],
	[0.92, {"p": [0, .56, .05], "pel": [0, 0, .62, 0], "ch": [0, 0, .80, 0], "hd": [0, 0, .20, 0], "hr": [.17, .56, -.24], "hl": [-.26, .42, -.22], "flat": [0, 0], "fl": [-.13, .14, .50], "toe": [1.2, 0]}],
	[1.12, {"p": [0, .80, -.03], "pel": [0, 0, .32, 0], "ch": [0, 0, .45, 0], "hd": [0, 0, .05, 0], "hr": [.24, .80, -.20], "hl": [-.27, .82, -.10], "fl": [-.12, .16, .28], "toe": [.6, 0]}],
	[1.2, {"p": [0, .865, -.05], "pel": [0, 0, .20, 0], "ch": [0, 0, .28, 0], "hr": [.25, .86, -.14], "hl": [-.26, .88, -.06], "fl": [-.12, .10, .16], "toe": [.15, 0]}],
]
const FROM_BACK := [
	[0.0, {"p": [0, .125, .30], "pel": [0, 0, -1.50, 0], "ch": [0, 0, -1.50, 0], "hd": [.35, 0, -1.30, 0], "hl": [-.46, .06, .55], "hr": [.44, .06, .30],
		"fl": [-.17, .10, -.53], "fr": [.15, .10, -.53], "toe": [-1.2, -1.2], "flat": [1, 1], "ku": [.5], "kb": [1]}],
	[0.20, {"ch": [0, 0, -1.25, 0], "hd": [.1, 0, -.85, 0], "hl": [-.34, .06, .62], "hr": [.36, .06, .55], "fr": [.14, .10, -.40], "toe": [-1.0, -.4], "kb": [.6]}],
	[0.46, {"p": [0, .13, .28], "pel": [0, 0, -.60, 0], "ch": [0, 0, -.38, 0], "hd": [0, 0, -.05, 0], "hl": [-.32, .06, .56], "hr": [.33, .20, .30], "flat": [1, 0], "fr": [.13, .085, -.12], "fl": [-.15, .10, -.36], "toe": [-.5, 0], "kb": [0]}],
	[0.70, {"p": [0, .25, .19], "pel": [0, 0, .05, 0], "ch": [0, 0, .60, 0], "hd": [0, 0, .15, 0], "hl": [-.30, .34, .12], "hr": [.24, .55, -.34], "flat": [0, 0], "fl": [-.14, .085, -.04], "toe": [0, 0]}],
	[0.92, {"p": [0, .50, .08], "pel": [0, 0, .62, 0], "ch": [0, 0, .85, 0], "hd": [0, 0, .20, 0], "hl": [-.20, .54, -.20], "hr": [.20, .55, -.26]}],
	[1.12, {"p": [0, .80, -.02], "pel": [0, 0, .32, 0], "ch": [0, 0, .45, 0], "hd": [0, 0, .05, 0], "hr": [.24, .82, -.16], "hl": [-.27, .82, -.12]}],
	[1.2, {"p": [0, .865, -.05], "pel": [0, 0, .20, 0], "ch": [0, 0, .28, 0], "hr": [.25, .86, -.12], "hl": [-.26, .88, -.08]}],
]
## Lying on his left side: rolls onto his front, then as above.
const FROM_SIDE := [
	[0.0, {"p": [0, .165, 0], "pel": [0, 0, 1.52, -1.25], "ch": [0, 0, 1.54, -1.25], "hd": [0, 0, 1.52, -1.15], "hl": [-.05, .06, -.72], "hr": [.12, .07, -.34],
		"fl": [-.05, .10, .78], "fr": [.06, .16, .70], "toe": [1.7, 1.6], "flat": [1, 1], "ku": [-.3], "kb": [1]}],
	[0.28, {"p": [0, .15, .01], "pel": [0, 0, 1.50, -.35], "ch": [0, 0, 1.40, -.25], "hd": [0, 0, 1.05, -.1], "hl": [-.32, .06, -.42], "hr": [.36, .06, -.38], "fl": [-.14, .11, .82], "fr": [.14, .13, .72], "toe": [2.0, 1.9]}],
	[0.50, {"p": [0, .34, .10], "pel": [0, 0, 1.28, 0], "ch": [0, 0, 1.18, 0], "hd": [0, 0, .75, 0], "hl": [-.36, .06, -.38], "fl": [-.17, .11, .84], "fr": [.14, .15, .52], "toe": [1.9, 1.4], "kb": [.5]}],
]

static var _tables: Array = []


class Body:
	var p := Vector3.ZERO
	var q := Quaternion.IDENTITY     ## pelvis
	var c := Quaternion.IDENTITY     ## chest
	var h := Quaternion.IDENTITY     ## head
	var hand: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]    ## wrists
	var foot: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]    ## ankles
	var elbow: Array[Vector3] = [Vector3.BACK, Vector3.BACK]   ## directions
	var knee: Array[Vector3] = [Vector3.FORWARD, Vector3.FORWARD]
	var fb: Array[Quaternion] = [Quaternion.IDENTITY, Quaternion.IDENTITY]
	var flat: Array[float] = [0.0, 0.0]                        ## 1 = palm pressed on the ground
	var curl: Array[float] = [0.45, 0.45]                      ## fingers: 0 open .. 1 round a grip

	func moved(t: Transform3D) -> Body:
		var o := Body.new()
		var r := t.basis.get_rotation_quaternion()
		o.p = t * p
		o.q = r * q
		o.c = r * c
		o.h = r * h
		for i in 2:
			o.hand[i] = t * hand[i]
			o.foot[i] = t * foot[i]
			o.elbow[i] = r * elbow[i]
			o.knee[i] = r * knee[i]
			o.fb[i] = r * fb[i]
			o.flat[i] = flat[i]
			o.curl[i] = curl[i]
		return o

	func toward(o: Body, k: float) -> void:
		p = p.lerp(o.p, k)
		q = q.slerp(o.q, k).normalized()
		c = c.slerp(o.c, k).normalized()
		h = h.slerp(o.h, k).normalized()
		for i in 2:
			hand[i] = hand[i].lerp(o.hand[i], k)
			foot[i] = foot[i].lerp(o.foot[i], k)
			elbow[i] = elbow[i].lerp(o.elbow[i], k)
			knee[i] = knee[i].lerp(o.knee[i], k)
			fb[i] = fb[i].slerp(o.fb[i], k).normalized()
			flat[i] = lerpf(flat[i], o.flat[i], k)
			curl[i] = lerpf(curl[i], o.curl[i], k)

	## The same, but arms and legs are blended as seen from the body, for when he is turning over.
	func toward_limbs(o: Body, k: float, turn := Quaternion()) -> void:
		var arms: Array[Vector3] = []
		for i in 2:
			arms.append((c.inverse() * (hand[i] - p)).lerp(o.c.inverse() * (o.hand[i] - o.p), k))
			arms.append((c.inverse() * elbow[i]).lerp(o.c.inverse() * o.elbow[i], k))
			arms.append((q.inverse() * (foot[i] - p)).lerp(o.q.inverse() * (o.foot[i] - o.p), k))
			arms.append((q.inverse() * knee[i]).lerp(o.q.inverse() * o.knee[i], k))
		var bend := (q.inverse() * c).slerp(o.q.inverse() * o.c, k)
		var soles: Array[Quaternion] = []
		for i in 2:
			soles.append((q.inverse() * fb[i]).slerp(o.q.inverse() * o.fb[i], k))
		var nod := (c.inverse() * h).slerp(o.c.inverse() * o.h, k)
		toward(o, k)
		if turn != Quaternion.IDENTITY:          # the caller knows which way round he goes
			q = turn
		c = (q * bend).normalized()
		h = (c * nod).normalized()
		for i in 2:
			hand[i] = p + c * arms[i * 4]
			elbow[i] = c * arms[i * 4 + 1]
			foot[i] = p + q * arms[i * 4 + 2]
			knee[i] = q * arms[i * 4 + 3]
			fb[i] = (q * soles[i]).normalized()


## Steps the feet. A foot is either planted (its ball stays where it is in the world, the heel
## lifts as the body passes) or swinging toward the place where it will be needed next.
class Gait:
	var ball: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]    ## world
	var way: Array[Vector3] = [Vector3.FORWARD, Vector3.FORWARD]   ## world direction of the toes
	var air: Array[bool] = [false, false]
	var from: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var began: Array[float] = [0.0, 0.0]
	var share: Array[float] = [0.0, 0.0]                       ## 0..1 of the swing
	var heel: Array[float] = [0.0, 0.0]
	var heel0: Array[float] = [0.0, 0.0]
	var bears: Array[float] = [1.0, 1.0]                       ## how much weight it carries
	var phase := 0.0
	var vel := Vector3.ZERO          ## ground space, m/s
	var go := 0.0                    ## 0 walk .. 1 run
	var last := Vector3.ZERO
	var size := 1.0
	var swing := 0.0                 ## + = left leg in front, smoothed; drives the arms

	## Takes over feet that are already on the ground.
	func plant(b: Body, g: Transform3D) -> void:
		for i in 2:
			var f := b.fb[i] * Vector3.FORWARD
			f = Vector3(f.x, 0, f.z).normalized() if Vector2(f.x, f.z).length() > 0.05 else Vector3.FORWARD
			var at := b.foot[i] + f * -BALL.z
			ball[i] = g * Vector3(at.x, 0, at.z)
			way[i] = g.basis * f
			air[i] = false
			heel[i] = clampf((b.foot[i].y - 0.085) * 5.0, 0.0, 0.9)
		last = g.origin
		vel = Vector3.ZERO
		swing = clampf((b.foot[1].z - b.foot[0].z) * 0.85, -1.0, 1.0)
		bears = [1.0, 1.0]
		phase = fposmod((0.5 if b.foot[0].z < b.foot[1].z else 0.0) + 0.58, 1.0)   # the rear foot steps first

	func step(dt: float, g: Transform3D, quick := 0.0) -> void:
		if dt <= 0.0:
			return
		var inv := g.affine_inverse()
		vel = vel.lerp(inv.basis * (g.origin - last) / dt, 1.0 - exp(-30.0 * dt))
		vel.y = 0.0
		last = g.origin
		var v := vel.length()
		var dir := vel / v if v > 0.05 else Vector3.FORWARD
		go = clampf((v - 1.6) / 3.0, 0.0, 1.0)
		var duty := lerpf(0.60, 0.27, go)
		var pace := maxf(lerpf(1.9, 3.2, clampf(v / 5.0, 0.0, 1.0)), quick)   # steps per second
		phase = fposmod(phase + dt * pace * 0.5, 1.0)
		for i in 2:
			var side := -1.0 if i == 0 else 1.0
			var f := fposmod(phase + 0.5 * i, 1.0)
			var rest := Vector3(side * lerpf(0.125, 0.07, go) * size, 0, -0.15 * size)
			var at := inv * ball[i]
			var face := inv.basis * way[i]
			if not air[i]:                        # stays where it was put down, also where the road bends upward
				var off := (at - rest).length()
				var turned := absf(angle_difference(atan2(-face.x, -face.z), -side * 0.12))
				var behind := -(at - rest).dot(dir) if v > 0.05 else 0.0
				var due := f >= duty and f < duty + 0.25 * (1.0 - duty) and (v > 0.15 or off > 0.06 or turned > 0.3)
				if (due and (not air[1 - i] or go > 0.3)) or behind > 0.62 * size:
					air[i] = true
					began[i] = clampf(f, 0.0, 0.8)
					share[i] = 0.0
					heel0[i] = heel[i]
					from[i] = ball[i]
				else:
					heel[i] = lerpf(heel[i], smoothstep(0.10, 0.60, behind) * 1.05, 1.0 - exp(-40.0 * dt))
			if air[i]:
				var length := (1.0 - began[i]) / (pace * 0.5)
				share[i] = minf(1.0, share[i] + dt / length)
				var u := share[i]
				var lead := v * duty / pace * lerpf(0.9, 0.62, go)
				var to := rest + vel * (1.0 - u) * length + dir * lead
				var e := smoothstep(0.0, 1.0, u)
				at = (inv * from[i]).lerp(to, lerpf(u, e, 0.8))
				at.y = pow(sin(PI * pow(u, 0.9)), 1.35) * lerpf(0.07, 0.24, go) * clampf(0.35 + v, 0.5, 1.0) * size
				heel[i] = lerpf(heel0[i] + sin(PI * u) * 0.5 * go, 0.0, smoothstep(0.25, 1.0, u))
				face = face.slerp(Vector3(side * 0.12, 0, -1).normalized(), minf(1.0, dt * 14.0))
				if u >= 1.0:
					air[i] = false
					at.y = 0.0
			bears[i] = move_toward(bears[i], 0.0 if air[i] and share[i] < 0.75 else 1.0, dt * 16.0)     # in reach before it lands
			ball[i] = g * at
			way[i] = (g.basis * Vector3(face.x, 0, face.z)).normalized()

		var ahead := clampf(((inv * ball[1]).z - (inv * ball[0]).z) * 0.85, -1.0, 1.0)
		swing = lerpf(swing, ahead, 1.0 - exp(-10.0 * dt))

	func write(b: Body, g: Transform3D) -> void:
		var inv := g.affine_inverse()
		for i in 2:
			var face := inv.basis * way[i]
			var turn := Basis(Vector3.UP, atan2(-face.x, -face.z)) * Basis(Vector3.RIGHT, -heel[i])
			b.foot[i] = inv * ball[i] - turn * BALL
			b.fb[i] = turn.get_rotation_quaternion()


var gait := Gait.new()
var arm := 0.55
var leg := 0.845
var bones := Vector2(0.42, 0.425)            ## thigh, shin
var shoulder := Vector3(0.18, 0.47, 0)
var hip := Vector3(0.1, -0.03, 0)
var neck := Vector3(0, 0.51, 0)
var size := 1.0
var ground := Transform3D.IDENTITY           ## where ground space is now; set before each pose
var _swing_from := Vector3.ZERO              # world
var _swing_q := Quaternion.IDENTITY


func measure(p_arm: Vector2, p_leg: Vector2, p_shoulder: Vector3, p_hip: Vector3, p_neck: Vector3) -> void:
	arm = p_arm.x + p_arm.y
	leg = p_leg.x + p_leg.y
	bones = p_leg
	shoulder = p_shoulder
	hip = p_hip
	neck = p_neck
	size = leg / 0.845
	gait.size = size


## ---- keys -----------------------------------------------------------------------------------

static func _table(kind: int) -> Array:
	if _tables.is_empty():
		for list: Array in [FROM_FRONT, FROM_BACK, FROM_SIDE + FROM_FRONT.slice(3)]:
			var times := PackedFloat32Array()
			var keys: Array[PackedFloat32Array] = []
			var now := PackedFloat32Array()
			now.resize(SIZE)
			for k: Array in list:
				now = now.duplicate()
				for n: String in k[1]:
					for j: int in CH[n][1]:
						now[CH[n][0] + j] = k[1][n][j]
				times.append(k[0])
				keys.append(now)
			_tables.append([times, keys])
	return _tables[kind]


## Smooth through the keys without overshoot, so a hand that rests between two keys stays put.
static func _sample(table: Array, t: float) -> PackedFloat32Array:
	var times: PackedFloat32Array = table[0]
	var keys: Array = table[1]
	var n := times.size()
	if t <= times[0]:
		return keys[0]
	if t >= times[n - 1]:
		return keys[n - 1]
	var i := 0
	while t > times[i + 1]:
		i += 1
	var w := times[i + 1] - times[i]
	var u := (t - times[i]) / w
	var a: PackedFloat32Array = keys[i]
	var b: PackedFloat32Array = keys[i + 1]
	var a0: PackedFloat32Array = keys[maxi(i - 1, 0)]
	var b1: PackedFloat32Array = keys[mini(i + 2, n - 1)]
	var wa := times[i] - times[maxi(i - 1, 0)]
	var wb := times[mini(i + 2, n - 1)] - times[i + 1]
	var out := PackedFloat32Array()
	out.resize(a.size())
	var u2 := u * u
	var u3 := u2 * u
	for j in a.size():
		var d := (b[j] - a[j]) / w
		var ma := _slope((a[j] - a0[j]) / wa if wa > 0.0 else 0.0, d)
		var mb := _slope(d, (b1[j] - b[j]) / wb if wb > 0.0 else 0.0)
		out[j] = a[j] * (2.0 * u3 - 3.0 * u2 + 1.0) + b[j] * (3.0 * u2 - 2.0 * u3) \
			+ (ma * (u3 - 2.0 * u2 + u) + mb * (u3 - u2)) * w
	return out


static func _slope(d0: float, d1: float) -> float:
	return 0.0 if d0 * d1 <= 0.0 else 2.0 * d0 * d1 / (d0 + d1)


static func _turn(yaw: float, roll: float, pitch: float, twist: float) -> Quaternion:
	return (Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, -roll) * Basis(Vector3.RIGHT, -pitch) * Basis(Vector3.UP, twist)).get_rotation_quaternion()


func _decode(k: PackedFloat32Array, mirror: bool) -> Body:
	var b := Body.new()
	var m := -1.0 if mirror else 1.0
	var flip := Vector3(m, 1, 1) * size
	b.p = Vector3(k[0], k[1], k[2]) * flip
	b.q = _turn(k[3] * m, k[4] * m, k[5], k[6] * m)
	b.c = _turn(k[7] * m, k[8] * m, k[9], k[10] * m)
	b.h = _turn(k[11] * m, k[12] * m, k[13], k[14] * m)
	for i in 2:
		var j := 1 - i if mirror else i
		var side := -1.0 if i == 0 else 1.0
		b.hand[i] = Vector3(k[15 + j * 3], k[16 + j * 3], k[17 + j * 3]) * flip
		b.foot[i] = Vector3(k[21 + j * 3], k[22 + j * 3], k[23 + j * 3]) * flip
		b.fb[i] = Quaternion(Vector3.UP, -side * 0.10) * Quaternion(Vector3.RIGHT, -k[27 + j])
		b.flat[i] = k[29 + j]
		b.curl[i] = 0.45 * (1.0 - b.flat[i])
		b.knee[i] = Vector3(side * 0.12, k[31], -1.0).lerp(b.q * Vector3(side * 0.12, 0, -1), k[32])
	_elbows(b)
	return b


func _elbows(b: Body) -> void:
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		b.elbow[i] = b.c * Vector3(side * 0.25, -0.25, 1.0)


## ---- reach ----------------------------------------------------------------------------------

func _shoulder_at(b: Body, i: int) -> Vector3:
	return b.p + b.c * (shoulder * Vector3(-1.0 if i == 0 else 1.0, 1, 1))


## Moves the hips until planted feet and holding hands can be reached. Weights 0..1.
func _fit(b: Body, hands: Vector2, feet: Vector2) -> void:
	# A foot that is letting go is let further away bit by bit, so the hips do not jump when it leaves the road.
	var far := Vector2.ZERO
	for i in 2:
		var d := (b.foot[i] - (b.p + b.q * (hip * Vector3(-1.0 if i == 0 else 1.0, 1, 1)))).length()
		far[i] = lerpf(maxf(d, leg * 0.955), leg * 0.955, feet[i])     # beyond 0.955 the drawn leg falls short and the foot slides
	for n in 6:
		for i in 2:
			if hands[i] > 0.0:
				var d := b.hand[i] - _shoulder_at(b, i)
				b.p += d.normalized() * maxf(0.0, d.length() - arm * 0.945) * hands[i] * 0.9
		for i in 2:
			if feet[i] > 0.0:
				var d := b.foot[i] - (b.p + b.q * (hip * Vector3(-1.0 if i == 0 else 1.0, 1, 1)))
				b.p += d.normalized() * maxf(0.0, d.length() - far[i])


func _planted() -> Vector2:
	return Vector2(gait.bears[0], gait.bears[1])


## y, but never below the limit, without a corner.
static func _above(y: float, limit: float) -> float:
	var d := (y - limit) / 0.02
	return y if d > 8.0 else limit + 0.02 * log(1.0 + exp(d))


## Nothing sinks into the road while he rolls. floor: where the road is in ground space, below 0 while he flies.
func _above_ground(b: Body, floor_y := 0.0) -> void:
	for i in 2:
		b.hand[i].y = floor_y + _above(b.hand[i].y - floor_y, 0.050)
		b.foot[i].y = floor_y + _above(b.foot[i].y - floor_y, 0.080)
	var low := b.p.y - 0.12
	low = minf(low, (b.p + b.c * neck + b.h * Vector3(0, 0.13, 0)).y - 0.135)
	for i in 2:
		low = minf(low, _shoulder_at(b, i).y - 0.09)
	low -= floor_y
	if low < 0.0:
		b.p.y -= low
	for i in 2:
		_knee_up(b, i, floor_y + 0.085)


## Turns a bent leg about the line from hip to ankle until the knee is off the road.
func _knee_up(b: Body, i: int, limit: float) -> void:
	var root := b.p + b.q * (hip * Vector3(-1.0 if i == 0 else 1.0, 1, 1))
	var d := b.foot[i] - root
	var l := clampf(d.length(), leg * 0.16, leg * 0.999)
	var dir := d.normalized()
	var along := (bones.x * bones.x - bones.y * bones.y + l * l) / (2.0 * l)
	var out := sqrt(maxf(0.0, bones.x * bones.x - along * along))
	var up := Vector3.UP - dir * dir.y
	var now := b.knee[i] - dir * b.knee[i].dot(dir)
	if out < 0.01 or up.length() < 0.05 or now.length() < 0.001:
		return
	now = now.normalized()
	var need := (limit - root.y - dir.y * along) / out
	if now.y >= need:
		return
	var side := dir.cross(up.normalized())
	var c := minf(need / up.length(), 1.0)
	b.knee[i] = up.normalized() * c + side * sqrt(1.0 - c * c) * (1.0 if now.dot(side) >= 0.0 else -1.0)


## ---- phases ---------------------------------------------------------------------------------

func tumble(bike: BikeBase) -> Body:
	var up01 := bike.get_up01()
	var table := _table(bike.land_kind)
	var mirror := bike.land_mirror
	if up01 > 0.0:
		var up := _decode(_sample(table, up01 * BikeBase.GET_UP_TIME), mirror)
		_above_ground(up)
		_fit(up, Vector2(up.flat[0], up.flat[1]), Vector2.ONE * smoothstep(0.6, 0.9, up01))
		return up
	var key: PackedFloat32Array = (table[1] as Array)[0]
	var flat := _decode(key, mirror)
	var turned := clampf(bike.rider_tumble / bike._turn_go, 0.0, 1.0) if bike._planned else 0.0
	var pace := absf(bike.rider_speed)
	var luck := bike._launch * 1.7                              # no two falls alike
	if bike.slide01() >= 1.0 and turned >= 1.0:
		_above_ground(flat)
		return flat
	var left := bike._turn_go - bike.rider_tumble if bike._planned else key[5]
	var over := clampf(absf(bike._turn_go) / TAU, 0.3, 1.0)
	var b := Body.new()
	var spun := _turn(0.0, 0.0, key[5] - left, bike.rider_twist)
	var settle := smoothstep(0.55, 1.0, turned)
	# Thrown loose: he half twists as he goes over, back and head flop, arms and legs swing out on their own.
	var loose := smoothstep(0.0, 0.2, turned) * (1.0 - settle) * over
	var a := bike.rider_tumble
	var way := -1.0 if mirror else 1.0
	spun = spun * Quaternion(Vector3.UP, way * 0.75 * loose * sin(a * 0.55 + 0.4)) * Quaternion(Vector3.BACK, way * 0.22 * loose * sin(a * 0.8 + luck))
	b.q = spun
	b.c = spun * Quaternion(Vector3.RIGHT, loose * (-0.22 + 0.34 * sin(a * 0.9 + luck))) * Quaternion(Vector3.UP, loose * 0.28 * sin(a * 0.7 + 1.0))
	b.h = b.c * Quaternion(Vector3.RIGHT, loose * (-0.22 + 0.30 * sin(a * 0.9 + luck - 0.9))) * Quaternion(Vector3.BACK, loose * 0.25 * cos(a * 0.8 + luck))
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var w := a * 0.95 + i * 2.4 + luck
		var out := Vector3(side * (0.75 + 0.2 * sin(w)), 0.30 + 0.45 * cos(w * 0.8), -0.25 + 0.55 * sin(w + 0.7)).normalized()
		b.hand[i] = b.c * (shoulder * Vector3(side, 1, 1) + out * arm * (0.76 + 0.15 * sin(w * 0.7 + 1.0)))
		out = Vector3(side * (0.24 + 0.14 * cos(w)), -1.0, -0.30 + 0.45 * sin(w + 2.0)).normalized()
		b.foot[i] = b.q * (hip * Vector3(side, 1, 1) + out * leg * (0.78 + 0.16 * cos(w * 0.8 + 1.0)))
		b.knee[i] = b.q * Vector3(side * 0.25, 0, -1)
		b.fb[i] = b.q * Quaternion(Vector3.RIGHT, -0.8)
	_elbows(b)
	b.toward_limbs(flat, settle, spun.slerp(flat.q, smoothstep(0.7, 1.0, turned)).normalized())
	# His middle falls from the saddle to the road under gravity, together with rider_h; then he lies down flat.
	var belly := Vector3(0, 0.2, 0)
	var fall := clampf(bike._slide_t / bike._air, 0.0, 1.0) if bike._planned else 0.0
	var mid := Vector3(0, 0.40 + BikeBase.DROP * (1.0 - fall * fall), 0).lerp(flat.p + flat.q * belly, smoothstep(0.6, 1.0, turned) * fall * fall)
	var floor_y := -bike.rider_h
	var move := mid - b.q * belly - b.p
	# When the feet come round underneath, they buckle, and carry him over only a little.
	var sole := minf(b.foot[0].y, b.foot[1].y) + move.y - floor_y
	move.y += 0.35 * (_above(sole, 0.08) - sole)
	b.p += move
	for i in 2:
		b.hand[i] += move
		b.foot[i] += move
		b.flat[i] = flat.flat[i] * settle
	# The road rattles him while he slides: he rocks on his back or belly, and arms and legs drag and jump.
	var rub := settle * fall * clampf(pace / 14.0, 0.0, 1.0)
	if rub > 0.0:
		var m := bike.rider_s * 0.55 + luck
		var rock := Quaternion(Vector3.FORWARD, rub * (0.10 * sin(m) + 0.05 * sin(m * 2.3 + 1.0)))
		b.q = (rock * b.q).normalized()
		b.c = (Quaternion(Vector3.FORWARD, rub * (0.10 * sin(m - 0.7) + 0.05 * sin(m * 2.3))) * b.c).normalized()
		b.h = (b.h * Quaternion(Vector3.RIGHT, rub * 0.09 * sin(m * 1.7 + 0.5))).normalized()
		for i in 2:
			b.hand[i] += Vector3(0.09 * sin(m * 0.8 + i * 2.1), maxf(0.0, 0.10 * sin(m * 1.3 + i * 2.6)), 0.10 * sin(m * 0.6 + i * 1.3)) * rub
			b.foot[i] += Vector3(0.07 * sin(m * 0.7 + i * 2.4), maxf(0.0, 0.09 * sin(m * 1.1 + i * 2.9)), 0.05 * sin(m * 0.9 + i)) * rub
	_above_ground(b, floor_y)
	return b


## Standing, walking or running, from the feet up.
func on_foot(dt: float, clock: float) -> Body:
	gait.step(dt, ground)
	return _upright(clock)


func _upright(clock: float) -> Body:
	var b := Body.new()
	var go := gait.go
	var v := gait.vel.length()
	var fwd := clampf(-gait.vel.z / 3.0, -0.4, 1.0)
	b.p = Vector3(0, leg + 0.085 - hip.y - 0.045 - 0.05 * go + sin(clock * 2.4) * 0.004, -0.03 - 0.02 * go)
	# Highest while both feet are off the ground, lowest over the planted one.
	b.p.y += sin((gait.phase * 2.0 - lerpf(0.60, 0.27, go)) * TAU) * lerpf(0.010 * clampf(v, 0.0, 1.0), 0.028, go)
	var swing := gait.swing
	var lean := 0.05 + 0.10 * fwd + 0.20 * go
	b.q = _turn(swing * -0.10, 0, lean * 0.6, 0)
	b.c = _turn(swing * 0.20 * maxf(0.3, go), 0, lean, 0)
	b.h = _turn(0, 0, 0.04 + 0.08 * go, 0)
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var q := swing if i == 0 else -swing                  # this arm goes back when its leg is in front
		var hang := Vector3(side * 0.25, 0.86 - 0.02 * absf(q), -0.05 + q * 0.30)
		var pump := Vector3(side * (0.24 - 0.05 * maxf(0.0, -q)), 1.05 + maxf(0.0, -q) * 0.15 - maxf(0.0, q) * 0.06, -0.24 + q * (0.30 if q > 0.0 else 0.22))
		b.hand[i] = hang.lerp(pump, go) * size
		b.knee[i] = Vector3(side * 0.10, 0.15, -1)
		b.elbow[i] = b.c * Vector3(side * 0.35, -0.35, 1.0)
	gait.write(b, ground)
	_fit(b, Vector2.ZERO, _planted())
	return b


## Wrist position for a hand holding something at a point.
func _hold(b: Body, at: Vector3, i: int) -> Vector3:
	return at + (_shoulder_at(b, i) - at).normalized() * 0.075


## Step in, crouch with a straight back, lift with the legs while the bike turns about its tyres,
## then swing the near leg over the tail and sit. ride is the riding pose in ground space; grips
## (left, right) and rail are world points; sprung is the frame of the bodywork. through: a scooter, whose board
## he crosses in front of the seat instead of lifting the leg over the tail.
func remount(bike: BikeBase, dt: float, clock: float, ride: Body, sprung: Transform3D, grips: Array[Vector3], rail_at: Vector3, through := false) -> Body:
	var t := bike.remount_time()
	var high := -bike.crash_side
	var near := 1 if high > 0.0 else 0          # the hand on the near grip, and the foot he stands on
	var other := 1 - near
	var climb := t >= 1.62
	if not climb:
		gait.step(dt, ground, 3.6)
	var b := _upright(clock)
	var inv := ground.affine_inverse()
	var down := clampf(absf(bike.lean) / 1.42, 0.0, 1.0)
	var crouch := smoothstep(0.08, 0.50, t) * smoothstep(0.0, 1.0, minf(1.0, pow(down, 0.8) * 1.05))
	b.p.y = lerpf(b.p.y, 0.52 * size, crouch)
	b.p.z += 0.10 * crouch
	b.q = b.q.slerp(_turn(0, 0, 0.72, 0), crouch)
	b.c = b.c.slerp(_turn(0, 0, 0.98, 0), crouch)
	b.h = b.h.slerp(_turn(0, 0, 0.72, 0), maxf(crouch, 0.35 * (1.0 - smoothstep(1.5, 2.0, t))) * smoothstep(0.0, 0.3, t))
	for i in 2:
		b.knee[i] = Vector3((-1.0 if i == 0 else 1.0) * lerpf(0.10, 0.55, crouch), 0.3, -1)
	var grip := inv * grips[near]
	var far_grip := inv * grips[other]
	var rail := inv * rail_at
	var take := smoothstep(0.20, 0.50, t)
	var leave := smoothstep(1.28, 1.62, t)
	# Put the hands where they hold, then bring the body within reach of them.
	var stoop := Vector3(0, -0.40, -0.30) * crouch * size
	var free: Array[Vector3] = [b.hand[0] + stoop, b.hand[1] + stoop]
	for n in 3:
		b.hand[near] = free[near].lerp(_hold(b, grip, near), take)
		var second := _hold(b, rail, other).lerp(_hold(b, far_grip, other) + Vector3(0, 0.16 * sin(leave * PI), 0), leave)
		b.hand[other] = free[other].lerp(second, take)
		var w := Vector2.ZERO
		w[near] = take
		w[other] = take * (1.0 - sin(leave * PI) * 0.8)
		_fit(b, w, _planted())
	_elbows(b)
	b.curl[near] = lerpf(0.3, 1.0, smoothstep(0.42, 0.55, t))
	b.curl[other] = b.curl[near] * (1.0 - 0.8 * sin(leave * PI))
	if not climb:
		_swing_from = ground * b.foot[other]
		_swing_q = ground.basis.get_rotation_quaternion() * b.fb[other]
		return b
	# Over the tail, in the frame of the bike.
	var over := sin(clampf((t - 1.62) / 0.62, 0.0, 1.0) * PI)
	var stood := b.foot[near]
	var stood_q := b.fb[near]
	var hands := smoothstep(1.7, 2.2, t)
	var near_hand := _hold(b, grip, near)
	var far_hand := _hold(b, far_grip, other)
	b.toward(ride, smoothstep(1.62, 2.28, t))
	b.p.y += 0.10 * over
	b.c = b.c * Quaternion(Vector3.RIGHT, -0.22 * over)
	b.hand[near] = near_hand.lerp(ride.hand[near], hands)
	b.hand[other] = far_hand.lerp(ride.hand[other], hands)
	var to_foot := smoothstep(1.96, 2.36, t)
	b.foot[near] = stood.lerp(ride.foot[near], to_foot) + Vector3(0, 0.05 * sin(to_foot * PI), 0)
	b.fb[near] = stood_q.slerp(ride.fb[near], to_foot)
	var top := maxf(1.13, (sprung.affine_inverse() * rail_at).y + 0.27)      # clears the tail
	var points: Array[PackedFloat32Array] = []
	var way: Array[Vector3] = [Vector3(high * 0.40, top - 0.45, 0.72), Vector3(high * 0.04, top, 0.88), Vector3(-high * 0.34, 0.80, 0.52)]
	if through:
		way = [Vector3(high * 0.36, 0.36, 0.02), Vector3(high * 0.16, 0.50, -0.10), Vector3(-high * 0.04, 0.47, -0.13)]
	for at: Vector3 in [_swing_from, sprung * way[0], sprung * way[1], sprung * way[2], ground * ride.foot[other]]:
		points.append(PackedFloat32Array([at.x, at.y, at.z]))
	var now := _sample([PackedFloat32Array([1.62, 1.80, 1.97, 2.13, 2.36]), points], t)
	b.foot[other] = inv * Vector3(now[0], now[1], now[2])
	b.fb[other] = (ground.basis.get_rotation_quaternion().inverse() * _swing_q).slerp(_turn(0, 0, 0.15 if through else 0.9, 0), smoothstep(1.62, 1.85, t)) \
		.slerp(ride.fb[other], smoothstep(2.0, 2.34, t))
	b.knee[other] = Vector3(high * -0.15, 0.1, -1).lerp(Vector3(0.0, 0.5, -1.0) if through else Vector3(-high * 0.9, 0.35, -0.5), over).lerp(ride.knee[other], smoothstep(2.1, 2.36, t))
	var stand := Vector2.ZERO
	stand[near] = 1.0 - smoothstep(1.74, 2.16, t)
	_fit(b, Vector2.ONE * (1.0 - smoothstep(2.3, 2.4, t)), stand)
	return b


## Walks beside a wreck with one hand on the bar and one on the tail.
func push(bike: BikeBase, dt: float, clock: float, grips: Array[Vector3], rail_at: Vector3) -> Body:
	gait.step(dt, ground)
	var b := _upright(clock)
	var near := 1 if bike.crash_side < 0.0 else 0
	var inv := ground.affine_inverse()
	b.c = b.c * Quaternion(Vector3.RIGHT, -0.22)
	b.hand[near] = _hold(b, inv * grips[near], near)
	b.hand[1 - near] = _hold(b, inv * rail_at, 1 - near)
	_fit(b, Vector2.ONE, _planted())
	_elbows(b)
	b.curl = [1.0, 1.0]
	return b
