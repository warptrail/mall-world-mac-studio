# mall-world-mac-studio | One native Mac engine

The canonical source for all Mac work is the private [warptrail/mall-world-mac-studio](https://github.com/warptrail/mall-world-mac-studio) repository. Use its `main` branch as the baseline. Keep `origin` pointed at `git@github.com:warptrail/mall-world-mac-studio.git` for both fetch and push.

All Studio work continues in the existing mall-world-mac-studio macOS app. Use `~/Developer/mall-world-mac-studio` on `main` as the sole active Git repository. The old Astral checkout and the two-studio brief are historical references. Do not resume their separate app roadmaps.

## Start from GitHub main

Work and commit directly on `main` by default. Reserve separate branches for major experimental changes. Routine work needs no pull request. After merging an experiment, switch back to `main`.

Check the working tree and both origin URLs before syncing. Fetch origin and compare local main with origin/main. Fast-forward a clean, behind checkout with `git merge --ff-only origin/main`. Preserve local edits and unpublished commits. If Git authentication is unavailable, compare against GitHub through the connector and report any unverified state.

The first GitHub import replayed the native revisions with new commit IDs. If the original local history and GitHub have different roots, compare their trees and preserve the original branch before adopting GitHub main. Never force-push or merge unrelated histories to reconcile the import. Use a clean clone of this same repository if needed. Keep mall-world-engine outside the native remotes.

## Working in this repository

1. Read the current request, README.md and latest PROGRESS.md entry. Check git rev-parse --show-toplevel, git status --short --branch, local changes and recent history. Preserve the owner's edits.
2. Keep the existing mall-world-mac-studio.xcodeproj, mall-world-mac-studio scheme and mall-world-mac-studio.app identity. Preserve the legacy bundle identifier for continuity. Iterate in place with focused local commits. Never create another app, repository or versioned copy for a feature, scene or release.
3. Build toward a general-purpose native game engine. Play and Studio use the same scene state, simulation, renderer and serialization. Add worlds as data, assets or modules. Keep reusable systems independent of individual levels. Let the owner edit, playtest, save and reopen without switching applications.
4. For implementation work, resume the next relevant unfinished check. Build and exercise the change, record evidence and identify the next test. Preserve working systems during incremental improvements.

## Bringing in version 2 changes

Use [warptrail/mall-world-engine](https://github.com/warptrail/mall-world-engine/tree/v2.1-relativity) read-only. The web baseline is v2.1-relativity at d29a7d8ef99ffc745fc49cd24e337969bc3ac43b. The native starting point is 599808f24918a94268e76928831d7dc6f2a5a699. Native main owns all future work.

Fetch version 2 revisions in a separate reference checkout. Compare scenes/astral-arcade/engine/relativity/ and its parent engine's src/model.js against the last pinned source. Record URL, branch, full SHA, date and selected changes. Preserve licenses and attribution. Port relevant behavior deliberately and verify against fixed fixtures. Never merge web history into main or replace native changes with a fresh snapshot.

Keep the app independently buildable and runnable without the web checkout, browser, server or Node. Keep reference snapshots, credentials, private projects, generated media and build products out of Git. Ask before publishing, creating remotes, pushing, modifying upstream or installing system-wide tools.

## Relativity reference checks

Use Node 22+ in a disposable engine copy. Run `node --test relativity/world.test.js`, `npm run relativity` and `npm run smoke:relativity` after installing locked dependencies and Chromium. Capture Iris Court and Overview at seed 2107. Preserve source-to-native mappings for world.js (seed, routes and gravity), scene.js (architecture and ringed sun), app.js (travel, view and bloom) and src/model.js (random sequence and mesh batching).

Match all six courts, alternate links, stepped flights and curved landings. Preserve centre-line travel, drag-look, Tour, exit choice, reversal and Overview. Treat editor flight as a separate camera. Verify a complete uphill loop returns to Iris with continuous orientation and the sun fixed at the atrium centre.

## Technical decisions

- Build ARM64 macOS apps in Xcode with SwiftUI and AppKit, an MTKView viewport, Metal Shading Language and C++20 procedural code. Use Swift/C++ interoperability or a narrow Objective-C++ bridge. Keep editor state, scene generation, rendering and serialization separate.
- Deliver a native Metal render path. Keep WebGL, Node, Python and Embree available as reference tools where useful. The finished apps should launch independently of a browser, local server, Blender or the original development toolchains.
- Maintain a functional M2 raster path. Query Metal capabilities at runtime and provide fallbacks. Use M4 hardware acceleration where supported and measured. Never infer hardware performance from API availability. Treat MetalFX and advanced ray tracing as later optimizations.
- Keep expensive generation and export off the UI thread. Reuse GPU resources, bound in-flight work and invalidate progressive accumulation when the camera, lighting or scene changes. Handle resizing, Retina scaling, focus loss and minimized windows.
- Use a large viewport, resizable native hierarchy and inspector, restrained brass accents and familiar macOS menus, shortcuts and undo. Connect controls to real scene state. Release movement keys on focus loss and suppress navigation while editing text.

## Acceptance checks

- Keep seed 2107 playable across all six courts, alternate links, gravity transitions and portals. Test collision, recovery, pause, focus, resize and switching between Play and Studio.
- Select a real scene object and edit three meaningful properties with visible results and undo. Verify that playtesting uses the edited world.
- Save, quit, relaunch and reopen. Compare seed, edits, camera and player state. Retain compatibility with existing saves.
- Measure FPS and frame time with hardware, drawable size, quality and scene recorded. Compare fixed reference views before changing lighting, materials or bloom.
- Verify the Release app launches from Finder. Mark checks complete only after observing them.

## Keep projects portable

The proposed `.mallworld` package is an interchange goal. Confirm existing implementations before claiming compatibility. Start with a small working save/load round trip and document it in `Specifications/SceneFormat.md`, `Architecture.md` and `Compatibility.md`.

- Store schema version, engine identity, generator version and seed in `manifest.json`. Define units, axes, handedness, colour space, camera conventions and time zone explicitly.
- Use stable object IDs and preserve manual overrides separately from generated defaults. Document the random generator and ordering. Compare known seed fixtures across languages.
- Use human-readable JSON for architecture, geometry, materials, lighting, cameras, atmosphere and audio as needed. Use relative paths under the package for assets and a preview. Reject escaping paths.
- Preserve unknown fields where possible. Warn about unsupported features before a lossy save. Test malformed input, older schemas and moving a package to a different folder. Save safely without corrupting the last good project.
- Keep engine-specific extensions separate. Document missing cloud importers and exporters. Implementing them upstream requires a separate owner request.

## Verification and handoff

Discover actual schemes with `xcodebuild -list -project <project.xcodeproj>`. Record working build and test commands in README.md. Use Metal validation and GPU capture when available. Compare screenshots with fixed seed, camera, lighting and time. Report measured results separately for M2 and M4. Label unavailable hardware and unrun checks explicitly.

### Creative assistant handoff

Include an updated root `CREATIVE_CONTEXT.md` with every change to `main`, including merges and documentation updates. For a fast-forward, prepare the update on the incoming branch before integration. Refresh the date and what changed, even if gameplay stayed the same. Keep the file short and self-contained for a separate ChatGPT thread reading only this file through GitHub. Describe the visitor experience, verified capabilities, limits and next checks in plain language. Label unapproved ideas and remove stale claims. Keep technical history in `PROGRESS.md`. Verify the staged handoff before committing. The local pre-commit check can be enabled with `git config --local core.hooksPath .githooks` in a checkout without other hooks. Push permission is still required.

### Engineering log

After each work session, update the repository's `PROGRESS.md` with the following short record.

```markdown
## YYYY-MM-DD — mall-world-mac-studio and milestone
- Source revision and local build tested
- What the owner can now do
- Build and launch commands, app path
- Tests run and results, including hardware and settings
- Screenshot or reference comparison paths
- Known gaps, blockers and untested hardware
- Next concrete action and how to verify it
```

Finish by telling the owner where to launch the app, what to try and what still needs verification. Keep these standing instructions stable. Track changing implementation status in the progress log.
