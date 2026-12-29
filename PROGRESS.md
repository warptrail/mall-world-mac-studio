## 2026-12-29 UTC — Astral Phase 0
- v2.1-relativity d29a7d8ef99ffc745fc49cd24e337969bc3ac43b. See ../References/SOURCES.md for both pinned subsets. Full archives pending local Git access.
- M2 8 GiB, macOS 27.2.1 arm64, Xcode 27.3 (27C47), SDK 27.3, Clang 21, Metal 32023.928 installed and version checked. Git 2.55, Homebrew 7.0.19, Node 24.18, npm 11.16.
- Open ../Evidence/Relativity.html#2107 in a WebGL 2 browser. No native app, GPU timings or M4 results yet.
- Disposable engine copy with Chromium installed via Playwright. npm ci, node --test relativity/world.test.js (3 passed), npm run relativity and npm run smoke:relativity passed. Chromium SwiftShader captures in ../Evidence/relativity.png and overview.png at 960×540. portrait.png at 390×800 uses a randomized seed. Full visual tour unverified.
- ../Evidence/seed-2107.json records eight edges. Port src/model.js random ordering and relativity/world.js to C++20 first. Compare route Iris → Lyra → Vesper → Solstice → Orion → Opal → Iris, widths, rises and seam frames in both directions. Then render scene.js geometry in MTKView and compare app.js camera and bloom against Iris.
- Mnemonic remains separate. Four Python lore tests passed in a disposable copy. world.cfg seed 617, lore off. Makefile selects MNEMONIC at compile time and needs OpenMP and Linux Embree 4. Preserve world.hpp generation separately from shading, lighting and temporal sampling. Neither CPU render configuration tested.

## 2026-12-29 UTC — Astral Phase 1, Iris preview
- d29a7d8ef99ffc745fc49cd24e337969bc3ac43b, local ARM64 Release. See README.md for commands. Launch build/Build/Products/Release/Mall World Studio — Astral.app with open.
- Native Metal view, seed 2107. Verified Walk, Space pause, Reverse and R reset in app. C++ path sampling and all eight fixture links passed. Xcode scheme MallWorldAstral built successfully.
- M2 8 GiB, 2320 × 1280, single sample, native resolution, depth32, 60 Hz target. Startup sample 35.4 fps / 28.22 ms, later 58.1 fps / 17.22 ms and 60 fps / 16.67 ms after reset. Draw cadence, not GPU timings.
- ../Evidence/Iris-Metal-2107.png vs ../Evidence/relativity.png. Matched intro framing at slightly different aspect ratios. Simplified shading, blank signs, no true bloom. Main loop only, abrupt court turns. M4, Finder double-click, drag, resize/focus, Metal validation, full loop, lighting edits and save/reopen unverified.
- Next verify inspector edits and JSON round trip across relaunch, then smooth court turns and test alternate links.

## 2026-12-29 UTC — Dreamwalker · The Impossible Atrium
- Owner pivot to playable exploration. GitHub v2.2-dreamwalker from d29a7d8ef99ffc745fc49cd24e337969bc3ac43b, verified 5b69f171658f0b3ba74e105c7229566a0266eea1 under native/Dreamwalker. Local native history branches from 35f3c7f. Prior Astral app remains available.
- Release build and launch commands in README.md. Open ../Dreamwalker.app. SwiftUI / Metal retained for the measured M2 path and existing camera. WebGL remains the reference. No WebGPU benchmark.
- bash test.sh passed seed fixture, path seams, jump, wall and rail limits, all eight forward links, continuous six-court cycle, recovery, motor, crouch, record shop, portal and Walker JSON. Observed live Iris to Lyra gravity rotation, portal count 1 in West Arcade, Escape, flight and recovery, motor switch, reset and resolution cap across test builds.
- Apple M2 8 GiB, native single-sample Metal, 141948 triangles. Startup 34 fps at 2320×1288, later sample 57.5. Capped movement sample 60 fps / 16.67 ms at 1920×1066. Not a sustained 1080p benchmark. Capture ../Evidence/Dreamwalker-2107.png.
- Fixed seed, authored collision envelopes, one portal pair, three shops. See README for limits. No formal M4 results, listening test, save panel relaunch or GPU validation. Next verify save/relaunch while on the bend and backwards portal crossing at oblique angles. Validate clearance before generalizing west arcade to new seeds.

## 2026-12-29 UTC — DreamWalker single-app repository
- Native baseline 599808f, web reference v2.1-relativity d29a7d8. Continue Play and Studio together on main in ~/Developer/mall-world/DreamWalker. Older relative evidence and shortcut paths refer to ~/Developer/MallWorld.
- bash test.sh passed all fixture and physics checks on Apple M2. README.md Release build succeeded with the installed Metal toolchain. Run open build/Dreamwalker/Build/Products/Release/Dreamwalker.app here.
- Repository transition only. No runtime changes, new screenshots, interactive launch, frame measurements or M4 checks. Next save on a bend, quit, reopen and compare player position and orientation, then cross the portal backwards at an angle.

## 2026-12-29 UTC — Private GitHub baseline
- warptrail/DreamWalker was empty. The GitHub connector replayed the three native revisions with matching Git trees. Local 388109d corresponds to GitHub 90312d8. The original local IDs remain intact.
- Only documentation changed since the tested Mac build. See README.md for launch and test commands. Direct Git authentication failed on this Mac. After authentication, fetch origin, verify matching trees and retain the original history when adopting origin/main. Next runtime check remains the save and reopen test on a bend.

## 2026-12-29 UTC — mall-world-mac-studio
- Renamed the local project, scheme, target and app from baseline e5dda37. Play and Studio share one target. Kept the bundle identifier and origin. GitHub main bcffaf7 has the same latest commit message, but Git authentication blocked direct tree comparison.
- Apple M2 arm64. README tests passed including eight links, physics, portals and JSON. Release built, signature verified and open launched build/Build/Products/Release/mall-world-mac-studio.app. No interactive, screenshot, performance or M4 checks.
- Earlier evidence and references are in ../Historical. The legacy checkout archive was byte-checked excluding build products. Cleanup of original copies awaits approval. Next verify save and reopen on a bend.

## 2026-12-29 UTC — mall-world-mac-studio · The Infinite Staircase
- From main `7f9e309` on `feature/spatial-topology-engine`. Tested ARM64 Release `5cd5505` with physics `52ab616`. The pre-existing local AGENTS.md edit stays outside these commits.
- Walk up four flights through A → B → C → D → A, light the fox with E, inspect the graph and unfold the loop. See SpatialTopology.md for layout and limits.
- `xcodebuild -project mall-world-mac-studio.xcodeproj -scheme mall-world-mac-studio -configuration Release -derivedDataPath build/spatial build` then `open build/spatial/Build/Products/Release/mall-world-mac-studio.app --args --stairs`. Signature verified. Observed F1/F3/F6 overlays, E, W across A → B (+3 m) and F9 reset in the app.
- `bash test.sh` passed the original eight links, controller and JSON tests plus 100 windowless laps, 400 crossings, +1200 m, 7017.57 m travel and maximum pose error 1.1e−7. Reverse, angled, stationary, jump, sprint, recovery and persistent fox checks passed. Metal API validation logged no errors for the staircase diagnostics and Iris.
- Mac14,2 Apple M2 8 GiB, 1920 × 1080 depth 5, single sample. One rendered benchmark lap finished at A, four crossings, +12 m, fox lit. First sample 46.9 fps. Subsequent one-second samples 59.9–60.1 fps (16.63–16.70 ms), 5–12 draws sampled, 59,719,680 Metal allocated bytes. Draw cadence only. M4, Mac Studio hardware and GPU capture untested.
- Local evidence in build/{topology.log,tour.log,metal-validation.log,iris.log,Circuit.mp4} and build/spatial/Build/Products/Release/{Stairs.png,Iris.png,frame-0216.jpg}. Silent demo uses 652 rendered frames at 24 fps. Media excluded from Git.
- Next manually save halfway through a jump at a threshold, quit, reopen and compare pose and fox state. Test oblique rail approaches at low recursion depth. The Atrium bend save/reopen check remains open.

## 2026-12-29 UTC — mall-world-mac-studio · v2.3 Relativity Atrium
- Branched from `af0372f` on feature/spatial-topology-engine. ARM64 Release app code `f2eae0d`. Existing app identity and old scenes retained. See RelativityAtrium.md for 16 regions, controls, transforms, budgets and limits.
- `xcodebuild -project mall-world-mac-studio.xcodeproj -scheme mall-world-mac-studio -configuration Release -derivedDataPath build/v23 build` then `open -n build/v23/Build/Products/Release/mall-world-mac-studio.app`. Signature verified. Walked onto the first bend, released an orb, opened build/bend-session.json via ⌘O and saw up (−0.66,0.75,0). Console seed 2107 reset to Palm Court.
- `bash test.sh` passed. 1,000 logical seeds, seven traversal layouts, three lamp/mesh checks, all portal sweeps, belt, two Möbius laps, staircase, gravity orb, clipping and a separate-process disk restore with 240 identical continuation ticks. Original eight links and 100-lap tests passed. See build/verified23.log.
- Mac14,2 Apple M2 8-core GPU, 8 GB, Metal 4, 2560 × 1664 display. Balanced, 1920 × 1080, depth 3, seed 2107. Rendered A → B → C with two bends and ending up (0,−1,0). Startup 48.3 fps. Next 27 one-second samples 58.9–60.1 fps, median 60.0 fps / 16.67 ms. Sampled median GPU 8.94 ms, CPU simulation and encoding 0.388 ms including 0.036 ms in simulation/camera. Metal allocated 121,880,576 bytes. See build/final-motion.log.
- Metal validation runs for Palm, Echo, Orchid, Möbius, Axis and Observer in build/Evidence. Silent demo build/Relativity-Atrium.mp4 passed Tests/frames.py, 652 frames, 1280 × 720, 24 fps. The luminance check detects gross discontinuities only.
- No M4, Mac Studio, GPU capture or long thermal run. Approximate contact, reflections, acoustics and authored district layouts. Next verify grazing jamb collisions and off-centre Möbius travel under varied gravity, then compare fixed views during depth changes.

## 2026-12-29 UTC — v2.3 integration
- Fast-forwarded main to 05ef857 and updated AGENTS.md for direct work on main. All bash test.sh checks passed, including 1,000 graphs and cross-process save and resume. No runtime changes or new GPU measurements. Next check grazing jamb collisions and off-centre Möbius travel.

## 2026-12-29 UTC — Creative assistant handoff
- Based on c3f7b31. CREATIVE_CONTEXT.md summarizes v2.3 for the isolated ChatGPT thread. Enabled the tracked pre-commit check locally. Missing update rejected, staged update accepted, git diff --cached --check passed.
- Documentation and workflow only. No build, launch, hardware tests or captures this session. See the v2.3 entry for launch commands and evidence. Next verify the thread reads the briefing from GitHub main. Portal frame and Möbius checks remain open.

## 2026-12-29 UTC — mall-world-mac-studio · v2.4 Sacred Architecture

- Branched `v2.4-sacred-architecture` from verified GitHub main af714d7. Kernel 76b6742, gravity and walking 31e4de6, Metal scene and UI f0bab25, Orchid platforms and continuous route check 6fb1cc8. Same app, scheme and bundle ID. Main stays at v2.3.
- Choose Travel → Cathedral of Gravity. Ride Aster → Bell, enter ECHO, ORCHID or SEVEN, or inspect the 12 courts and 30 routes with Geometry. Release launched directly into Aster. Verified Observer, Wireframe, Rendered, Dreamwalker and both directions of Travel between Palm and Aster in the native UI.
- `xcodebuild -list -project mall-world-mac-studio.xcodeproj`, then `xcodebuild -project mall-world-mac-studio.xcodeproj -scheme mall-world-mac-studio -configuration Release -derivedDataPath build/v24 build`. Launch with `open -n build/v24/Build/Products/Release/mall-world-mac-studio.app --args --cathedral`. README has benchmark and movie commands.
- `bash test.sh` passed on Apple M2, Mac14,2, 8 GiB. Legacy fixtures, 1,000 graphs and cross-process v2.3 resume passed. New checks cover 13 Archimedean vertex counts, seam and tile fixtures, 90 edges both ways across five solids, three bend settings, off-center travel, a continuous 1,280.39 m twelve-court walk back to Aster, belt and save continuation, jambs, inverted floors and platforms, six circuit settings, 10,000 scale round trips, a 24,000-tick hyperbolic walk and 558,514 sampled triangles. See build/v24-test.log.
- f0bab25, seed 2107, default date and site, fixed 1920 × 1080 single-sample Release tour Aster → Bell → Dawn, 120.63 m. After a 30.9 fps startup sample, 28 one-second samples measured 50.2–60.6 fps, median 60.0 fps / 16.67 ms. Sampled median GPU 10.71 ms, peak sample 30.68 ms, CPU simulation plus encoding median 0.217 ms. 17 draws, 284,909–306,697 triangles. See build/v24-motion.log. The test suite overlapped startup. Separate interactive adaptive samples dipped into the 30s in Observer with another instance open.
- Metal validation and local evidence under build/ include Aster.png, Sun.png, Rose.png, Garden.png, Orrery.png and the final build’s Orchid.png, Seven.png and Skeleton.png. Compared Aster before and after adding the enclosing gallery and window detail. Silent build/Cathedral-of-Gravity.mp4 passed Tests/frames.py at 1280 × 720, 24 fps, 652 frames, peak adjacent mean luminance change 32.87/255. This checks gross discontinuities only. Media stays outside Git.
- No Mac Studio, M4, GPU capture, long thermal run, Finder double-click or v2.4 save panel relaunch check. Experimental bounded hyperbolic chambers, opaque shop portals, approximate gravity-relative contacts and glass. No native Sigil source found. Next save on a moving inverted Orchid platform at minimum scale, quit, reopen, compare pose, parity, phase and travel, then step off near the rail.
