# Knuckle Mile: design and code contract

Original motorcycle combat racer, Godot 4 (GDScript, Forward+), macOS arm64. Everything named here is
original to this project. Do not add names, characters, dialogue, track layouts, art or music from any
other game, and no real manufacturer or police-force marks.

## Premise
The Five Lands Run is an illegal circuit on public backroads of the invented Five Lands. Finish in the
top 4 to qualify and get paid. Riders hit each other; everybody remembers it.

## Venues (5, each with its own look and road character)
| id | name | look | road |
|---|---|---|---|
| saltpan | Venpaalai | desert, golden hour | long straights, crests |
| cutter | Semparai Ghat | red rock canyon, midday | tight bends, cliffs |
| pinehollow | Mugilmalai Ghat | forest, overcast | rolling hills, jumps |
| gullcoast | Neithal Karai | seaside, dusk | sweeping curves |
| ironside | Allangadi | bazaar town, night | crossings, dense traffic |

Three tiers. Each tier runs all 5 venues; top 4 in every venue opens the next tier.
Tier lengths 5 / 7 / 9 km; tier raises rival pace, traffic and police.

## Rivals (8 a race including player's 7 opponents)
Lorry Mani, Current Kala, Soda Kathir, Nila Vaani, Periya Ponni, Kanakku Master, Idi Yazhini.
Each has pace, aggression, weapon preference, grudge toward the player (0..1, saved).
`Rival.ROSTER` also holds "body" (male or female: figure and voice) and "voice" (pitch); `Rival.person(name)` finds them, for the
officers in `Police.CREW` and the player too. A new name needs an entry there, one in `BikeVisual.LIVERIES`, and the old name in
`Save.OLD_RIDERS`, so that saved grudges follow. Check with `scenes/test_names.tscn`.

## Coordinates
Road-relative kinematics. `s` = metres along road, `x` = metres right of centre line, `h` = height above
the road surface. World transform always comes from `RoadTrack.sample(s)`. +s is forward; a bike's
visual forward is -Z. Units: metres, seconds, m/s, radians.

Everybody drives on the left. `RoadTrack.KEEP` (-1.0 left, 1.0 right) is the one switch: the lanes that go with the race are
at `x * KEEP > 0`. Never write a fixed x for a lane, a post or a board; multiply by it. With 1.0 the 6.3 races come out step
by step. Bends, blows and falls do not use it. `scenes/test_sim.tscn` prints who keeps to which side (SIDES), and with
fair=1 it fails when that is wrong. main.gd: above=1 adds pictures from above to a picture run.

## Files and owners (one writer per file)
A road:    scripts/road/road_track.gd, scenery.gd (placing, batching, plants), road_hardware.gd (posts, edge walls, poles, lamps, stones,
           frames over the road), road_boards.gd (all boards beside and over the road), road_crossings.gd (side streets, signals),
           town.gd (the city; its bazaar pieces: bazaar.gd); road_part.gd and road_shape.gd are their shared base and mesh builder.
           Data: scripts/data/venues.gd and one file per road in scripts/data/roads/; road_words.gd (which board stands where),
           signs_in.gd (every word on them; painted into assets/textures/signs by tools/signs, shown by road_signs.gd),
           road_kit.gd (extra roadside pieces), traffic_mix.gd (which vehicles on which road).
           india_plants.gd (palms, tea) and india_props.gd (boats, stall, salt, boulders) are asked by kind.
           Proof that a change left a road as it was: scenes/test_road.tscn -- hash=1 before and after.
           Boards, Tamil letters and prices: scenes/test_signs.tscn. Pictures of the menus: autotest pages=1.
B riding:  scripts/bike/bike_base.gd, player_bike.gd, bike_visual.gd, chase_camera.gd
C combat:  scripts/combat/combat.gd, crash.gd, scripts/ai/rival.gd, traffic.gd, police.gd
D audio:   scripts/audio/sfx.gd, engine_audio.gd, music.gd
E ui:      scripts/ui/*.gd, scripts/data/save.gd, shop data scripts/data/bikes.gd
Lead:      project.godot, scenes/main.tscn, scripts/main.gd, scripts/race/race.gd, scripts/fx/*

## Contracts
class RoadTrack extends Node3D
  func build(venue: Dictionary, length_m: float, seed: int) -> void
  func sample(s: float) -> Transform3D        # surface point, -Z forward along road, Y = road normal
  func curvature(s: float) -> float           # 1/m, + bends right
  func grade(s: float) -> float               # rise per metre
  func half_width(s: float) -> float          # paved half width (default 6.0: 2 lanes each way)
  func shoulder(s: float) -> float            # extra rideable width past the pavement
  func obstacles_near(s: float, r: float) -> Array[Dictionary]  # {s,x,radius,kind}
  var length: float

class BikeBase extends Node3D
  enum State { RIDING, AIRBORNE, CRASHED, ON_FOOT, REMOUNTING, BUSTED, FINISHED }
  var track, s, x, h, speed, lateral_v, vh, lean, state, health (0..100), bike_health (0..100),
      stats: Dictionary, rider_name, weapon ("", "pipe", "chain"), is_player, throttle, brake, steer (-1..1),
      gear, rpm01 (0..1), attack_anim ("", "punch", "kick", "pipe", "chain"), attack_side (-1/1), attack_t (0..1)
  func step(dt)                                # integrate and place from s,x,h
  func hit(damage: float, push: float, from: BikeBase, kind: String) -> void
  func crash(impulse: Vector3, cause: String) -> void
  signals crashed(cause), remounted, landed(impact), was_hit(from, kind, damage), gear_changed(gear)
stats keys: top_speed, accel, brake, handling, toughness, mass, engine ("twin"|"four"), price, name, id

class Combat extends Node
  func try_attack(attacker: BikeBase, kind: String, side: int) -> bool   # side 0 = auto nearest
  signal landed(attacker, victim, kind, pos)
Attack windows: windup 0.12 s, active 0.12 s, recover 0.25 s. Reach along s 2.2 m, across x 2.4 m
(kick 2.8, chain 3.2). Holding a well-timed punch as a rival swings a weapon steals it.

class Race extends Node3D
  var bikes: Array[BikeBase], player, track, time, phase ("countdown"|"racing"|"results")
  func place_of(b) -> int
  signal finished(result: Dictionary)          # {place, time, prize, busted, wrecked}

Autoloads: Save (cash, owned, current_bike, tier, results, grudges, settings), Sfx, Music.
  Sfx.play(id: String, pos := Vector3.INF, volume_db := 0.0, pitch := 1.0)   # random numbered variant
  Music.play_menu(), Music.play_race(venue_id), Music.stop(fade)

## Rules
- Crash: rider ragdolls or tumbles, then the player runs back to the bike under control and remounts.
- Bike health 0 = wrecked, race over, repair bill. Police stopping the player after a crash or at
  low speed next to them = busted, fine.
- No blood or gore. Traffic occupants and bystanders are never harmed on screen.
- Missing assets must never crash the game: load through a helper that falls back and push_warning()s.

## Money on the road and the warning (6.3)
- `Race.bonus` collects takedowns (`TAKEDOWN_PAY`) and close passes (`PASS_*`), times the tier, up to `Save.bonus_cap()`
  (25 percent of the win prize). Nothing in free roam, nothing when busted or wrecked. Not stored in the save.
- `Combat.threat` fires as a rival starts a blow at the player; `ThreatMark` in the HUD shows its side and lights up until it lands.
  `RIVAL_WINDUP` must be the same in combat.gd and bike_visual.gd. Check with `scenes/test_bonus.tscn`.

## Fuel and pit stops (6.5), free roam only
- `Race.fuel` (scripts/race/fuel.gd) is made only when `roaming`; in every race it is null, and gauge, burning, service and prices do not exist.
- A free ride always starts with a full tank. The level is not saved; money for fuel, repair and tea goes through `Save.spend()`.
- Burning follows the engine's work (`Fuel.burn`). "tank" (litres) and "kmpl" (at 80 km/h) in `Bikes.CATALOGUE` are optional; without
  them weight and engine power give a figure. `THIRST` makes a tank of the starter last about 11 minutes of brisk riding.
- `RoadTrack.stops` holds the middle of the two stations of a road (`RoadsideStops.find`, no random numbers). `BikeBase.forecourt`
  is the paved ground past the verge there; Fuel sets it for the player alone, so in a race it stays 0 and nothing changes.
- On the forecourt below 50 km/h the player is `protected`; officers who chase him stand down while he is served.
- Buttons at the pump: punch fuel, kick repair, weapon tea. Check with `scenes/test_fuel.tscn` and autotest `pump=1`.
- The station itself is there in races too. `RoadsideStops.build` puts it up last: one mesh (`tools/modeling/fuel_stop.py`, finish 7 of
  road_kit.gdshader is its fresh paint), the concrete (`road_forecourt.gdshader`), one mesh of boards (sheet `signs_fuel_*`) and the tea stall.
  `SIGNS` and `SOLID` repeat places from the model, so change both together.
- Its ground is free for it alone: `RoadTrack._build_terrain_points` lays the land flat there, `Scenery._put` and `_group` leave out what would
  stand on it, `RoadTrack.add_obstacle` drops the solid part. New scenery that goes through these keeps off by itself.
- In the town the houses there are left out (`Town._lost`) and plastered walls close the gap to the next house.
- Autotest `stations=1` takes pictures of both stations from fixed places and measures frames; `stops=0` is the same road without them.

## Input actions
throttle W/Up/RT, brake S/Down/LT, rear_brake Space/RB, left A/Left, right D/Right, punch J/X-button, kick K/A-button,
weapon L/B-button, look_back C/LB, pause Esc/Start.
Any controller works. `InputSetup.shake()` vibrates the one in use; the player can turn it off in Options.

## Budget
60 fps at 1080p on an Apple M5: < 2000 draw calls, MultiMesh for repeated props, one shadowed sun.

## Distant vehicle models and dents
- `assets/models/traffic/<kind>_lod1.glb` (from 22 m) and `_lod2.glb` (from 75 m) are thinned copies of `<kind>.glb`.
  `tools/modeling/lod_check.py` measures see-through places, `lod_fill.py` closes them with triangles of the full
  model (run it once on fresh files, it adds up to 14 percent), `lod_render.py` draws eight views on magenta.
- After any change there: `godot --import`, then `scripts/ai/bake_dent_data.gd`, then `scenes/test_sim.tscn -- damage=1`.
- `vehicle_damage.gd`: `BARS` holds the box around each truck's and bus's bumper and under-run bar. If such a model
  changes shape, its box must follow.

## Vehicles of the Indian roads
- `Traffic.KINDS` holds every vehicle, `TrafficMix.MIX` says how often each comes on a road. Only the kinds of the road are loaded.
- `auto_passenger`, `lorry` and `bus_town` are our own. Their panels are empty in the model; `vehicle_signs.gd` lays plates
  (numbers from `NumberPlates`, see BIKE_LOOKS.md) and painted words over them. The words need the sign sheet `assets/textures/signs/signs_vehicles_*` and `signs.json`.
- `LorryLook.dress()` changes a lorry between its two paint sheets.
- `hatch_small`, `saloon`, `taxi` and `truck_mini` (6.5) are our own as well: `tools/modeling/veh_small.py <hatch|saloon|mini> <lod> all`
  writes the models (one baked material "Coat", glass and lamps). Their paint is baked white; `SmallCars.dress()` (small_cars.gd) gives
  colour, roof and load, drawn by `veh_coat.gdshader`. `saloon` and `taxi` share the model `saloon_old`: use `SmallCars.model(kind)` for
  file names. A new colour is a line in `SmallCars.PAINT`. White or yellow plates: `NumberPlates.PRIVATE`. After a new model: import, bake
  the dents, `scenes/test_cars.tscn -- models`. The texture imports are set to compressed (compress/mode=2) by hand.
- `Sfx.ENGINES` says which recording a vehicle's engine uses, and its pitch.
- The other cars are bought models, turned into right-hand drive by `tools/modeling/mirror_vehicle.py`. Run it once on a fresh
  model, then import and bake the dents.
- Code for trailers (`Trailer*` nodes) stays in `traffic.gd`, though no vehicle has one now.
