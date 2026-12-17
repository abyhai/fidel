#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
for platform in android ios; do
  if [[ -e "$platform" ]]; then
    echo "Refusing to overwrite existing $platform wrapper" >&2
    exit 1
  fi
done
temp="$(mktemp -d)"
trap 'rm -rf "$temp"' EXIT
flutter create --no-pub --org com.fidelkids --project-name fidel_kids --platforms android,ios "$temp/fidel_kids"
for platform in android ios; do
  cp -R "$temp/fidel_kids/$platform" "$platform"
done
flutter pub get
echo "Generated provisional native wrappers. Review before committing."
