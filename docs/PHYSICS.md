# Physics contract (believable, but always controllable)
Bikes stay road-relative (s, x, h) for riding: stable, cheap, fair AI. Physics modules feed that model;
true rigid bodies take over only for crashes, debris and knocked-over props.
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
Status: CrashRig is NOT connected. In its own batch test (60 crashes, cutter and saltpan) single parts still jump up to
0.49 m, joints open up to 0.77 m, and the bike can stop 0.2 m from the rider, too close to pick it up. The live fall is
the laid-out slide in bike_base.gd with off_bike_pose.gd; bike_visual.gd limits every limb to 1300 deg/s off the bike.
A fall costs the rider 10 health at 60 km/h and 40 at 160 km/h (BikeBase.fall_damage); he rides on with at least 60.
