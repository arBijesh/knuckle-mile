# Performance on Mac (user requirement)
Native arm64, Metal. Target: High preset holds 60 fps at 1080p output on an Apple M5 with 16 GB, including
the end of a 20-minute continuous session, with ~25% frame-time headroom so the chip need not slow down.
- Frame rate option: V-Sync / 60 / 120 / Uncapped. Uncapped = V-Sync off, Engine.max_fps 0. Default V-Sync.
- No built-in limiter in gameplay. Never change macOS power, thermal or system settings.
- Optional dynamic render scale (off by default) as a safety net.
- Report median, 1% low and worst frame, not just averages. No shader-compile hitches after loading.
- Memory below 6 GB in total.

## Findings to design for
- Judge capacity by the uncapped median frame time: <= 12.5 ms on High at the END of a long run.
- Fullscreen native is about twice the pixels of 1080p: choose render scale from the real output size.
- Graphics owns MSAA, TAA/MetalFX and render scale. Do not pay for MSAA and temporal AA together.
- Chunk every MultiMesh along the road with visibility ranges; no shadows on far chunks.
- Show every effect once while loading. Pause the race when the window loses focus.
- Never use TIME in the shader of scenery that is drawn in large numbers: the engine then draws all of it a second
  time for motion vectors. Scenery passes its own `clock` instead.
- The engine's SSAO and SSR need surface normals, which costs a second pass over the whole scene (2.5 ms in Allangadi).
  Only Ultra uses them. Below it ContactAoEffect shades corners from depth, and `road_surface.gdshader` draws the long
  reflections of street lamps, tail lamps and headlamps on wet tarmac; `Fx._lamp_reflections` hands it the nearest 12.
- GPU milliseconds mean little when the picture is held at 60 a second (also with V-Sync off, in a window): the chip
  clocks down until a frame takes about 14.2 ms, so light and heavy settings read the same. Compare variants only where
  the numbers differ between them.
- Judge a change by switching it on and off within one frozen frame. Heat and other programs move the GPU time of
  separate runs by several milliseconds.

## Steadiness
Tests without a window: `scenes/test_steady.tscn -- --long rounds=4 | --pad | --music | --extras`, and `--even` with `--fixed-fps 144`.
- Bikes, cars and camera move 120 times a second. On displays that do not divide into that (144, 100, 75 Hz) and
  uncapped, `SmoothMotion` draws them between two steps and puts the exact values back before the next one, at most
  1/120 s behind. It is off on 60 and 120 Hz. A new field that BikeVisual draws and step() changes belongs in its lists.
- `load()` on a WorkerThreadPool thread leaks a small engine object each time. Use `load_threaded_request` on the main
  thread and `load_threaded_get` on the worker.
- Leave through `main._quit()`: it stops all sound first, or playing recordings are reported as leaked.
- Without a window the game uses its own save file, never the player's.
