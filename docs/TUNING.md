# Tuning targets (starting values; overrides ARCHITECTURE.md where they differ)
Mostly design judgement to be proven in playtests. Mechanics only: all content stays original.

Riding (B): step at 120 Hz, camera and bike on the same tick. Drift = curvature*speed^2*k. Airborne
gravity 22 m/s^2, 0.4-1.2 s of air, 30% steering in air. Lean max 45 deg, ~0.15 s smoothing.
Off-road cap 45% of top speed. Starter bike 190 km/h, best 290 km/h.
Camera: FOV 70->95 eased 0.3 s, height 2.2->1.6 m, +0.5 m trail at speed, roll 30% of lean, shake only
above 70% speed and < 0.05 m. Options must be able to reduce shake.
Run-back: slide <= 25 m, run 8 m/s, 3-5 s total loss; hold throttle to respawn after 3 s for a small
extra penalty; parked bike is never hit by traffic; 1.5 s protection after remount.

Combat (C): windup/active/cooldown s, reach m, damage:
  punch .10/.12/.35 1.5 8 | kick .18/.12/.60 1.8 6 +3 m/s shove | weapon .22/.15/.70 2.1 16
Rival windup >= .30 s. At most 2 rivals attack the player at once. Hitstop 40 ms light, 110 ms heavy.
Rider health regenerates 6/s after 4 s unhurt; bike health does not. Blend relative speed 20-30% when
alongside, released by throttle or brake. Shoving a rival into traffic is the best takedown.
Pace help: +-6% of pace, never above the bike's real top speed, capped at 150 m, zero in the last 20%.
Traffic 4-6 vehicles/km rising to 12; none hidden just past a blind crest.
Police: none in the first race, 1 from the third, max 2. Siren >= 4 s before contact. Bust only when the
player and an officer within 12 m have both stopped for 1.6 s (half as fast while he runs, never while he slides); expose bust_progress 0..1 for the HUD meter.
Most small roadside posts break and cost speed; only large solids crash the bike.
First race: rivals do 60% damage, light traffic, aim for ~60% of new players in the top 4.

Road (A): reflector posts every 12-20 m, larger props every 30-60 m, some overhead structures. Scenery
chunks 100-150 m, visible 800-1000 m. No SDFGI or volumetric fog.

Economy (E): win 1000 rising to 5000 by tier; 2nd 70%, 3rd 50%, 4th 35%, others 10%. Bikes 4000-30000,
70% resale, repairs <= 25% of winnings. HUD: bust meter and a grudge icon.

Audio (D): blend the two loops nearest current RPM, pitch = rpm/recorded rpm, 0.12 s shift dip; full
layers for the player and nearest 3 rivals. Wind ~ speed^2; whooshes for passing traffic and posts.

Field stays 8 bikes. Race lengths stay 5/7/9 km.
