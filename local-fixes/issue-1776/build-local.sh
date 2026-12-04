#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."

task_build_root="${ALTSTORE_BUILD_DIR:-/tmp/altstore-1776-rebuild}"
mkdir -p "$task_build_root"

common=(CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO
  GCC_TREAT_WARNINGS_AS_ERRORS=NO RUN_CLANG_STATIC_ANALYZER=NO BUILD_VARIANTS=normal)

xcodebuild -jobs 4 \
  -project Dependencies/AltSign/Dependencies/corecrypto/corecrypto.xcodeproj \
  -target corecrypto_static -configuration Release -sdk macosx \
  ARCHS=arm64 ONLY_ACTIVE_ARCH=YES MACOSX_DEPLOYMENT_TARGET=12.0 \
  "${common[@]}" \
  'OTHER_CFLAGS=$(inherited) -Wno-error=implicit-int-conversion-on-negation' \
  "CONFIGURATION_BUILD_DIR=$task_build_root/corecrypto" \
  "OBJROOT=$task_build_root/corecrypto-obj" build \
  > "$task_build_root/corecrypto.log" 2>&1

xcodebuild -jobs 4 -workspace AltStore.xcworkspace -scheme AltStore \
  -configuration Release -sdk iphoneos -destination generic/platform=iOS \
  -derivedDataPath "$task_build_root/ios" \
  -clonedSourcePackagesDirPath "$task_build_root/ios-packages" \
  "${common[@]}" IPHONEOS_DEPLOYMENT_TARGET=15.0 \
  'FRAMEWORK_SEARCH_PATHS=$(inherited) $(BUILT_PRODUCTS_DIR)/KeychainAccess' build \
  > "$task_build_root/ios.log" 2>&1

xcodebuild -jobs 4 -workspace AltStore.xcworkspace -scheme AltServer \
  -configuration Release -destination platform=macOS,arch=arm64 \
  -derivedDataPath "$task_build_root/macos" \
  -clonedSourcePackagesDirPath "$task_build_root/macos-packages" \
  "${common[@]}" ARCHS=arm64 ONLY_ACTIVE_ARCH=YES MACOSX_DEPLOYMENT_TARGET=13.0 \
  "OTHER_LDFLAGS=\$(inherited) $task_build_root/corecrypto/libcorecrypto_static.a" build \
  > "$task_build_root/macos.log" 2>&1

printf 'Unsigned build products:\n%s\n%s\n' \
  "$task_build_root/ios/Build/Products/Release-iphoneos/AltStore.app" \
  "$task_build_root/macos/Build/Products/Release/AltServer.app"
