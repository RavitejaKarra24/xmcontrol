#!/usr/bin/env bash
# Render the real SwiftUI hierarchy with fixture data; exclude App.swift entirely.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build
WORK=$(mktemp -d .build/sony-snapshots.XXXXXX)
trap 'rm -rf "$WORK"' EXIT
swiftc -parse-as-library -D SONY_SNAPSHOTS \
  "$PWD"/Sources/sony_for_mac/{Protocol,Bluetooth,Support,Controller,Automation,UI}/*.swift \
  Scripts/Snapshots.swift -framework IOBluetooth -o "$WORK/SonySnapshots"
"$WORK/SonySnapshots"
