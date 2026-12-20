#!/bin/bash
# Runs the tests in Tests/ against the app's code, without the app's own main.swift.
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p build
SOURCES=$(ls Sources/*.swift | grep -v '/main.swift$')
swiftc -swift-version 5 -target arm64-apple-macos15 -o build/taprow-tests $SOURCES Tests/*.swift
build/taprow-tests
