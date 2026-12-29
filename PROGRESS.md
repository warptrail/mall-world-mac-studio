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
