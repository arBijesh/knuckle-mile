# Bike looks

Nine original bodies cover the twelve shop bikes. `bike_visual.gd` should load the body and override materials by name on a per-bike copy. Keep "vertex colour as albedo" on, or the baked shading is lost. The primary colours match `bikes.gd`, so the shop swatches stay correct.

| Bike | Name in the shop | Body | `paint_primary` | `paint_secondary` | Other overrides |
|---|---|---|---|---|---|
| theni | Ottam Theni 150 | km_scooter | #8ebea1 mint | #eee5cb cream | seat #3a2a20 |
| kaalai | Ottam Kaalai 200 | km_commuter | #1f4fa8 royal blue | #e8a01c marigold | none |
| ditchdog | Karuvel Thaatha 350 | km_classic | #8a9a5b sage | #e6dfcf cream | seat #4a3222 |
| pinwheel | Ottam Thumbi 400 | km_naked | #d9a11e yellow | #16181b black | none |
| plainsman | Karuvel Paarai 500 | km_classic | #b5532f rust | #e6dfcf cream | seat #5a3a24 |
| bellwether | Karuvel Irumbu 900 | km_cruiser | #40566f slate blue | #111214 black | chrome #2a2b2e, roughness 0.35 |
| mudlark | Karuvel Malai 650 | km_adventure | #4f7f8c teal | #22262a charcoal | none |
| lightkeeper | Ottam Vilakku 900 | km_adventure | #e6dfcf bone | #7a1f24 oxblood | seat #3b2a20 |
| kaapi | Karuvel Kaapi 650 | km_cafe | #4a2a1b coffee | #eadfc8 cream | seat #8a5230 |
| hairpin | Ottam Valaivu 600 | km_sport | #c43d4b red | #f0ece2 white | none |
| nightjar | Ottam Parunthu 1100 | km_sport | #6a5a96 violet | #0d0d10 black | metal #3a3a40 |
| suzhal | Karuvel Suzhal 950 | km_suzhal | #b8400f burnt copper | #2b2e33 gunmetal | none |

Marker nodes on every body: `GripL`, `GripR`, `PegL`, `PegR`, `Seat`, `SeatTop`, `TailRail` (centre), `TailRailL`, `TailRailR`.

`km_classic` is the upright single. Its mudguards leave 90 mm of travel in front and 48 mm behind, so it only goes with the ride style `classic`.

The three bodies of 6.5 have their measures and notes in `bike_scooter.md`, `bike_commuter.md` and `bike_cafe.md`. Their tyres have room for about
70% of the travel in their ride styles (`scooter`, `light`, `cafe`), so no style with more travel goes on them.
`km_scooter` differs from the others in five places, all in `bike_visual.gd` and `off_bike_pose.gd`: `PegL`/`PegR` lie on the foot board, not on pegs; the
knees stay together (`SCOOTER` in `_ride_pose`); its small wheels turn quicker (`TYRE`); the axles stand closer (`AXLES`); and after a fall he
steps through the middle instead of over the tail (`through` in `remount()`).
Keep `paint_secondary` of `km_commuter` light in every livery: the word and the number on it are black.

Each pair shares a silhouette and differs by colour and finish only.

The ids are only for the code and for saves; players see the shop names.

## Number plates
Every plate in the game carries a number of Tamil Nadu. The player's is always TN 74 BD 2181; every rival, officer and vehicle has
its own, worked out by `scripts/data/number_plates.gd` from the rider's name or the place in the traffic.
- The models have empty panels. `assets/shaders/number_plate.gdshader` draws letters, blue strip, bolts, relief and dust; all plates
  share one material. The letters are our own drawings: `tools/modeling/plate_letters.py` makes `assets/textures/plate_letters.png`.
- A new bike: `tools/modeling/plates_tn.py write <name>` empties its plate and prints the line for `NumberPlates.PLACES`.
- A new vehicle made here: a "plate" entry in `VehicleSigns.PANELS`. Wide panels get one line, the others two. A bought model needs
  nothing if the material of its plates begins with "Plate" and shows a picture of 2 by 8 plates. White plates: `NumberPlates.PRIVATE`.
- Check: `scenes/test_plates.tscn`.
