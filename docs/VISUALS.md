# Visual target: photorealistic (user requirement; overrides "slightly stylised" and earlier limits)
Original designs only: no real brands or logos, no other game's bikes, characters, places or look.

Rendering (F, scripts/fx/ and assets/shaders/fx_*): physically based light, HDRI sky and matching sun,
AgX tonemapping, auto exposure, SSAO + SSIL, SSR on wet/night roads, restrained glow, height/aerial fog,
volumetric fog and SDFGI on Ultra only, soft shadows with well-tuned cascades, TAA or MetalFX temporal
upscaling, per-object/camera motion blur via CompositorEffect, light depth of field in menus and crash shots,
heat haze, subtle grain and vignette. No heavy colour filter.
Motion blur: `LIGHTING.shutter` shortens the smear in daylight; tyres and bikes keep their outline (`moves()` in the shader).
Under every bike and car lies a multiplied dark patch (`Fx.contact_shadow`, strength `LIGHTING.shade`). It stays on the road
while a bike flies, so the gap shows the height. Mugilmalai has no sun shadows below Ultra: thick cloud.
Presets: Medium / High (default, 60 fps at 1080p output on Apple M5) / Ultra (30+ fps).
API: class_name Graphics, static apply(preset: String, env: WorldEnvironment, sun: DirectionalLight3D,
venue: Dictionary); motion_blur 0..1.

Road (A): asphalt with macro variation, cracks, patches, tyre marks, oil stains, worn paint, normal and
roughness detail, no visible tiling; puddles/wetness parameter; soft gravel-to-grass edge; terrain blended
by slope; dense wind-moved grass near the road; real-scale scanned rocks and trees with LODs.
Bikes and riders (B): clearcoat metallic paint, anisotropic/brushed metal, chrome, rubber, glass visor with
reflections, leather with normal detail and creases, dirt; working head, brake lights; bevelled edges;
natural poses with IK to bars and pegs, weight shift and suspension travel.
Traffic (C): clearcoat paint, glass, lights at night, dirt, contact shadows, no flat single-colour boxes.
Impacts: sparks, tyre smoke, dust, debris, skid decals. No blood or gore.
Assets: real-scale PBR (albedo/normal/roughness/AO), scanned where possible. Low-poly toy-style packs are
not acceptable for anything near the camera.

## Quality bar (user feedback: current graphics are "so bad"; wants modern big-budget open-world realism)
Benchmark the QUALITY of current big-budget open-world games, never their content. Do not recreate any
other game's city, map, landmarks, characters, vehicles, logos, interface, posters or screenshots, and do
not use their images as textures or trace them. The reference for every decision is photographs of real roads.
1. Light first: physically plausible sun/sky ratio, warm key and cool fill, bounce light, soft contact
   shadows everywhere, haze that builds with distance, believable exposure. Nothing floats or glows.
2. Density: no bare ground near the road. Layer grass, weeds, litter, gravel, bushes, trees, poles, wires,
   fences, buildings, distant hills. Vary scale, rotation, tint and age; no visible repeats.
3. Surfaces: every material has albedo variation, roughness variation and normal detail. Dirt, wear, stains,
   cracks, tar lines, faded paint, dust on vehicles. No pure flat colour anywhere.
4. Life: moving traffic with lights, wind in plants, drifting dust, birds, lit windows at night.
5. People and bikes: natural proportions and posture, cloth and leather creases, real contact with bars,
   pegs and seat, suspension and weight transfer.
6. Camera: real lens feel, restrained motion blur, fine grain, no heavy bloom, tint or vignette.
Reject any screenshot that shows primitives, untextured shapes, hovering objects, tiling, plastic skin or
empty horizons. Stand-ins must never appear in a finished screen; use a photo-lit real asset or nothing.

## Riders and bike surfaces
- Hands: `_grip_hand()` in bike_visual.gd closes the palm round the bar (`GRIP_OUT` holds which way each body's right grip
  points, from `tools/modeling/ride_targets.py`); `_hold` fades that in and out for punches, crashes and remounts. A new bike
  body needs its own `GRIP_OUT`, `HANG` and `STANCE` line. Hand to grip was 6 to 10 cm off in the tuck and in bends before this.
- Body: `_tuck`, `_hang` and `_sit` follow speed, lean and brakes a little late, as a body does.
- `fx_suit.gdshader` draws all leather. `gain` is 1 / the mean of the suit texture: without it black leather came out pure
  black and lost its folds. `fx_body.gdshader` draws the paint of bikes and helmets with the baked shade in vertex colour.
- The tail light is dim until the brake is used, so braking reads from the chase camera.
## Allangadi's shops (road id ironside)
- `scripts/road/shopfront.gd` builds the rows of three shops (five layouts) and what stands outside; `town.gd` picks
  trade, open/shuttered/dark, paint and place with random streams of their own, so other props never move.
- `road_shop` draws the solid parts, `road_shop_glass` the panes: a picture of a whole room is projected into the room's
  box (depth for one texture read), a window display stands half a metre behind the glass, the street is mirrored on top.
- Rooms, displays and flats come from `tools/modeling/shop_rooms.py` (Blender), then `pack_rooms.gd`.
  INSTANCE_CUSTOM.a holds one digit per shop: 0-7 open trade, 8 shuttered, 9 dark.
- Name boards are read from the shop sheet of the painted signs; `Town._shop_material()` hands their places to `road_shop` as `names`.
- Painted boards get no real lamp light at a distance, so at night `RoadSigns.Batch.add(..., flood)` lights them from their foot.
- Metres are model metres: x to the right, y up, z = 0 is the front wall.
- `scripts/road/bazaar.gd` (6.4) builds what makes it a bazaar: small shops along the foot of every scanned block (`front()`, each
  one stands on the pavement at its own height), sunshades, balconies, pipes and black tanks (`dress()`, `dress_row()`), bulb strings
  and stalls. Window places of the scanned blocks are in `BLOCKS`. All of it uses the `road_shop` material, so more pieces cost few calls.
- Walls: `Town.PAINTS` (pink, mint, sky, yellow, cream); `coat` in `road_facade` says what is painted over a scan (1 lime wash,
  2 wood, 3 whitewash). Rain streaks and window bars are drawn in the shaders.
- Bulb strings (`road_bulbs.gdshader`) hang from wall to wall every 51 m, never under 6.5 m, and are not solid. No real lights.
- Stalls stand only before closed shops, never at a crossing, 3 m or more from the lanes; their own bulb is worked out in `road_shop` (part 10).

## Ground, paint and roadside kit (6.4)
- `road_ground.gdshader`: `salt` = white crust with six-sided ridges, mud along the bank, brine that shows only the sky;
  `tea` = painted tea rows from about 40 m past the shoulder (`RoadTrack.tea_amount(s)` gives the same stretches to code
  that places plants); `fields` = small fields, flooded plots and salt pans on the land side of the coast. All are switched
  on in "ground" of the road files. Fine lines fade with the metres of ground under one dot, so nothing shimmers.
- Land: salt lies 2 m or more below the road and follows the road height averaged over about 500 m. The sea lies 3 m below the
  lowest point of the road; the road's own hills span about 20 m, so elsewhere it is 5 to 23 m down. One high headland
  stands where the race road is highest. Road heights and bends are untouched.
- `road_surface.gdshader`: black and white kerb stones in town, groups of white bars before bends and crossings
  (`RoadTrack.rumbles`, paint only), soil over the edge ("creep"), shop fronts mirrored in the wet street ("shop_glow").
- `tools/modeling/road_kit_in.py` (Blender) and `road_kit_pack.gd` make the kit in `assets/models/road/kit_*.res`; one shader,
  `road_kit.gdshader`, draws it all. `scripts/data/road_kit.gd` says which road uses what.
- Horizon ridge and bounce light per road: "lighting" in the road file, laid over `Graphics.LIGHTING`.

## Plants and props of the four country roads
- `scripts/road/india_plants.gd`: coconut palms (coast), palmyra (gorge), tea rows (hills), made by `tools/modeling/palms_tea.py`.
  Near mesh to 42 m, light mesh to 115 m, then one flat picture of four sides (`plant_far`). Colours come from "flora".
- Tea: `tea_fields()` lays out the fields first; other props say with "in_tea" (0..1) how many of them may stand in one.
  Rows get wider and clumps longer away from the road, so a 60 m deep field stays near 43,000 clumps.
- `scripts/road/india_props.gd`: boats, tea stall, salt heaps, boulder stacks and hills (only `rockA`, the one scan that is
  closed all round).
- "shore" in a props entry draws things up on the beach; "clear" keeps other plants off the ground of a stall.
- Before adding to a road, compare `scenes/test_road.tscn -- load=1`: pieces per kind, triangles and calls ahead of a rider.
