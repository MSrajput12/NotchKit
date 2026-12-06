#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build
swiftc -swift-version 5 NotchKit/Core/Geometry.swift NotchKit/Core/Logic.swift NotchKit/Persistence/Store.swift Tests/main.swift -o build/tests
./build/tests
