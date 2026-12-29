# Spatial topology · The Infinite Staircase

## What changed

At `7f9e309`, the C++ generator baked all courts into one vertex buffer. `samplePath`, `Walker.moveCourt`, camera placement, the paired shop mask and the solar reflection all used the same world origin. That is still the contract for The Impossible Atrium and versions 1 and 2 of its saves. The new scene shares the app, controls, 120 Hz Walker integration, viewport, command queue and depth attachment. It supplies a separate coordinate model, collision solver, procedural mesh per region and Metal material pass.

```text
                 region graph                         unfolded height
       A North <----------> B East                                   A  +12
          ^                   ^                                D ___/    +9
          |                   |                          C ___/          +6
          v                   v                    B ___/                +3
       D West  <----------> C South          A ___/                       0

  input → Walker.integrate → SpatialPlayer.step → region + local pose
                                                    ↓
  drawable ← depth-tested meshes ← virtual cameras ← unfold paths
```

## Coordinates

Metres, seconds, right-handed XYZ, +Y up, forward −Z, +X right. A portal frame's origin is its threshold centre. Local +Z points out of its room. Local X spans the opening and +Y points up. Matrices act on column vectors, rightmost operation first. With outward normals on both sides, `T = destination × diag(−1,1,−1,1) × source⁻¹`. All traversals use proper rigid transforms. Translation affects points only. `Rigid` exposes a matrix, quaternion, inverse and composition. Cardinal axes remain exact. Relative pitch, vertical speed and eye height are scalars in the transported up frame.

Each region has a 6 m wide landing, 20 rises of 0.15 m over 8 m and a 3 m top apron. The exit at (0,3,−14) connects to (3,0,0). The mapping is `(x,y,z) → (z+17,y−3,−x)`. An ascending walker now faces −X, walks to the mosaic and turns right toward −Z. After four crossings the product is a translation of (0,−12,0). Its inverse places the next image of A 12 m higher. The player's local pose returns to its start after walking the same route and making the turns. There is no forced centring or camera steering during free play.

## Graph, controller and state

- `SpatialWorld.add` returns a stable array index. `connect` creates paired directed edges. `validate` checks reciprocal links, rigid frames and compatible gravity. Sorted JSON keys and stable arrays give deterministic graph bytes. `Staircase.build` declares the four bays. `staircaseMesh` constructs the corresponding local C++ meshes in the background.
- `SpatialPlayer` reuses `Walker.pose.court` as the region ID. Floor, safe pose, forward and velocity belong to that region. The solver sweeps a segment against signed portal planes. It rotates the unused displacement after the hit. Standing on the plane does not count. The 0.32 m clearance around jambs and shared flat aprons allow a body to straddle a seam. The smooth collision ramp follows the stair pitch. The shortest apron is much longer than the maximum 0.054 m walk step. The solver assumes at most one threshold per tick.
- `travel` sums local displacement before coordinate changes. `gain` sums positive changes in supporting floor height, excluding jumping and flight altitude. Four net directed crossings count a circuit in either direction. The fox's illumination belongs to A. Every view reads that same flag. Session version 3 stores the player, graph, safe pose, counters and transform. Reload checks against the authored graph before indexing meshes.
- The transform API handles arbitrary rigid bases. Current floor collision assumes horizontal +Y-up landings with axis-aligned openings. Scale, tilted collision planes, arbitrary mesh collision, and editing topology in Studio are future work. Plant leaves and trim are decorative. Free flight bypasses solid geometry.

## Portal rendering

Breadth-first expansion skips immediate inverse edges and retains other repeated visits. Each path maps the eye and camera basis into the destination. The same transforms put ancestor aperture frames in that camera's coordinates. The fragment pass intersects the eye ray with those planes in order. Closed apertures reject misses and geometry in front of the threshold. Open galleries also permit sightlines through the exterior void outside the wall. Opaque geometry from all paths uses one depth32Float buffer and identical projection parameters. The nearest visible surface wins.

This works for the staircase because its unfolded bays do not occupy competing solid volumes. A general scene with mutually overlapping interiors behind opaque walls would need source-side partitioning or a stencil pass. Stencil recursion adds depth restoration work, offscreen targets add per-view bandwidth and memory, and an oblique near plane alone clips only one half-space. The current pass uses no per-portal textures. Metal receives up to eight gate frames per draw. A conservative sphere rejects offscreen meshes without pruning visible descendants. Depth 5 is the default. At most 17 paths, four persistent bay buffers, three in-flight command buffers and one sky draw bound normal rendering. Low depth visibly truncates distant architecture. The staircase uses analytic highlights and ceiling reflections, with no reflected camera recursion. The legacy Atrium shader is unchanged.

## Reproduction

Run the [README checks](README.md#the-infinite-staircase). `Tests/TopologyChecks.swift` drives the same controller for 100 laps without resetting pose, then checks reverse travel, aperture clearance, stationary and oblique crossings, momentum, graph serialization and persistent state. The 100-lap test runs without a window. `--tour --benchmark` renders one circuit at two physics ticks per frame. The log reports app draw cadence, not GPU execution time.

For a silent 24 fps demonstration, the capture mode advances five physics ticks per frame, lights the fox and looks across the void on B. It writes 652 JPEGs beside the app and exits. FFmpeg is only used for encoding the optional movie.

```sh
dir=build/spatial/Build/Products/Release
"$dir/mall-world-mac-studio.app/Contents/MacOS/mall-world-mac-studio" --stairs --record-stairs
ffmpeg -framerate 24 -i "$dir/frame-%04d.jpg" -c:v libx264 -crf 18 -pix_fmt yuv420p -movflags +faststart build/Circuit.mp4
```
