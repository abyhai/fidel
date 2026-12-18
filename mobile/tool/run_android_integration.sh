#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
output=build/native-validation/android-integration
mkdir -p "$output"
git rev-parse HEAD > "$output/source-sha.txt"
flutter --version --machine > "$output/flutter-version.json"
adb -s emulator-5554 shell getprop ro.build.version.sdk | tr -d '\r' > "$output/android-api.txt"
grep -Fx '35' "$output/android-api.txt"
flutter devices --machine > "$output/flutter-devices.json"
node -e 'const fs=require("node:fs");if(!JSON.parse(fs.readFileSync(process.argv[1],"utf8")).some(d=>d.id==="emulator-5554"&&d.isSupported))throw new Error("Expected Android emulator unavailable to Flutter");' "$output/flutter-devices.json"
flutter test integration_test/native_learning_test.dart --device-id=emulator-5554 --no-pub --reporter expanded 2>&1 | tee "$output/learning-integration.log"
git diff -- android pubspec.lock > "$output/source-diff.patch"
git diff --exit-code -- android pubspec.lock
