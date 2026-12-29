# The Grand Relativity Atrium · v2.3

## First walk

The default world spans 68 metres. Click to capture the mouse. **W** from spawn takes you onto the motorised flight. Release W once on it to ride to Meridian. Continue straight through Meridian to ride to the ceiling. Turn around and walk back against the belt. Normal walking speed exceeds the belt's 1.8 m/s. Look up on the bend to see the four smaller flights and ringed light.

**Esc** pauses movement and releases the pointer. The Travel menu offers direct access to all 16 regions, the original seed-2107 Atrium, and the standalone Infinite Staircase. Both legacy scenes retain their older save formats. Select Grand Atrium to come back.

| Location | Experiment |
| --- | --- |
| 0 Palm Court | Left of the central escalator, ORCHID opens into a 36 m square shop. The far INVERT exit reaches 2. On the right, AXIS opens into 12. |
| 1 Meridian Gallery | The next escalator takes you to 2. ARCADE opens onto 3. |
| 2 Inverted Galleria | The local floor is Palm Court's ceiling. ORCHID returns to the shop. |
| 3 Twilight Arcade | ECHO on the right connects back to the same gallery. Press E to change the shared gold light. |
| 4 Celestial Terrace | MOBIUS opens onto 7. Turn along the ribbon. One lap inverts the local normal and two restore it. Exit on the original side. |
| 5 Forgotten Concourse | INFINITY leads to 8. The return doorway is behind the north mosaic. |
| 6 Orchid | Walk between the two portals through the central aisle. |
| 7 Möbius | Stay on the strip and use the illuminated edges to follow the half twist. |
| 8–11 Staircase | Light the fox on 8. Walk up four flights, turning right on each mosaic. |
| 12–15 Axis stairs | Four small gravity planes encircle the suspended sun. The side doorway on Axis I leads to Palm. |

### Controls

- **WASD**, mouse, **Shift**, **Space** and **Control** move, look, sprint, jump and crouch. **R** recovers the safe grounded pose. **M** toggles ambience.
- **Q** releases a metallic test orb. **E** picks it up within 2.5 m and releases it when held. Otherwise E toggles the fox near it, the Twilight lamp in district 3 or the escalator motors elsewhere. **P** places a pink floor marker. The newest 64 persist.
- **F** and **O** switch to Architect flight and Observer orbit. Press again to return. In flight use Space and Control for vertical movement. Observer offers an exploded view and district isolation after Esc. These cameras leave the walker in place.
- **F1** or grave accent shows diagnostics, **F2** enables district and portal outlines in inspection modes, **F3** shows the graph and **F6** lists camera paths. Use the Topology menu if macOS intercepts function keys.
- With the pointer released, Console accepts `go 0` through `go 15`, `orb`, `mark`, `bounds`, `fly`, `orbit`, `walk` and `seed 23`. Regeneration resets exploration. Save first with **⌘S**. **⌘O** restores a saved JSON session.

## Layout and reference frames

```text
                 wall B ───────── ceiling C
                /   │             │       │
              A     └── F ── D ───┘       │
              └──────── E ────────────────┘
     A → Orchid → C     B ⇄ D      D ⇄ D
     A ⇄ Axis I ⇄ II ⇄ III ⇄ IV ⇄ I
     E ⇄ Möbius         F ⇄ North ⇄ East ⇄ South ⇄ West ⇄ North
```

This sketch shows selected seed-2107 paths. The full graph includes A–D and additional seed-dependent shortcuts. Gray graph edges are shared surfaces and orange edges are portals. The six external and four internal landings share a common visible chart. Orchid, the ribbon and each north/east/south/west stair bay have independent charts. A pose always includes a region ID. A path reaching a region does not duplicate its state.

[GravityAtlas.swift](Studio/GravityAtlas.swift) builds the region frames, surfaces, typed connections and portal graph. [Dreamwalker.swift](Studio/Dreamwalker.swift) integrates input at 120 Hz with the existing Walker. [ArcadeMesh.swift](Studio/ArcadeMesh.swift) constructs the architecture from those frames. C++ generates the four staircase meshes. Geometry generation and buffer uploads run on a background queue. The last completed set for the requested parameters becomes visible together. During regeneration the viewport waits for matching geometry before advancing physics.

Coordinates are metres, seconds and right-handed column vectors. A rigid frame has columns (right, up, back, origin). Directions use the first three columns. Placement uses all four. A local point on a bend is `p(s) + right(s) × lateral + up(s) × height`, where × here denotes scalar multiplication. A player is free to change lateral position or stop at any longitudinal coordinate.

| Connection | Position and transport |
| --- | --- |
| Conventional | A common planar chart with unchanged orientation and velocity. |
| Bend | The normal follows an explicit quarter turn about local right. For bend radius ρ, angle is arc distance divided by ρ. Apply the relative basis rotation to heading and tangent velocity. Grounded belt motion adds displacement separately. |
| Rigid doorway | Sweep against the outward plane. Transport the entire endpoint through `destination × halfTurnY × inverse(source)`, preserving residual displacement. |
| Gravity doorway | The same rigid operation maps up and momentum to the destination chart. Vertical speed and pitch remain relative to transported up. |

Gravity is `−magnitude × up`. Volumes override the surface magnitude by highest priority, with the first declared winning ties. The API permits zero magnitude. No zero-g room is placed by default. The ribbon uses a circular centre curve of radius 13 m and rolls its local frame by half the azimuth around the tangent. Its double cover tracks the physical side. At one revolution lateral and up are reversed. At two both agree again. The staircase holonomy is documented in [SpatialTopology.md](SpatialTopology.md).

The controller uses an upright swept footprint with height clearance through doors, smooth support ramps and box or round obstacle proxies. It is a kinematic approximation to a capsule. Air motion follows the support chart. The orb shares its transitions with damped floor bounce and friction. The energy readout sums positive authored rise times local acceleration in J/kg. It excludes jump work, losses and motor efficiency. Rigid transports preserve speed. The four-pool cascade dissipates velocity at each intake and moves the particle to the next nozzle via `head(next) × inverse(drain)`. Each local drop is 5.15 m. The loop deliberately restores gravitational potential.

## Rendering and budgets

[Aperture.swift](Studio/Aperture.swift) expands bounded camera paths and intersects projected portal bounds. [AtlasPass.swift](Studio/AtlasPass.swift) binds the associated transformed cameras. [Atlas.metal](Studio/Atlas.metal) tests fragment rays against ordered apertures and cuts away parent surfaces behind active openings. The stair bays use open exterior visibility. Shared depth handles the nearest opaque result. No per-portal render targets or mirror recursion are allocated. The existing legacy Metal passes remain separate.

| Preset | Maximum 16:9 height | Camera path budget | Detailed district range |
| --- | ---: | ---: | ---: |
| Performance | 810 | 6 | 28 m |
| Balanced | 1080 | 12 | 46 m |
| High | 1440 | 16 | 64 m |
| Cinematic | 2160 | 22 | 110 m |

Adaptive resolution may reduce dimensions to 65% of the preset cap. Benchmarks force 1920 × 1080. Reflections use local analytic probes, with no reflected scene geometry. The tinted glass material is opaque. Three in-flight frames bound dynamic GPU buffers. Telemetry samples simulation and CPU encoding time, the last completed command buffer's GPU interval, drawable cadence and Metal allocations. These are distinct measurements.

## Generator and persistence

World controls include seed, 60–92 m width, gravity, gallery density, planting and surrealism. Below 0.25 the main districts lie on a conventional grid. Higher values wrap around the void, with extra shortcuts above 0.65. The special exhibits remain reachable across settings. Seed changes vary connection assignments, widths and rises. The number of districts and architectural motifs remain authored. This generator is a family of layouts, not an arbitrary mall synthesizer.

Version 23 JSON records generator 1, authored settings, graph, route frames, current and safe poses, visited regions, discovered portals, marker and orb state, switches, elapsed animation phases and graphics options. The loader regenerates canonical architecture and checks the serialized graph before restoring. Files are written atomically. Inspection cameras and open panels are temporary. This is separate from the proposed portable .mallworld format.

## Known boundaries

The main layout uses orthogonal frames. Arbitrary up vectors work in the math layer but free-form tilted terrain is untested. The ribbon approximates off-centre arc length using the centre curve. Thin trim and ornamental objects do not all have independent colliders. Flight is a chart inspection camera. The exploded view offsets district meshes, with the underlying routes drawn at true scale. Portal budgets can truncate remote views. The soundscape uses procedural buffers and approximate source positions, hall reverb and filtered PA-like bursts. There is no full acoustic path solver. Tests do not prove every viewing angle, all possible seeds, temporal stability on every material or sustained performance on other devices.
