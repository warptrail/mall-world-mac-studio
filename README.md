# Mall World Studio — Astral
Relativity 2.1, seed 2107. Apple Silicon, macOS 14+, Xcode with Metal compiler.

```sh
xcodebuild -list -project MallWorldAstral.xcodeproj
xcodebuild -project MallWorldAstral.xcodeproj -scheme MallWorldAstral -configuration Release -derivedDataPath build build
open 'build/Build/Products/Release/Mall World Studio — Astral.app'
clang++ -std=c++20 Studio/World.cpp Tests/check.cpp -o build/check
build/check | python3 Tests/check.py Tests/seed-2107.json
```

Space walks to the next court or pauses. Drag to look. Reverse mid-flight. R resets the camera. The sidebar offers lighting controls and jumps to main departures. Command-S and Command-O use prototype JSON for seed 2107 only. For a drawable PNG and startup timing next to the app, launch with --args --capture.

Based on warptrail/mall-world-engine v2.1-relativity d29a7d8ef99ffc745fc49cd24e337969bc3ac43b. Under scenes/astral-arcade/engine, src/model.js RNG and relativity/world.js topology and sample frames map to Studio/World.cpp. Its mesh builder translates relativity/scene.js and the central sun from app.js. Renderer.swift implements the app.js intro and path camera. Astral.metal approximates lighting, tile shading, fog and glow in one depth-tested raster pass.
