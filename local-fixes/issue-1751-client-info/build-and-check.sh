#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
task_output="${ALTSTORE_CLIENT_INFO_BUILD_DIR:-/tmp/altstore-client-info-fix}"
mkdir -p "$task_output"
task_frameworks="$PWD/dist/AltServer.app/Contents/Frameworks"
task_headers="$PWD/Dependencies/AltSign/AltSign/Model/Apple API"
task_sources="$PWD/local-fixes/issue-1751-client-info"

common=(-fobjc-arc -arch arm64 -mmacosx-version-min=13.0 -Wall -Wextra -Werror
    -I "$task_headers" -F "$task_frameworks" -framework Foundation -framework AltSign-Dynamic)

xcrun clang "${common[@]}" -dynamiclib "$task_sources/AltServerClientInfoFix.m" \
    -Wl,-install_name,@rpath/AltServerClientInfoFix.dylib -Wl,-rpath,@loader_path \
    -o "$task_output/AltServerClientInfoFix.dylib"
xcrun clang "${common[@]}" "$task_sources/check-client-info.m" \
    -Wl,-rpath,"$task_frameworks" -o "$task_output/check-client-info"
DYLD_INSERT_LIBRARIES="$task_output/AltServerClientInfoFix.dylib" "$task_output/check-client-info"
