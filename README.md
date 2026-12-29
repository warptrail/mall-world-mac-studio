# mall-world-mac-studio

A native macOS engine for exploring and editing impossible architecture. In the first playable world, **The Impossible Atrium**, six courts wrap around a ringed sun. Walk up a curved escalator and gravity turns with you. Keep climbing and you can arrive back at Iris Court.

**Play** gives you free movement through the mall. **Studio** lets you follow a guided route, change the lighting and save a camera setup. Both modes use the same world and Metal renderer in one app.

## v2.4 experiment · Cathedral of Gravity

On `v2.4-sacred-architecture`, choose **Travel → Cathedral of Gravity** in the Grand Relativity Atrium or launch directly.

```sh
bash test.sh
xcodebuild -list -project mall-world-mac-studio.xcodeproj
xcodebuild -project mall-world-mac-studio.xcodeproj -scheme mall-world-mac-studio \
  -configuration Release -derivedDataPath build/v24 build
d=build/v24/Build/Products/Release
open "$d/mall-world-mac-studio.app" --args --cathedral
```

1. Click the view at Aster Court. Hold **W** until you reach the moving stairs between ECHO and SEVEN. Release **W** and look up on the glass bend. Walk on into Bell Court. The five brass spokes lead to adjacent faces. Their colored tips match the destination signs.
2. Follow a pink split diamond into **ECHO**. Your reflection changes handedness. The seven-sided sign at **SEVEN** leads to a hyperbolic arcade. **E** there returns you to the entrance court.
3. Enter **ORCHID** through the pentagon. Each inner doorway makes you smaller relative to the store. The number of pentagons marks the floor. Follow **INFINITY** on the last floor to return near the foot of the stairs with a transformed frame. Use **RETURN** to leave. Walk through **INVERT** on the right to reach the perpendicular ceiling flight. A brass platform shuttles up and down on the left.
4. Use **E** to stop or start the machinery, **R** to recover, **F1** for telemetry, **F** for free flight and **O** for orbit. **Esc** releases the pointer. **Geometry** switches between architecture, wireframe and combined views. Try **Observer** with **Polyhedral edges** and **District graph** together. Changing solid or recursion depth resets the walk. Changing bend shape during a ride puts you back on its departure face.
5. **⌘S** and **⌘O** use a version 24 JSON walk, with generator inputs, body, room, motor clocks, transported frame, visited courts and hyperbolic chart position. Inspector overlays and editor camera are transient. **Travel → Grand Relativity Atrium** returns to the previous world and its Travel menu.

### Reproduce evidence

Run one binary at a time. The movie is silent. The capture writes `Cathedral.png` next to the app. Add one of `--rose`, `--garden`, `--sun`, `--orchid`, `--seven` or `--observer --wire` for a different view. The generic benchmark log calls accumulated travel “gain” in this scene. Its legacy portal depth field does not apply to the Cathedral.

```sh
app="$d/mall-world-mac-studio.app/Contents/MacOS/mall-world-mac-studio"
"$app" --cathedral --benchmark --tour
MTL_DEBUG_LAYER=1 "$app" --cathedral --benchmark --capture --sun
MTL_DEBUG_LAYER=1 "$app" --cathedral --record-stairs
ffmpeg -framerate 24 -i "$d/frame-%04d.jpg" -frames:v 652 -pix_fmt yuv420p -c:v libx264 -crf 17 -movflags +faststart build/Cathedral-of-Gravity.mp4
python3 Tests/frames.py build/Cathedral-of-Gravity.mp4
```

### Construction and limits

- [SacredGeometry](Studio/SacredGeometry.swift) generates mathematical point sets, curves, tiles, a Klein immersion and a perspective projection of a rotating tesseract. Those constructions do not implicitly provide collision. The 13 Archimedean orbits are vertex sets. Only the five Platonic layouts and explicitly authored charts support walking.
- [Cathedral](Studio/Cathedral.swift) derives local up from inward face normals. The dodecahedron has a 50 m inradius. Each pentagonal district has its corners cut back for storefronts. Its five edge directions survive as exits. The same circular bend and ramp envelope drive both mesh and movement. Near ties in flight, the current face takes precedence, then the first matching index. A pedestrian stays on the occupied surface until crossing a boundary.
- [Pilgrim](Studio/Pilgrim.swift) transports velocity, facing and a separate basis along each bend. Parity controls the mirrored horizontal axis, input and view. Crossing a scale gate multiplies linear velocity, acceleration, eye height, jump height and body dimensions by the actual scale ratio. Mass and local time stay fixed. Scale saturates at 0.55–1.5. Return gates restore the previous nominal floor scale. Distance excludes portal separation. Circuit rotation and reflection affect the traveller independently of distance.
- [Heptagon](Studio/Heptagon.swift) uses hyperboloid boosts for movement and parallel transport. Half turns rebase the current chamber. The renderer projects 29 or 85 nearby chambers into an observer-centered Klein disk. Vertical geometry is Euclidean. Repeated cells share artwork and have no persistent per-cell objects.
- [SacredArt](Studio/SacredArt.swift) uses a mean lunar cycle, UTC day, coordinates and seed to choose palette, fountain jets, mirror destination, escalators, mosaic phase and instrument orientation. This is an artistic clock. No Sigil Engine or precision ephemeris was found in the native source.
- The shop thresholds switch charts without a live preview. Collision uses floor envelopes, rails, doorway limits and simplified furniture footprints. Stair treads, water and moving decks are kinematic. The water loop dissipates speed at each drain. Glass uses approximate blending. The overview removes near districts and the outer lining for visibility. Some diagnostics apply only to the exterior. The legacy orb and markers remain in the Grand Atrium.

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
