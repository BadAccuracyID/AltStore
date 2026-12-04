#!/bin/bash
# Builds unsigned AltStore (iPhone) and AltServer (Mac) from the fix/80045-windows-anisette worktree.
set -euo pipefail

src="${ALTSTORE_SRC:-$(cd "$(dirname "$0")/../../../AltStore-80045" && pwd)}"
task_build_root="${ALTSTORE_BUILD_DIR:-${TMPDIR:-/tmp}/altstore-80045-rebuild}"
mkdir -p "$task_build_root"
cd "$src"

common=(CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO
  GCC_TREAT_WARNINGS_AS_ERRORS=NO RUN_CLANG_STATIC_ANALYZER=NO BUILD_VARIANTS=normal)

if [ -z "${SKIP_MACOS:-}" ]; then
echo "AltServer..."
xcodebuild -jobs 4 -workspace AltStore.xcworkspace -scheme AltServer \
  -configuration Release -destination platform=macOS,arch=arm64 \
  -derivedDataPath "$task_build_root/macos" \
  -clonedSourcePackagesDirPath "$task_build_root/macos-packages" \
  "${common[@]}" ARCHS=arm64 ONLY_ACTIVE_ARCH=YES MACOSX_DEPLOYMENT_TARGET=13.0 build \
  > "$task_build_root/macos.log" 2>&1
fi

echo "AltStore..."
xcodebuild -jobs 4 -workspace AltStore.xcworkspace -scheme AltStore \
  -configuration Release -sdk iphoneos -destination generic/platform=iOS \
  -derivedDataPath "$task_build_root/ios" \
  -clonedSourcePackagesDirPath "$task_build_root/ios-packages" \
  "${common[@]}" IPHONEOS_DEPLOYMENT_TARGET=17.4 \
  'FRAMEWORK_SEARCH_PATHS=$(inherited) $(BUILT_PRODUCTS_DIR)/KeychainAccess' build \
  > "$task_build_root/ios.log" 2>&1

printf 'Unsigned build products:\n%s\n%s\n' \
  "$task_build_root/ios/Build/Products/Release-iphoneos/AltStore.app" \
  "$task_build_root/macos/Build/Products/Release/AltServer.app"
