# Scooter "Ottam Theni 150": wiring notes

Model id `km_scooter`, files `assets/models/bikes/km_scooter.glb`, `_lod1.glb`, `_lod2.glb`. Theni (தேனீ) is the honeybee.
Nothing below is in the game scripts yet. All of it was tried in `bike_visual.gd` and `bike_damage.gd` and taken out again.
Unless a line says otherwise, points are in Godot metres: x to the rider's right, y up, z to the back, origin on the road between the wheels.

## Main figures

| What | Value |
|---|---|
| Wheelbase | 1.320 m: front axle z -0.665, rear axle z +0.655 (`AXLE_Z` in the game is 0.72, 0.69 for all bikes) |
| Tyre radius | 0.236 m, half width 0.050, rim 12 inch; the game's 0.31 makes the wheels turn 24 % too slowly |
| Steering | rake 25.5 degrees; `Fork` node at (0, 0.7668, -0.3841) |
| Seat height | 0.784 m |
| Foot board | top at 0.303 m |
| Swing arm bolt | (0, 0.330, 0.270), spring mounts 0.307 m apart, so `SHOCK_LONG` fits |
| Lean before anything touches | about 48 degrees right (silencer, kick pad) and 50 left at rest; about 41 with the springs 45 mm down |

## Marker nodes

| Node | Where |
|---|---|
| `Seat` / `SeatTop` | (0, 0.786, 0.300) / (0, 0.784, 0.300) |
| `GripL`, `GripR` | under `Fork`; on the bike (±0.2715, 1.001, -0.2455) |
| `PegL`, `PegR` | (±0.098, 0.303, -0.172), on top of the board, not on a peg |
| `TailRail`, `L`, `R` | (0 / ±0.151, 0.775, 0.770), the grab rail |
| `FlagMount` | (-0.160, 0.790, 0.800), left rear corner of the rail, clear of the spare wheel. `bike_visual.gd` already finds it by name |

Moving nodes: `Fork`, `Slider` (under `Fork`), `WheelF`, `WheelR`, `Swing`, `Shock`, `LightHead`, `LightBrake`, as on `km_classic`.
The engine, drive case, silencer and air box are all in `Swing` and move with the wheel. `Slider`, `Swing` and `Shock` are in the first two levels only.
The light on the bars turns with them: `LightHead` is under `Fork`.

## bike_visual.gd

```gdscript
# LOOKS (put the new bike's id in front; colours in the table below)
["km_scooter", "8ebea1", "eee5cb", {"seat": "3a2a20"}]
# STANCE, HANG, GRIP_OUT
"km_scooter": Vector3(0.10, 0.50, 0.0)
"km_scooter": 0.28
"km_scooter": Vector3(0.130, -0.002, 0.0275)
# _animate_bike: wheel radius
_spin = fposmod(_spin + bike.speed * dt / (0.236 if _model == "km_scooter" else 0.31), TAU)
# _ride_pose, w.pelvis: slide to the back when tucked in: 0.05 instead of 0.15
# _ride_pose, in the loop over the legs, just before `w.sole[i] = 0.0`
if _model == "km_scooter":
	w.knee[i] = Vector3(side * (-0.10 + open * 0.55), 0.62, -1.0)
```

What the pose needs, and why:

1. **Feet flat.** Toe-down angle 0 (`STANCE.z`). The game puts the ankle 0.088 above and 0.068 behind the peg point, so the peg is on the board's surface and the sole lies on it: ankle at height 0.391, toe at 0.303. The feet are 0.22 m apart at the ankles.
2. **Knees together.** On the other bikes the knees point outwards round the tank. Here there is no tank: the knee direction must point slightly inwards (-0.10) and well up (0.62), or the knees open like a frog's. Result: knees 0.16 m apart, height 0.78, behind the leg shield.
3. **Knees stay in through bends.** `open * 0.55` instead of `* 2.4`: the inside knee moves out to 0.15 m and no more. Nobody hangs a knee off a scooter; `HANG` 0.28 only shifts the hips by about 6 cm.
4. **Upright back.** Lean 0.10 upright, 0.50 flat out. With more, the chest meets the bar cover.
5. **Short slide.** With the 0.15 slide the hips go to the back half of the seat and the legs go straight; 0.05 keeps the knees bent.
6. **Nothing else.** Kick, punch and the foot on the ground when parked use the game's own code unchanged. A pillion fits by the seat's length (0.30 to 0.62 m behind the middle), but was not posed.

Measured without graphics for three riders (default, Nila Vaani, Periya Ponni) over eight poses: hand to grip point 93 to 94 mm in all holding poses (that is the wrist, as on the other bikes).
The tall rider's parked foot reaches the ground; the two short riders' foot hangs about 25 mm above it.

Seen in an exported copy (free roam, venue `gullcoast`, ride style `classic`): straight and leaning both ways at up to 185 km/h. Soles on the board, knees behind the shield, hands closed on the grips, no body part through the seat, shield or glove box.

## Ride style (scripts/physics/ride_params.gd)

Suggested figures; the pictures were made with `classic`, not with these:

```gdscript
# The short travel is what the mudguard and the seat box of km_scooter leave free.
"scooter": {"wheelbase": 1.32, "cg_h": 0.58, "cg_b": 0.58, "lean": 40.0, "mu": 1.02,
	"roll": 0.88, "rate": 150.0, "loose": 0.96, "travel_f": 0.075, "travel_r": 0.075, "hz": 2.2, "damp": 0.55},
# DEEPEST
"scooter": 46.0
```

Only `wheelbase`, `travel_f`, `travel_r` and `lean` come from the model. **Do not give it more than 0.075 travel:** the springs use 70 % of it upwards (52 mm), the tyres are clear at 53 mm, and at 63 mm the front tyre touches the fork arm.
`mu`, `roll`, `rate`, `loose` and the centre of gravity are my estimates.

## Engine and sound

One cylinder, 150 cc, air cooled, automatic belt drive (there is no gear lever). A brake pedal on the board, two hand levers, one front disc. Open race silencer and kick start on the right.
Shop card: seat 784 mm, wheelbase 1320 mm, three 12-inch wheels, 100/80-12.

## Livery

| Material | What it is | Default |
|---|---|---|
| `paint_primary` | body, mudguard, leg shield, bar cover, side panels | #8ebea1 mint |
| `paint_secondary` | wheels, spare wheel, ribs on the panels, trims | #eee5cb cream |
| `seat` | seat | #3a2a20 brown |
| `chrome` | lamp ring, crash bars, rail, mirrors, beads | leave |

Two more that suit it: #d8a23a honey with #2a2320 dark brown, and #b8483a brick with #eee5cb cream (neither rendered).
Keep "vertex colour as albedo" on. Number discs (27), the plate "KM 15 T 2716" and the badge "தேனீ 150" are fixed on the model.

## Damage pieces (bike_damage.gd, `PIECES`)

```gdscript
	"km_scooter": [
		{"id": "mirror", "on": "Fork", "side": true, "tough": 0.20, "box": [["chrome", Vector3(0.246, 0.384, -0.12), Vector3(0.358, 0.49, -0.047)]]},
		{"id": "blinker", "on": "Body", "side": true, "tough": 0.32, "box": [["light_signal", Vector3(0.148, 0.79, -0.396), Vector3(0.207, 0.853, -0.366)], ["chrome", Vector3(0.14, 0.787, -0.39), Vector3(0.211, 0.857, -0.349)]]},
		{"id": "rear blinker", "on": "Body", "side": true, "tough": 0.45, "box": [["light_signal", Vector3(0.089, 0.485, 0.869), Vector3(0.134, 0.54, 0.915)], ["chrome", Vector3(0.067, 0.48, 0.847), Vector3(0.134, 0.544, 0.914)]]},
		{"id": "panel", "on": "Body", "side": true, "tough": 0.55, "box": [["paint_primary", Vector3(0.098, 0.304, 0.154), Vector3(0.242, 0.673, 0.888)], ["rubber", Vector3(0.095, 0.300, 0.150), Vector3(0.212, 0.676, 0.892)], ["paint_secondary", Vector3(0.18, 0.38, 0.34), Vector3(0.246, 0.60, 0.56)], ["plastic", Vector3(0.18, 0.38, 0.19), Vector3(0.246, 0.60, 0.56)], ["chrome", Vector3(0.18, 0.38, 0.19), Vector3(0.246, 0.61, 0.80)], ["metal_dark", Vector3(0.185, 0.45, 0.75), Vector3(0.225, 0.49, 0.79)]]},
		{"id": "screen", "on": "Fork", "side": false, "tough": 0.70, "box": [["glass", Vector3(-0.108, 0.264, -0.163), Vector3(0.108, 0.468, -0.075)], ["plastic", Vector3(-0.108, 0.263, -0.165), Vector3(0.108, 0.468, -0.075)]]},
		{"id": "plate", "on": "Body", "side": false, "tough": 0.75, "box": [["", Vector3(-0.11, 0.317, 0.951), Vector3(0.11, 0.426, 0.99)]]},
		{"id": "spare", "on": "Body", "side": false, "tough": 0.92, "box": [["", Vector3(-0.245, 0.53, 0.815), Vector3(0.245, 1.02, 1.06)]]}],
```

Cut test, all three levels: both panels, spare wheel and plate come off in every level, blinkers and mirrors in the first two, the screen in all three. Under the panels is a finished body: inner arch, spine, battery on the left, engine with fan cover on the right.
The panel's rubber box ends at x 0.212 on purpose: a narrower one leaves the seam hanging in the air.
The spare is one lump of tyre, wheel, number disc and cover, 0.47 m across.

## Size

| Level | Triangles | Surfaces | km_classic |
|---|---|---|---|
| near | 146,981 | 48 | 148,459 / 44 |
| middle | 39,635 | 40 | 39,997 / 39 |
| far | 7,171 | 22 | 7,493 / 21 |

## Licence rows

Already in `licenses/models.csv` on this branch:

```
assets/models/bikes/km_scooter.glb,Metal-bodied scooter (original design),Knuckle Mile project,tools/modeling/bike_scooter.py,Original project work; no third-party source,Modelled by script; embedded textures generated by tools/modeling/kmlib.py; badge outlines from Anek Tamil (SIL OFL 1.1)
assets/models/bikes/km_scooter_lod1.glb,Metal-bodied scooter (original design),Knuckle Mile project,tools/modeling/bike_scooter.py,Original project work; no third-party source,Modelled by script; embedded textures generated by tools/modeling/kmlib.py; badge outlines from Anek Tamil (SIL OFL 1.1)
assets/models/bikes/km_scooter_lod2.glb,Metal-bodied scooter (original design),Knuckle Mile project,tools/modeling/bike_scooter.py,Original project work; no third-party source,Modelled by script; embedded textures generated by tools/modeling/kmlib.py; badge outlines from Anek Tamil (SIL OFL 1.1)
```

## Rebuild

```
tools/heavy.sh blender -b --factory-startup --python-exit-code 1 -P tools/modeling/build_scooter.py -- 0     # then 1, then 2
... -- 0 look <folder> right,front34,back34,board 48 1600       # pictures only
... -- 0 look <folder> right 48 1600 bare                      # without side panels
... -- 0 count                                                 # triangles, and boxes for PIECES
```

The badge word is stored as an outline in `tools/modeling/word_theni.json`, shaped as one word, so no Tamil sign is pulled apart.
