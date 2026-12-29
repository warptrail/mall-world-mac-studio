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
