# Physics contract (believable, but always controllable)
Bikes stay road-relative (s, x, h) for riding: stable, cheap, fair AI. Physics modules feed that model;
true rigid bodies take over only for crashes, debris and knocked-over props.
Live riding is BikeBase.integrate() in scripts/bike/bike_base.gd, for the player, rivals and police alike:
  Shop stats set top speed, weight, braking and which bends hold. RideParams (ride_params.gd) adds the kind of bike:
  wheelbase, height of the weight, roll, springs, deepest lean. From that come
  - weight transfer: load_front, fork dive, front wheel lift and stoppie, light over crests, heavy in dips;
  - one grip per tyre, shared by turning and braking or pulling: slip_front, slip_rear, a tail that steps out
    (looks only, it never steers), about 37% less braking at the very limit of a bend;
  - the lean moves the bike: _lat_a is the pull of the tyres in the world, and lean = RideParams.lean_for(_lat_a), so
    tan(lean) = v*v / (r*g) up to about 45 degrees. Deeper it stays behind (RideParams.DEEPEST), because the tightest
    bends are still ridden at 2 to 4 g. A swerve on a straight has 1.0 to 1.3 g (SIDE_USE), less on wet, dirt and braking.
    Whatever is added to `lean` from outside (a kick) shows on top and fades. Rivals roll 1.4 times quicker than the player;
  - rear_brake (player): about 4 m/s^2, turns in a little tighter, slides the tail when leaned over; never throws him off;
  - _lift: power wheelies (strong bikes, low gears, upright, on the throttle) and a light rear wheel at full braking;
  - slipstream: up to 14% less wind behind riders and vehicles (Rival.wake_of), builds up in about 0.7 s;
  - a hit moves a bike about 1 m; the shaking (wobble) takes steering, grip and speed. The player's third quick kick
    in a row knocks a rival off (Combat.SHAKEN);
  - engine and gearbox: EngineData (scripts/data/engine_data.gd) has a torque curve, six gears, tyre, inertia, drag area and
    engine drag for every bike, class-typical and not of any real machine. RideParams turns them once into tables;
    drive = pull * torque_at(revs) / gear_top[gear], revs = speed / gear_top[gear] = share of the limiter. The torque
    is tuned by at most 3% so that top gear just meets air and rolling drag at the shop's top speed (tune);
    the first gears of the strong bikes are held by the front wheel (wheelie_a). The shop's "accel" is a rating only;
  - the scooter (`"belt": true` in EngineData) has no gears: `BikeBase._belt()` moves the ratio between gear_top[0] and gear_top[5] so that
    the revs stay near 90% of the limiter flat out and 46% on a closed throttle (RideParams.BELT_HIGH, BELT_LOW). `gear` stays 1, no
    gear_changed is sent, so there is no cut, no click and no nod; the HUD shows "Auto";
  - change up at up_at (where the next gear pulls more, or 98.5% of the limiter), from 82% of that when riding along;
    down below 78% on the brakes or at full throttle, 55% rolling. Down is always under up, so a steady speed never hunts;
  - rpm01 is the true engine speed, 0 at idle and 1 at the limiter; BikeBase.rpm() gives turns a minute. Up: 0.12 s without
    drive while the revs fall to the next gear. Down: 0.08 s, revs matched. The clutch slips off the line;
  - engine braking by revs and gear: at 100 km/h about 2.6 to 3 m/s^2 in 2nd and 1.6 in 6th, air included. Close to
    full braking it replaces brake at the rear tyre. Throttle and brakes answer after 0.03 to 0.10 s;
  - bikes without own figures (tests, the law) take those of the nearest engine of their kind, geared and tuned to their top speed;
  - off the road the drag comes in softly over VERGE_SOFT (1.5 m); the end of the verge is a spring that gives up to 0.3 m.
    crash.gd still throws sparks there.
  - suspension you can see: landings hand the whole fall speed to fork and shock (rear first), one dive, one rebound,
    still after about 0.5 s; seams and the road edge knock the wheels; BikeVisual._absorb() lets the rider follow later.
    Fork bottoms and swingarm are own parts of the km_* models, cut out by tools/modeling/split_sprung.py: run it again
    after rebuilding a bike. Check with scenes/test_suspension.tscn (numbers; dump= and draw_dump.py for a side view);
  Not changed by it: jumps, top speeds.
  Check with scenes/test_ride.tscn (numbers for every bike and a lone lap of every venue) and scenes/test_drive.tscn
  (times, distances, revs at each change, engine braking, hunting, verge; fails outside real limits).
  Steering help (player_bike.gd): "low" is the default; "off" is truly off, the bike keeps the way it points until
  the player steers back, and never leans into a bend by itself. With "low" a bike already leaned into a bend stays over for a moment.
Rivals (rival.gd) use the same bike and look ahead with it: _ride_ahead() repeats the sideways part of BikeBase._ride()
  in steps of 0.1 s, so when the roll, grip or steering there changes, change it here too (test_sim -- lone=1 guess=1 compares).
  - 30 times a second he feels 1 s ahead (_feel) and steers a little beside his line, so an S-bend does not throw him wide.
  - 10 times a second he scores places across the road, rides the best four at most 2.6 s ahead (_clear_speed) and takes the first
    that passes every vehicle with up to 0.5 m of air. None open: he slows so that he can stay behind (brakes 80% on a straight,
    55% in a hard bend). Traffic.x_ahead() tells him that cars move to the edge near the top of a hill.
  - The other half of the road costs more where a bend or crest hides it; he never passes on the far side of a car that comes.
  - He dodges a swing, and stays in a fight, only while the road beside him is free for 3 s; he does not dream behind a car.
  - Before landing from a jump he leans into the bend, or the first moment on the ground carries him wide.
Roads and jumps: gravity is real, so the road decides how a bike flies. Hills ("hills" in scripts/data/roads/*.gd) fall away slower
  than a thrown stone at 360 km/h and never lift a bike. Each crest ("crest_top" metres of rounding, "crest_slope")
  is made gentler in RoadTrack._add_crest() until longest_flight() keeps to the limits; the middle crest of a road is
  its signature and may fly furthest. Hollows between crests press the bike down. No grade is over 10%.
  Limits, checked on all 15 roads by scenes/test_bike.tscn -- --jumps (it fails when one is broken): up to 162 km/h
  under 0.35 s and 0.3 m; at 295 km/h at most two flights past 0.6 s or 0.8 m; nothing past 0.8 s or 1.2 m up to
  360 km/h, on the verge, or after being hit. longest_flight() must follow the rules of BikeBase._check_launch().
RideModel below is an earlier stand-alone version with its own speeds. Only its test (test_ride_physics.tscn) uses
it; that test also flies the live bike over crests and checks real gravity, 9.81.
P1 riding, scripts/physics/ride_*.gd (pure functions/RefCounted, no scene access):
  class RideModel: step(state: Dictionary, input: Dictionary, road: Dictionary, stats: Dictionary, dt) -> Dictionary
  Longitudinal: engine torque curve by gear, drag, rolling resistance, grade, wheelie/stoppie limits.
  Lateral: grip circle shared by braking and cornering, lean from lateral g, countersteer lag, surface grip
  (dry, wet, gravel, grass, sand), slides that can be caught. Vertical: fork and shock spring-damper, bumps,
  crests, landings. Returns the new state plus pitch, lean, fork, shock, slip_front, slip_rear, load_front.
P2 impacts, scripts/physics/impact_*.gd:
  class ImpactModel: resolve(a, b, contact) -> {impulse_a, impulse_b, severity, outcome: glance|wobble|crash}
  class CrashRig: rider ragdoll and bike rigid body from real velocities, sliding friction, settle, then hand
  back a safe roadside (s, x) for the run-back. Breakable posts, debris, hit push from punches and kicks.
Rules: 120 Hz fixed step, same result at any frame rate, no NaN, nothing through the road, energy never
grows on impact. TUNING.md numbers win over realism where they conflict. No blood or gore.
Bike and combat owners integrate these; physics agents do not edit their files.
Status: CrashRig is NOT connected. In its own batch test (60 crashes, roads cutter and saltpan) single parts still jump up to
0.49 m, joints open up to 0.77 m, and the bike can stop 0.2 m from the rider, too close to pick it up.
The live fall is BikeBase (_plan_slide, class Slide) with off_bike_pose.gd; bike_visual.gd limits every limb to 1300 deg/s.
  - The rider keeps his speed, flies under 9.81 m/s^2, then slides at RIDER_GRIP (0.77 g, plus air); the bike at BIKE_GRIP
    (0.55 g, plus air). On dirt both stop sooner. In a bend they go straight on until the edge of the ground.
  - Bent for play: friction is moved a little so both stop clear of posts, 3 to 9.5 m apart, 12 m after hitting something.
  - He goes over once at most (under 2 turns a second), and only when thrown high; else he drops and slides.
  - CrashSystem: over a car (below VAULT) he flies on with 28% of the difference in speed; at a truck he stops. A body
    that slides into a vehicle is stopped by it (block_slide). Traffic.struck pushes the vehicle by its mass and rocks it.
  Check with scenes/test_crash.tscn (heights, distances, braking, turning) and test_bike.tscn -- --continuity.
A fall costs the rider 10 health at 60 km/h and 40 at 160 km/h (BikeBase.fall_damage); he rides on with at least 60.
