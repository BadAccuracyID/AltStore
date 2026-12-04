#!/bin/bash
# Ad-hoc signs the unsigned AltStore.app with its entitlements and packages it as an IPA.
# AltServer copies the binary's entitlements when it re-signs the app; without them AltStore
# loses its app group and fails to launch ("The file “Apps” couldn’t be saved").
set -euo pipefail

src="${ALTSTORE_SRC:-$(cd "$(dirname "$0")/../../../AltStore-80045" && pwd)}"
task_build_root="${ALTSTORE_BUILD_DIR:-${TMPDIR:-/tmp}/altstore-80045-rebuild}"
output="$(cd "$(dirname "${1:?usage: package-ipa.sh <output.ipa>}")" && pwd)/$(basename "$1")"

staging="$task_build_root/ipa-staging"
rm -rf "$staging" && mkdir -p "$staging/Payload"
cp -R "$task_build_root/ios/Build/Products/Release-iphoneos/AltStore.app" "$staging/Payload/"
app="$staging/Payload/AltStore.app"

for framework in "$app"/Frameworks/*.framework; do
  codesign --force --sign - "$framework"
done
codesign --force --sign - --entitlements "$src/AltWidget/AltWidgetExtension.entitlements" "$app/PlugIns/AltWidgetExtension.appex"
codesign --force --sign - --entitlements "$src/AltStore/AltStore.entitlements" "$app"
codesign --verify --deep --strict "$app"

rm -f "$output"
(cd "$staging" && zip -qry "$output" Payload)
echo "$output"
