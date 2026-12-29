#!/bin/bash
set -eo pipefail
mkdir -p build
clang++ -std=c++20 -c Studio/World.cpp -o build/world.o
clang++ -std=c++20 build/world.o Tests/check.cpp -o build/check
build/check | python3 Tests/check.py Tests/seed-2107.json
swiftc -module-cache-path build/cache -import-objc-header Studio/World.h Studio/Walker.swift Tests/Physics.swift build/world.o -lc++ -o build/physics
build/physics
