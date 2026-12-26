# Bike looks

Six original bodies cover the nine shop bikes. `bike_visual.gd` should load the body and override materials by name on a per-bike copy. Keep "vertex colour as albedo" on, or the baked shading is lost. The primary colours match `bikes.gd`, so the shop swatches stay correct.

| Bike | Body | `paint_primary` | `paint_secondary` | Other overrides |
|---|---|---|---|---|
| ditchdog | km_classic | #8a9a5b sage | #e6dfcf cream | seat #4a3222 |
| pinwheel | km_naked | #d9a11e yellow | #16181b black | none |
| plainsman | km_classic | #b5532f rust | #e6dfcf cream | seat #5a3a24 |
| bellwether | km_cruiser | #40566f slate blue | #111214 black | chrome #2a2b2e, roughness 0.35 |
| mudlark | km_adventure | #4f7f8c teal | #22262a charcoal | none |
| lightkeeper | km_adventure | #e6dfcf bone | #7a1f24 oxblood | seat #3b2a20 |
| hairpin | km_sport | #c43d4b red | #f0ece2 white | none |
| nightjar | km_sport | #6a5a96 violet | #0d0d10 black | metal #3a3a40 |
| suzhal | km_suzhal | #b8400f burnt copper | #2b2e33 gunmetal | none |

Marker nodes on every body: `GripL`, `GripR`, `PegL`, `PegR`, `Seat`, `SeatTop`, `TailRail` (centre), `TailRailL`, `TailRailR`.

`km_classic` is the upright single. Its mudguards leave 90 mm of travel in front and 48 mm behind, so it only goes with the ride style `classic`.

Each pair shares a silhouette and differs by colour and finish only.
