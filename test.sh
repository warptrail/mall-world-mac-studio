#!/bin/bash
set -eo pipefail
mkdir -p build
clang++ -std=c++20 -c Studio/World.cpp -o build/world.o
clang++ -std=c++20 build/world.o Tests/check.cpp -o build/check
build/check | python3 Tests/check.py Tests/seed-2107.json
swiftc -module-cache-path build/test-cache -import-objc-header Studio/World.h Studio/Walker.swift Tests/Physics.swift build/world.o -lc++ -o build/physics
build/physics
swiftc -module-cache-path build/test-cache -import-objc-header Studio/World.h Studio/{Walker,Topology,Staircase}.swift Tests/TopologyChecks.swift build/world.o -lc++ -o build/topology
build/topology
swiftc -module-cache-path build/test-cache -import-objc-header Studio/World.h Studio/{Walker,Topology,Staircase,GravityAtlas,Dreamwalker,ArcadeMesh,Aperture}.swift Tests/AtlasChecks.swift build/world.o -lc++ -o build/atlas && build/atlas
build/atlas save build/bend-session.json
build/atlas reopen build/bend-session.json

sacred=(Studio/{Walker,Topology,Staircase,GravityAtlas,SacredGeometry,Heptagon}.swift)
swiftc -module-cache-path build/test-cache -import-objc-header Studio/World.h "${sacred[@]}" Tests/Geometry.swift build/world.o -lc++ -o build/geometry
build/geometry
swiftc -module-cache-path build/test-cache -import-objc-header Studio/World.h "${sacred[@]}" Studio/{Cathedral,Pilgrim}.swift Tests/Vault.swift build/world.o -lc++ -o build/vault
build/vault
swiftc -module-cache-path build/test-cache -import-objc-header Studio/World.h "${sacred[@]}" Studio/{Cathedral,Pilgrim,Dreamwalker,ArcadeMesh,SacredArt}.swift Tests/Art.swift build/world.o -lc++ -o build/art
build/art
