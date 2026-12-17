#!/usr/bin/env bash
# Verify the reviewed checkout. Never regenerate or replace native wrappers.
set -euo pipefail
cd "$(dirname "$0")/.."
command -v flutter >/dev/null || { echo 'Flutter 3.27.4 is required.' >&2; exit 1; }
command -v node >/dev/null || { echo 'Node 22+ is required.' >&2; exit 1; }
flutter --version --machine | node -e '
let text = "";
process.stdin.on("data", chunk => text += chunk);
process.stdin.on("end", () => {
  const version = JSON.parse(text);
  if (version.frameworkVersion !== "3.27.4" || version.dartSdkVersion !== "3.6.2"
      || version.frameworkRevision !== "d8a9f9a52e5af486f80d932e838ee93861ffd863") {
    throw new Error("Use reviewed Flutter 3.27.4 / Dart 3.6.2.");
  }
  if (Number(process.versions.node.split(".")[0]) < 22) throw new Error("Node 22+ is required.");
});'
node ../tool/check-native-config.mjs --root=..
flutter pub get --enforce-lockfile
echo 'Committed native wrappers verified; locked dependencies resolved.'
