# Bike looks

Six original bodies cover the nine shop bikes. `bike_visual.gd` should load the body and override materials by name on a per-bike copy. Keep "vertex colour as albedo" on, or the baked shading is lost. The primary colours match `bikes.gd`, so the shop swatches stay correct.

| Bike | Name in the shop | Body | `paint_primary` | `paint_secondary` | Other overrides |
|---|---|---|---|---|---|
| ditchdog | Karuvel Thaatha 350 | km_classic | #8a9a5b sage | #e6dfcf cream | seat #4a3222 |
| pinwheel | Ottam Thumbi 400 | km_naked | #d9a11e yellow | #16181b black | none |
| plainsman | Karuvel Paarai 500 | km_classic | #b5532f rust | #e6dfcf cream | seat #5a3a24 |
| bellwether | Karuvel Irumbu 900 | km_cruiser | #40566f slate blue | #111214 black | chrome #2a2b2e, roughness 0.35 |
| mudlark | Karuvel Malai 650 | km_adventure | #4f7f8c teal | #22262a charcoal | none |
| lightkeeper | Ottam Vilakku 900 | km_adventure | #e6dfcf bone | #7a1f24 oxblood | seat #3b2a20 |
| hairpin | Ottam Valaivu 600 | km_sport | #c43d4b red | #f0ece2 white | none |
| nightjar | Ottam Parunthu 1100 | km_sport | #6a5a96 violet | #0d0d10 black | metal #3a3a40 |
| suzhal | Karuvel Suzhal 950 | km_suzhal | #b8400f burnt copper | #2b2e33 gunmetal | none |

Marker nodes on every body: `GripL`, `GripR`, `PegL`, `PegR`, `Seat`, `SeatTop`, `TailRail` (centre), `TailRailL`, `TailRailR`.

`km_classic` is the upright single. Its mudguards leave 90 mm of travel in front and 48 mm behind, so it only goes with the ride style `classic`.

Each pair shares a silhouette and differs by colour and finish only.

The ids are only for the code and for saves; players see the shop names. Number plates carry the code KM of the invented state.
`tools/modeling/reletter.py` put the present plates, the tyre name KARUVEL and the engine size 400 on the finished models.
