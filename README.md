# mall-world-mac-studio • The Impossible Atrium

Native ARM64 macOS 14+ vertical slice built on the Astral Metal preview. The WebGL 2 Relativity reference lives in the separate warptrail/mall-world-engine repository on v2.1-relativity. This target builds independently. Xcode needs its Metal toolchain.

From the folder containing mall-world-mac-studio.xcodeproj run

```sh
bash test.sh
xcodebuild -list -project mall-world-mac-studio.xcodeproj
xcodebuild -project mall-world-mac-studio.xcodeproj -scheme mall-world-mac-studio -configuration Release -derivedDataPath build build
open build/Build/Products/Release/mall-world-mac-studio.app
```

Click the viewport to capture the mouse. Escape pauses and releases it. Use WASD, Shift to sprint, Control to crouch, Space to jump, F to fly, R to return to the last grounded court or shop, B for camera effects and M for sound. Space and Control change altitude in flight. Exit flight to recover. Command-S and Command-O save and open JSON. The Studio button restores the guided camera and lighting editor.

## Places to try

- Walk straight onto the escalator. Press E near the stairs to stop or restart the motor. Walk over the bend, look for the next illuminated staircase and continue until Iris returns. All eight links permit independent movement in either direction.
- From the starting view strafe left into West Arcade. Look behind you for Iris and Echo. Step through a glowing frame in the back to exit by way of the other shop. Vinyl is across the balcony.
- Toggle the developer display with the grave key. Release the cursor to enter commands. Try court 0 through court 5, fly, fx or reset. The resolution button caps the drawable within 1920 × 1080 while preserving aspect ratio.

## Implementation and limits

Source baseline warptrail/mall-world-engine d29a7d8ef99ffc745fc49cd24e337969bc3ac43b. World.cpp translates src/model.js randomness and relativity/world.js topology and sampling, plus scene.js geometry. Walker.swift simulates at 120 Hz on local court planes and curved link surfaces with independent lateral motion, vertical impulses and quaternion transport. Rail and shop constraints use authored walkable bounds. These do not model every decorative mesh. The reference camera and ringed sun from app.js remain in Studio mode.

The paired portal maps (x,y,z) to (-18-x,y,16-z) and rotates velocity and view by a half turn. Renderer.metal draws the transformed world through a clipped aperture at one level. Portal previews are local to the shop. The renderer batches the static environment into one buffer. Frame times measure draw cadence. Ambience.swift synthesizes ventilation, electrical hum, machinery, water and steps. Use headphones for stereo direction.

This level uses seed 2107. Other seeds require validating that the extension does not intersect generated links. JSON is a prototype, separate from the proposed .mallworld format. The WebGL reflection path is untouched. The native shader approximates solar reflection. Full recursive views, general architectural generation, streaming, additional console tools, announcements and broad performance qualification remain future work.
