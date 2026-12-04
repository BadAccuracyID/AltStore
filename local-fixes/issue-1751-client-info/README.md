# AltServer compatibility repair, September 14, 2026

The official AltServer replacement removed the saved macOS 27 anisette helper.
Restoring our saved app resolved the missing `machineID` error from [AltStore issue 1751](https://github.com/altstoreio/AltStore/issues/1751).
The first installation attempt then exhausted its authentication retries with HTTP 503.

A credential-free probe reproduced the header behavior reported in [isideload PR 14](https://github.com/nab138/isideload/pull/14).
Apple returned HTML 503 when `X-MMe-Client-Info` contained the Xcode suffix.
Removing that suffix returned HTTP 200 with a structured protocol error because the probe supplied no anisette data.
This isolates the header behavior; it does not prove authentication by itself.

`AltServerClientInfoFix.m` removes the Xcode suffix from `ALTAnisetteData.deviceDescription` inside AltServer.
It leaves the model, OS description, and other anisette fields intact.
The normalized getter also feeds JSON and secure archives sent to AltStore.
The existing macOS 27 helper and the patched iPhone IPA remain in use.

Build and check the module against the saved AltSign framework:

```sh
bash local-fixes/issue-1751-client-info/build-and-check.sh
```

The checks cover header normalization, unrelated client descriptions, copying, JSON, and secure archive round trips.
They use fixture data and make no network requests.

The installed Mac app and `dist/AltServer.app` are version `1.7.2-local-20260914`.
Their `Info.plist` loads both `AltServerAnisetteFix.dylib` and `AltServerClientInfoFix.dylib` through `LSEnvironment`.
The iPhone installer remains `dist/AltStore-2.2.1-1776-fixed.ipa`.
Use that IPA when reinstalling this version; the standard download contains upstream code.

Backups remain in `dist/AltServer-official-before-reinstall-2026-09-14.app` and `dist/AltServer-before-client-info-2026-09-14.app`.
The latter preserves our previous Mac build before this header fix.
The user reported successful installation after the second attempt.
See `dist/reinstall-2026-09-14.json` for the final verification record.
