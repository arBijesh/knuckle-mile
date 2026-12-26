# km_cafe: Karuvel Kaapi 650

An original cafe racer: finned parallel twin, long low tank with knee dents, humped single seat, clip-on bars with bar-end mirrors, round lamp, wire wheels, two upswept megaphones. The badge on the tank is a filter coffee tumbler in its saucer. No words but `650 TWIN`, the plate `KM 09 K 7126` and the tyre name `OTTAM ROADHOLDER`.

Files: `assets/models/bikes/km_cafe.glb`, `km_cafe_lod1.glb`, `km_cafe_lod2.glb`. Made by `tools/modeling/bike_cafe.py` through `tools/modeling/build_cafe.py -- <0|1|2>`.

| | km_cafe | km_classic |
|---|---|---|
| near, triangles | 148,263 | 148,459 |
| middle, triangles | 39,793 | 39,997 |
| far, triangles | 7,198 | 7,493 |
| near, surfaces | 43 | 44 |

## Lines for bike_visual.gd

These were tried on the plainsman in a throw-away change. Put the shop id in place of `ID`.

```gdscript
# LOOKS
	"ID": ["km_cafe", "4a2a1b", "eadfc8", {"seat": "8a5230"}],
# STANCE: leans on the low bars, less than km_sport, more than km_suzhal
"km_cafe": Vector3(0.54, 1.30, 0.22)
# HANG
"km_cafe": 0.75
# GRIP_OUT
"km_cafe": Vector3(0.122, -0.016, 0.045)
```

Shop colour in `bikes.gd`: `4a2a1b`. The engine is a parallel twin, so `"engine": "twin"` fits. With a twin the flag stands at its usual place left of the hump.

## Livery materials

- `paint_primary`: tank, hump, side panels, lamp shell, ground of the badge. Deep coffee brown `#4a2a1b`.
- `paint_secondary`: the stripe over tank and hump, all thin lines, the figures 650. Cream `#eadfc8`.
- `seat`: tan leather `#8a5230`. The piping is `plate` and stays white.
- Everything else keeps its own colour: `metal`, `metal_dark`, `chrome`, `rubber`, `tyre`, `plastic`, `glass`, `plate`, `light_head`, `light_brake`, `light_signal`. The same names as on km_classic.

## Measures

Godot axes, metres: x to the rider's right, y up, z to the back.

| | |
|---|---|
| wheelbase | 1.400 |
| front axle | (0, 0.318, -0.705), tyre radius 0.318, half width 0.051 |
| rear axle | (0, 0.320, 0.695), tyre radius 0.320, half width 0.065 |
| rake, yoke offset | 24.5 degrees, 0.042 |
| seat height | 0.80 |
| width over the mirrors, over the silencers | 0.93, 0.52 |
| lowest point (headers) | 0.18 |
| `GripL/R` (under `Fork`) | (0.305, 0.888, -0.335) |
| `PegL/R` | (0.203, 0.375, 0.243), set back |
| `Seat`, `SeatTop` | (0, 0.800, 0.335), (0, 0.799, 0.335) |
| `TailRail`, `TailRailL/R` | (0, 0.765, 0.700), x 0.108: edge of the hump |
| lamp, tail lamp | (0, 0.86, -0.60), (0, 0.728, 0.905) |

## Nodes

As on km_classic: `Body`, `Fork` with `WheelF`, `LightHead`, `GripL`, `GripR` and `Slider` under it, `WheelR`, `LightBrake`, `PegL`, `PegR`, `Seat`, `SeatTop`, `TailRail`, `TailRailL`, `TailRailR`, `Swing`, `Shock`. The far file has no `Slider`, `Swing` and `Shock`.

- `Slider`: lower fork legs, calipers, front guard and its stays, lower half of the brake hoses.
- `Swing`: turns about (0, 0.375, 0.165). Arm, chain and cover, rear caliper.
- `Shock`: 0.307 m between the mounts, as `SHOCK_LONG` expects.

## Ride style

From standing still the front wheel was looked at 70 mm further up and is free, and the rear tyre has 63 mm to its guard. Use the travel of the style `classic` (0.100 front, 0.090 rear) or less. Any style with more travel at the back pushes the tyre through the guard.
Suggested style, own figures: the wheelbase 1.40, cg_h 0.61, cg_b 0.67, lean 43, travel_f 0.100, travel_r 0.090, a little stiffer and quicker than `classic`. Not tried.

## Pose

- Nobody can sit behind: one seat, no second pair of pegs, no grab rail. Whoever lifts a fallen bike holds it at the hump.
- The knees fit in the dents of the tank, from z -0.12 to 0.15, height 0.74 to 0.82.
- The pegs stand about 100 mm above the pipes.

## Pieces for bike_damage.gd

```gdscript
	"km_cafe": [
		{"id": "mirror", "on": "Fork", "side": true, "tough": 0.20, "box": [["chrome", Vector3(0.370, 0.040, -0.030), Vector3(0.470, 0.170, 0.105)]]},
		{"id": "blinker", "on": "Fork", "side": true, "tough": 0.32, "box": [["light_signal", Vector3(0.11, -0.14, -0.12), Vector3(0.20, -0.06, -0.05)], ["chrome", Vector3(0.100, -0.135, -0.105), Vector3(0.19, -0.065, -0.035)]]},
		{"id": "rear blinker", "on": "Body", "side": true, "tough": 0.45, "box": [["light_signal", Vector3(0.05, 0.70, 0.84), Vector3(0.13, 0.77, 0.90)], ["chrome", Vector3(0.028, 0.703, 0.826), Vector3(0.125, 0.768, 0.871)]]},
		{"id": "panel", "on": "Body", "side": true, "tough": 0.60, "box": [["paint_primary", Vector3(0.100, 0.494, 0.140), Vector3(0.142, 0.716, 0.436)], ["paint_secondary", Vector3(0.130, 0.494, 0.140), Vector3(0.142, 0.716, 0.436)], ["chrome", Vector3(0.132, 0.494, 0.140), Vector3(0.145, 0.716, 0.436)]]},
		{"id": "plate", "on": "Body", "side": false, "tough": 0.75, "box": [["plate", Vector3(-0.105, 0.44, 1.02), Vector3(0.105, 0.61, 1.11)], ["plastic", Vector3(-0.105, 0.44, 1.02), Vector3(0.105, 0.61, 1.11)], ["metal", Vector3(-0.105, 0.44, 1.02), Vector3(0.105, 0.61, 1.11)], ["metal_dark", Vector3(-0.105, 0.42, 1.02), Vector3(0.105, 0.63, 1.11)], ["light_brake", Vector3(-0.05, 0.42, 1.02), Vector3(0.05, 0.50, 1.11)]]}],
```

Behind the side panels sits the black filter box, so a lost panel leaves no hole.

## Row for the table in BIKE_LOOKS.md

| ID | Karuvel Kaapi 650 | km_cafe | #4a2a1b coffee | #eadfc8 cream | seat #8a5230 |

The licence rows are already in `licenses/models.csv` (three files).
