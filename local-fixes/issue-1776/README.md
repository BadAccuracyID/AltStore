# AltStore issue 1776: local installation

This branch applies [AltSign PR 50](https://github.com/rileytestut/AltSign/pull/50) and [PR 51](https://github.com/rileytestut/AltSign/pull/51) to AltStore Classic 2.2.1.
The base AltStore commit is `6538a9d6`; the base AltSign commit is `6dac221e6e2724dbe4bbf4214bf9062022714e22`.
The authentication changes remain in the AltSign submodule's working files. Copies of both upstream patches are in this directory.

The fix updates the GrandSlam User-Agent and retries HTTP 5xx responses over fresh ephemeral sessions.
It allows five attempts with delays of 1, 2, 4, and 8 seconds.
Response validation also covers trusted-device verification and reports useful errors when Apple returns HTML.

## Local build changes

Xcode 27 required an explicit KeychainAccess search path for the widget and an `await` for a Core Data call.
The iPhone build uses an iOS 15 minimum. The Mac build uses a macOS 13 minimum and the bundled static cryptography library.
The arm64 slice of libcurl was repacked to meet the new linker's archive alignment requirement; its object code was retained.
The build disables static analysis and extra library variants, and limits compilation to four jobs.

AltServer also accepts two local preferences: `LocalInstallIPAPath` and `LocalInstallDeviceUDID`.
It consumes these preferences once, then opens its standard credential dialog for that IPA and device.
This supports installation when menu bar controls are unavailable to automation.

## Outputs and verification

`dist/AltStore-2.2.1-1776-fixed.ipa` contains the patched iPhone app.
`dist/AltServer.app` contains the patched Mac app; `/Applications/AltServer.app` is the installed copy.
`dist/AltServer-before-1776.app` preserves the original Mac app.

The packaged Mac app retains the existing `AltServerAnisetteFix.dylib` and `AltServerAnisetteHelper` for macOS 27 compatibility.
The unsigned build script does not add those existing compatibility files or package the IPA.
Both products passed Release builds, and their packaged code signatures passed verification.
The IPA contains this iPhone's UDID and the existing AltServer ID.

AltServer logged successful installation on September 7, 2026, at 12:10:30 local time.
A USB query confirmed AltStore 2.2.1 (48) on the iPhone 13 Pro with the expected device and server settings.
iPhone Mirroring confirmed that AltStore opens. The user then confirmed that it works successfully on September 7, 2026.

Run `python3 local-fixes/issue-1776/test-auth.py` for eight synthetic authentication checks.
The tests exercise the patched source with a mock URLProtocol; they send no credentials or requests to Apple.
They cover successful responses, retries, the five-attempt limit, malformed responses, credential errors, and transport errors.
All eight checks passed.

Run `bash local-fixes/issue-1776/build-local.sh` to rebuild unsigned products from this patched checkout.
Build logs and products default to `/tmp/altstore-1776-rebuild`; set `ALTSTORE_BUILD_DIR` to use another location.
