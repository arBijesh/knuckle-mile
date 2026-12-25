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
- The engine's SSAO and SSR need surface normals, which costs a second pass over the whole scene. Dry and damp roads
  below Ultra use ContactAoEffect (depth only); wet Ironside and Ultra keep the engine's versions.
- Judge a change by switching it on and off within one frozen frame. Heat and other programs move the GPU time of
  separate runs by several milliseconds.
