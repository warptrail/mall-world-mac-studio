# mall-world-mac-studio

A native macOS engine for exploring and editing impossible architecture. In the first playable world, **The Impossible Atrium**, six courts wrap around a ringed sun. Walk up a curved escalator and gravity turns with you. Keep climbing and you can arrive back at Iris Court.

**Play** gives you free movement through the mall. **Studio** lets you follow a guided route, change the lighting and save a camera setup. Both modes use the same world and Metal renderer in one app.

## v2.3 · The Grand Relativity Atrium

The default scene is the Grand Relativity Atrium. **Travel** opens all 16 regions and both legacy scenes. **World** controls generation, graphics and portal depth. See the [exploration guide, engineering notes and limitations](RelativityAtrium.md).

```sh
bash test.sh
xcodebuild -project mall-world-mac-studio.xcodeproj -scheme mall-world-mac-studio \
  -configuration Release -derivedDataPath build/v23 build
d=build/v23/Build/Products/Release
open "$d/mall-world-mac-studio.app"
```

Click in the viewport and walk forward. Stand still on the escalator, then walk straight across Meridian to reach the ceiling. Press **Esc** to release the mouse. Use **F1** for diagnostics, **Q** for an orb, **P** to mark a spot, **F** to fly and **O** for an orbit view. **⌘S** and **⌘O** save and reopen JSON sessions.

Run these optional checks one at a time with the interactive app closed. The benchmark exits automatically. Capture writes beside the app. The legacy recording flag also records the Grand Atrium when it is the active scene. FFmpeg is needed only for the optional movie and its frame check.

```sh
app="$d/mall-world-mac-studio.app/Contents/MacOS/mall-world-mac-studio"
"$app" --benchmark --tour
MTL_DEBUG_LAYER=1 "$app" --benchmark --capture --district=6
"$app" --record-stairs
ffmpeg -framerate 24 -i "$d/frame-%04d.jpg" -pix_fmt yuv420p -c:v libx264 -crf 17 -movflags +faststart build/Relativity-Atrium.mp4
python3 Tests/frames.py build/Relativity-Atrium.mp4
```

## Original Atrium and Studio

Select **Travel → Original Atrium** or launch with `--iris` for the following controls and formats.

## Build and launch

Use an Apple Silicon Mac running macOS 14 or later with Xcode and its Metal toolchain installed. The app runs independently of the web engine. The test script also uses Python 3.

Open [mall-world-mac-studio.xcodeproj](mall-world-mac-studio.xcodeproj) in Xcode, choose the **mall-world-mac-studio** scheme and **My Mac**, then press **⌘R**. For a Release build, run these commands from the repository root.

```sh
xcodebuild -project mall-world-mac-studio.xcodeproj \
  -scheme mall-world-mac-studio \
  -configuration Release \
  -derivedDataPath build build

open build/Build/Products/Release/mall-world-mac-studio.app --args --iris
```

## Take a first walk

1. **Ride the bend.** Click the viewport at Iris Court and walk straight onto the escalator toward Lyra. Press **E** near the stairs to stop the motor, then press it again to restart. Watch how the horizon changes as you cross the bend.
2. **Complete the loop.** Follow the illuminated stairs through Lyra, Vesper, Solstice, Orion and Opal to return to Iris. Two alternate links bring the total to eight. You can traverse every link in either direction.
3. **Find the portal.** From the starting view, strafe left into West Arcade. Turn around to find the Iris and Echo shops. Walk through a glowing frame at the back of one shop to emerge in the other.

## Play controls

| Input | Action |
| --- | --- |
| Click the viewport / Esc | Capture the mouse / pause and release it |
| Mouse / W A S D | Look around / move |
| Shift / Control / Space | Sprint / crouch / jump |
| E | Toggle a nearby escalator motor |
| F | Enter flight or return to safe ground |
| Space / Control in flight | Ascend / descend |
| R | Recover to the last safe grounded position |
| B / M | Toggle camera effects / sound |
| Grave accent (&#96;) | Toggle the developer console |

Press **Esc** to release the pointer before using the toolbar. Choose **1080p cap** to fit the drawable within 1920 × 1080 while preserving its aspect ratio. Choose **Retina** to restore native resolution.

In the console, enter `court 0` through `court 5` to jump to a court. Use `reset` to restart the player, `fly` to toggle flight or `fx` to toggle camera effects.

## Set up a shot in Studio

Choose **Studio** and open the inspector. Select **Iris Court** to choose a route. Use **Walk**, **Pause** and **Reverse** to position the guided camera. Select **Sun & lighting** to adjust exposure, rail and gallery lights, and solar glow. Choose **Play** to see the lighting while walking freely.

**⌘S** opens Save Project As. **⌘O** opens a saved JSON file and switches to the mode recorded by its format.

| Save from | What the file contains |
| --- | --- |
| Play (version 2) | Player state, recovery position and the Studio project, including lighting |
| Studio (version 1) | Seed, route, distance, camera angles, travel direction and lighting |

Save from **Play** if you want to resume mid-walk. A Studio file stores the guided camera separately from the player. Both formats currently use seed **2107**. The proposed `.mallworld` package format is not yet supported.

## Engine layout

| Source | Responsibility |
| --- | --- |
| [World.cpp](Studio/World.cpp) and [World.h](Studio/World.h) | Seeded C++20 geometry, route topology, surface sampling and the interface to Swift |
| [Walker.swift](Studio/Walker.swift) | 120 Hz movement, local gravity, collision bounds, recovery and portal crossings |
| [Renderer.swift](Studio/Renderer.swift) and [Renderer.metal](Studio/Renderer.metal) | Metal viewport, camera, input, shading and clipped portal views |
| [MallWorldMacStudio.swift](Studio/MallWorldMacStudio.swift) | SwiftUI controls, mode switching, inspector and JSON persistence |
| [Ambience.swift](Studio/Ambience.swift) | Procedural stereo sound for machinery, ventilation, water and footsteps |

The geometry and route model derive from [Mall World Engine v2.1 Relativity](https://github.com/warptrail/mall-world-engine/tree/d29a7d8ef99ffc745fc49cd24e337969bc3ac43b/scenes/astral-arcade/engine/relativity). The native implementation uses its own build and runtime. The [seed 2107 fixture](Tests/seed-2107.json) preserves the reference route data for regression tests.

## Verify a change

```sh
bash test.sh
```

The suite compares all eight links with the reference fixture and exercises the court loop, gravity transitions, jumping, crouching, collision bounds, motor controls, recovery, portals and JSON round trips.

For a manual save check, stop halfway around a bend in Play, save, quit and reopen the file. Compare your position, facing direction and local horizon, then walk across the seam in both directions. See [PROGRESS.md](PROGRESS.md) for recorded checks and remaining work.

## Current limits

- The West Arcade layout and collision bounds are authored for seed 2107. Decorative geometry can extend beyond the collision surfaces.
- Portal previews render one level deep. The native shader approximates the solar reflection.
- Studio currently supports route selection, camera placement and lighting edits. General mesh editing and world streaming remain future work.

## The Infinite Staircase

Select **Travel → Standalone Staircase**. Click the viewport and press **E** near the golden fox to light it. Walk straight up to the next mosaic, turn **right** and repeat four times. Look right across the rails partway up a flight. The level below is another view into the same graph. Use **Esc** to change recursion depth (1–8), switch back to the Atrium or save. **⌘S** and **⌘O** support a separate version 3 staircase JSON session including the graph, fox, player, counters and safe pose. This format is specific to the experiment.

While captured, use **F1** for telemetry, **F2** for portals, **F3** for the graph, **F4** for axes, **F5** for gravity, **F6** for the unfolded elevation diagram and tinted instances, **F7** for floor guides, **F8** for flight and **F9** to reset. Use Fn with the function keys if macOS intercepts them, or use the **Topology** menu. **R** returns to safe ground. The Atrium's Studio inspector is available after switching back to that scene.

```sh
bash test.sh
xcodebuild -project mall-world-mac-studio.xcodeproj -scheme mall-world-mac-studio \
  -configuration Release -derivedDataPath build/spatial build
app=build/spatial/Build/Products/Release/mall-world-mac-studio.app
open "$app" --args --stairs
```

For a repeatable moving 1080p sample, run the binary directly with the app closed. The benchmark exits automatically. Omit `--tour` for a stationary sample. Add `--capture` for a Metal frame beside the app.

```sh
"$app/Contents/MacOS/mall-world-mac-studio" --stairs --benchmark --tour
```

See [Spatial topology](SpatialTopology.md) for the coordinate conventions, rendering tradeoffs, recording recipe and test limits.
