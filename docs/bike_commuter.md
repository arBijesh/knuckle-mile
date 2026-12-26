# Commuter "Ottam Kaalai 200": body km_commuter

The everyday light single with a race kit: small cylinder leaning 20 degrees forward, slim tank with bull shoulders and a painted horn, one long flat seat, small faired lamp between two horn-shaped lights, thin tyres on plain alloy wheels, closed chain case, alloy grab handles, one short silencer, saree guard on the left.
Kaalai (காளை) means bull. The word stands on both sides of the tank, "200" on the side covers and the clutch cover.

## Files

- `assets/models/bikes/km_commuter.glb`, `_lod1.glb`, `_lod2.glb`, with the textures Godot takes out of them.
- `tools/modeling/bike_commuter.py` the shape, `build_commuter.py -- <0|1|2> [draft]` the build.
- `bike_commuter_word.json` the outline of the Tamil word, shaped as one word by macOS with `shape_word.swift` from Baloo Thambi 2.
- `bike_commuter_show.py` studio pictures, `bike_commuter_pieces.py` checks the damage boxes.

| Level | Triangles | km_classic | Surfaces | km_classic |
|---|---|---|---|---|
| near | 147739 | 148459 | 44 | 44 |
| lod1 | 39866 | 39997 | 39 | 39 |
| lod2 | 6907 | 7493 | 20 | 21 |

## Parts and marks

Same names and parents as km_classic: Body, Fork, WheelF, WheelR, LightHead, LightBrake, Slider (under Fork), Swing, Shock; at lod2 the last three are one piece with Fork and Body.
Marks: GripL, GripR, PegL, PegR, Seat, SeatTop, TailRail, TailRailL, TailRailR.

Metres, in Godot axes (x right, y up, -z forward), from the middle of the bike on the road:

| What | Value |
|---|---|
| Front axle, tyre radius | (0, 0.302, -0.685), 0.302 |
| Rear axle, tyre radius | (0, 0.312, 0.675), 0.312 |
| Wheelbase | 1.360 |
| Rake, fork offset | 26 degrees, 0.040 |
| Seat, SeatTop | (0, 0.787, 0.265), (0, 0.785, 0.265) |
| GripR | (0.318, 1.016, -0.278) |
| PegR | (0.205, 0.335, 0.070) |
| TailRailR | (0.142, 0.838, 0.760) |
| Swing arm bolt | (0, 0.350, 0.150) |
| Rear spring mounts | top (0.136, 0.679, 0.515), foot (0.136, 0.383, 0.595), 0.307 apart as `SHOCK_LONG` expects |
| Length, width over the bar ends | about 2.07, 0.84 |

Room for the wheels, measured on the mesh: front 80 mm with 11 mm left, touching the frame tube at about 95 to 100 mm with the bars straight (more room when steered); rear 70 mm with 4 mm left, touching the guard at 80 mm. km_classic has about 95 mm in front and 60 mm behind. So it goes with the ride style `classic`, or with less travel, never with a longer one.

## For bike_visual.gd

Bike id is free to choose, for example `kaalai`; it is kept for ever.

```
LOOKS:     "<id>": ["km_commuter", "1f4fa8", "e8a01c", {}],
STANCE:    "km_commuter": Vector3(0.14, 0.66, 0.06)
HANG:      "km_commuter": 0.6
GRIP_OUT:  "km_commuter": Vector3(0.130, -0.004, 0.047)
```

Pose: upright, back almost straight, elbows low and a little out, knees against the pads at the back of the tank, feet flat and nearly under the hips. These figures were tried in the exported game on this body: hands on the grips, feet on the pegs, seated on the front half of the seat.

## Livery materials

- `paint_primary`: tank, side covers, tail cowl, shoulder fins, front mudguard, lamp cowl. Royal blue #1f4fa8.
- `paint_secondary`: horn on the tank, number fields, tail stripe, springs, fork caps, bar pad. Marigold #e8a01c. The word and the number lie on it in black (`plastic`), so keep it light.
- `plate`: number plate, thin line round horn and number fields, seat piping.
- `metal_dark` engine, frame, wheels, chain case, bars; `metal` covers, silencer end, heat shield, grab handles; `chrome` fork tubes, levers, screws. `seat`, `rubber`, `plastic`, `glass`, `light_head`, `light_brake`, `light_signal` as on the others.

Number plate KM 45 R 2006.

## Damage pieces for bike_damage.gd

Every piece comes off whole at near and lod1 (checked with `bike_commuter_pieces.py`). The screen hangs on the fork, not on the body.

```
	"km_commuter": [
		{"id": "mirror", "on": "Fork", "side": true, "tough": 0.20, "box": [["plastic", Vector3(0.285, 0.28, -0.13), Vector3(0.42, 0.40, -0.05)], ["chrome", Vector3(0.285, 0.315, -0.11), Vector3(0.415, 0.395, -0.06)]]},
		{"id": "blinker", "on": "Fork", "side": true, "tough": 0.32, "box": [["light_signal", Vector3(0.09, -0.09, -0.145), Vector3(0.18, -0.045, -0.09)], ["plastic", Vector3(0.092, -0.09, -0.145), Vector3(0.18, -0.045, -0.09)]]},
		{"id": "rear blinker", "on": "Body", "side": true, "tough": 0.45, "box": [["light_signal", Vector3(0.04, 0.675, 0.955), Vector3(0.13, 0.715, 1.005)], ["plastic", Vector3(0.041, 0.675, 0.955), Vector3(0.13, 0.715, 1.005)]]},
		{"id": "saree guard", "on": "Body", "side": true, "tough": 0.40, "box": [["metal_dark", Vector3(0.166, 0.395, 0.438), Vector3(0.19, 0.66, 0.84)]]},
		{"id": "shoulder", "on": "Body", "side": true, "tough": 0.55, "box": [["paint_primary", Vector3(0.095, 0.625, -0.34), Vector3(0.142, 0.7695, -0.128)], ["plastic", Vector3(0.112, 0.655, -0.31), Vector3(0.142, 0.735, -0.235)]]},
		{"id": "panel", "on": "Body", "side": true, "tough": 0.65, "box": [["paint_primary", Vector3(0.0875, 0.465, 0.072), Vector3(0.15, 0.728, 0.457)], ["plate", Vector3(0.105, 0.50, 0.115), Vector3(0.15, 0.68, 0.385)], ["paint_secondary", Vector3(0.105, 0.50, 0.115), Vector3(0.15, 0.68, 0.385)], ["plastic", Vector3(0.122, 0.565, 0.155), Vector3(0.155, 0.655, 0.32)], ["chrome", Vector3(0.108, 0.475, 0.095), Vector3(0.147, 0.705, 0.43)]]},
		{"id": "screen", "on": "Fork", "side": false, "tough": 0.70, "box": [["glass", Vector3(-0.105, -0.002, -0.235), Vector3(0.105, 0.16, -0.166)]]},
		{"id": "plate", "on": "Body", "side": false, "tough": 0.75, "box": [["", Vector3(-0.108, 0.545, 1.015), Vector3(0.108, 0.653, 1.060)]]}],
```

## Data that suits it

Light single of 200 cc: `"engine": "twin", "layout": "Single"` as the two classics have, `"ride_style": "classic"` (or an entry in `STYLE_OF`), mass about 142 kg, tyre 0.312 in engine_data.gd.
Shop line: "Kaalai means bull. Small, stubborn, and parked on every street."

## Licence rows (already in licenses/models.csv on this branch)

```
assets/models/bikes/km_commuter.glb,Commuter motorcycle (original design),Knuckle Mile project,tools/modeling/bike_commuter.py,Original project work; no third-party source,Modelled by script; embedded textures generated by tools/modeling/kmlib.py; the word on the tank is drawn from the font Baloo Thambi 2 (SIL OFL 1.1)
assets/models/bikes/km_commuter_lod1.glb,Commuter motorcycle (original design),Knuckle Mile project,tools/modeling/bike_commuter.py,Original project work; no third-party source,Modelled by script; embedded textures generated by tools/modeling/kmlib.py; the word on the tank is drawn from the font Baloo Thambi 2 (SIL OFL 1.1)
assets/models/bikes/km_commuter_lod2.glb,Commuter motorcycle (original design),Knuckle Mile project,tools/modeling/bike_commuter.py,Original project work; no third-party source,Modelled by script; embedded textures generated by tools/modeling/kmlib.py; the word on the tank is drawn from the font Baloo Thambi 2 (SIL OFL 1.1)
```
