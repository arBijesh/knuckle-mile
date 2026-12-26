# Knuckle Mile

An original motorcycle combat racing game for Mac, made with [Godot 4](https://godotengine.org). You line up against seven rivals on open roads, dodge traffic, stay ahead of the police and settle arguments with fists, boots and whatever you can grab.

![The pack at Neithal Karai, the coast road](docs/media/gullcoast.jpg)

> **Version 0.6.5, still being improved.** The whole game can be played from start to finish. Each version is one step in this repository's history.

## Features

- One season, the Five Lands Run, on five roads: Venpaalai (white desert), Semparai Ghat (red rock), Mugilmalai Ghat (hills in cloud), Neithal Karai (coast) and Allangadi (a wet city at night)
- Seven rivals with their own styles, from Lorry Mani to Idi Yazhini, who remember what you did to them
- Punches, kicks and weapons you can snatch from other riders
- Two-way traffic on the left: three-wheelers, painted lorries, town buses, small cars, yellow taxis and mini goods trucks; motorcycle police who can arrest you
- Tamil Nadu number plates, a different one on every bike and vehicle
- Tamil shop signs, road boards and advertisements, coconut palms, palmyras, tea fields and salt pans
- Free roam on all five roads: no countdown, no places, no finish line
- Fuel and pit stops in free roam: a tank that runs down, two fuel stations on every road, repairs at the pump and a tea stall
- Short, heavy jumps, and suspension you can see: fork and shock squash on landing, and the rider takes it in his knees
- Braking, power, bends and gear changes you can feel, in the view, the rider, the sound and the controller
- An engine model per bike, with its own torque curve and gears
- Crashes that leave their mark: bent bars, scraped tanks, dented cars, hanging truck bumpers and broken lamps
- After a fall the rider gets up where he landed, lifts the bike and rides on
- Pay for takedowns and close passes, slipstreaming, and a warning before a rival swings
- Prize money, repairs and twelve invented bikes, from a scooter to a superbike, from two invented makers, Karuvel and Ottam, in the garage; prices in rupees
- Easy, Normal and Hard; adjustable steering help; keyboard and gamepad, with vibration you can turn off

![The red-rock road of Semparai Ghat](docs/media/cutter.jpg)

![The night streets of Allangadi](docs/media/ironside.jpg)

![The garage, with the first bike, the Karuvel Thaatha 350](docs/media/bikes.jpg)

## Controls

| Action | Keyboard | Gamepad |
|---|---|---|
| Throttle / brake | W / S or Up / Down | RT / LT |
| Rear brake (tightens a bend, slides the tail) | Space | RB |
| Steer | A / D or Left / Right | Left stick |
| Punch / kick / weapon | J / K / L | X / A / B |
| Look back | C | LB |
| Pause | Esc | Start |

F3 shows the frame rate. After a crash, hold the throttle to run back to your bike. If the steering feels too hard, set **Options > Steering help** to High.

## Run it

You need a Mac with Apple silicon, macOS 13 or later, and Godot 4.8.

```bash
git clone https://github.com/arBijesh/knuckle-mile.git
cd knuckle-mile
godot --path . --import
godot --path .
```

The first start takes a few minutes while the graphics are prepared. To build the app, open the project in Godot and use **Project > Export > macOS**.

## How it is organised

| Folder | What it holds |
|---|---|
| `scripts/race` | One race, from countdown to results |
| `scripts/bike`, `scripts/physics` | Handling, crashes and the camera |
| `scripts/combat`, `scripts/ai` | Fighting, rivals, traffic and police |
| `scripts/road` | Tracks and scenery |
| `scripts/fx`, `scripts/perf` | Rendering, effects and frame pacing |
| `scripts/audio`, `scripts/ui`, `scripts/data` | Sound, menus, garage and saves |
| `docs` | Design, tuning, physics and performance notes |
| `licenses` | Where every sound and model came from |

## Credits and licences

The game's name, riders, bikes, places and roads are invented. It contains no material from any other game.

Sounds, models and textures come from many creators under CC0, CC BY 4.0, SIL OFL and public domain terms. Each one is listed with its author, source and changes in [`licenses`](licenses). **Those terms apply to the files whatever happens to the rest of the project**, and CC BY 4.0 files need their credit kept.

No licence has been chosen yet for the game's own code, so all rights to it are reserved for now.
