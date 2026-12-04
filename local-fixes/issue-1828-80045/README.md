# AltStore issue 1828: error -80045, October 19, 2026

Since October 12, Apple rejects sign-ins that send Android anisette data with Mac client info (-80045).
Since October 14, Apple also returns an HTML 503 page to requests that declare an Android client.
Sign-in still works with Windows anisette data sent with that server's own client info and User-Agent.
See [AltStore issue 1828](https://github.com/altstoreio/AltStore/issues/1828).

Our September builds could not survive this change.
The saved AltServer 1.7.2 fetched Android anisette from `ani.sidestore.zip` and labelled it as a Mac.
Our AltSign patch also sent the Xcode User-Agent, which Apple now blocks.
Sparkle had already replaced the installed AltServer with the official 1.8.1 on September 20.
On macOS 27, 1.8.1 cannot sign in at all.

## Source

The build lives in the worktree `../AltStore-80045`, on branch `fix/80045-windows-anisette`.
The branch starts from [PR 1834](https://github.com/altstoreio/AltStore/pull/1834) (AltServer) and merges [PR 1835](https://github.com/altstoreio/AltStore/pull/1835) (iPhone app).
Both PRs branch from our 2.2.1 commit `6538a9d6`.
AltSign is at [AltSign PR 61](https://github.com/rileytestut/AltSign/pull/61), commit `832d9cec`.
The worktree is uncommitted; `local-changes.patch` holds the app source changes.

Local changes on top of the PRs:

| File | Change | Why |
|---|---|---|
| `AltStore/Operations/AuthenticationOperation.swift` | Sets `anisetteDataRefreshHandler` during sign-in | A tester's iPhone build got HTTP 503 without it |
| `AltServer/AppDelegate.swift` | Adds the `LocalInstallIPAPath` and `LocalInstallDeviceUDID` handoff | Same handoff as the 2.2.1 build |
| `Dependencies/AltSign/.../ALTAppleAPI+Authentication.swift` | Retries GrandSlam 5xx responses up to 5 times, with 1, 2, 4 and 8 s delays | Apple's edge returns intermittent 503 pages; PR 61 dropped the PR 50 retry |
| `AltStore.xcodeproj/project.pbxproj` | Removes unused `AltSign-Dynamic` dependencies from AltServer and AltJIT | Xcode 27 fails to link the dynamic product's `ldid` framework |
| `Dependencies/libcurl/libcurl.a` | Copies the repacked archive from the 2.2.1 build | Xcode 27 linker alignment requirement |

## Build

```sh
bash local-fixes/issue-1828-80045/build-local.sh
bash local-fixes/issue-1828-80045/package-ipa.sh dist/AltStore-2.3-80045-fixed.ipa
```

Set `ALTSTORE_BUILD_DIR` to choose the build folder, and `SKIP_MACOS=1` to build only the iPhone app.
`build-local.sh` forces macOS 13.0 and iOS 17.4 deployment targets, which Xcode 27 requires for the Pods.

`package-ipa.sh` ad-hoc signs the app and widget with their entitlements.
Do not skip it. AltServer copies the binary's entitlements when it re-signs the app.
An unsigned IPA loses the app group, and AltStore fails at launch with "The file “Apps” couldn’t be saved" (POSIX 22).

## Outputs

- `dist/AltServer.app` and `/Applications/AltServer.app`: version `1.8-local-20261019`, ad-hoc signed.
- `dist/AltStore-2.3-80045-fixed.ipa`: AltStore 2.3 (64), ad-hoc signed with entitlements.
- `dist/AltServer-official-1.8.1-before-80045.app`: the official build that was installed.
- `dist/AltServer-1.7.2-local-before-80045.app`: the September local build.

Sparkle auto-checks are off (`SUEnableAutomaticChecks = 0`), so Sparkle will not replace this build.
Turn them back on once AltStore ships an official macOS 27 fix.

AltServer fetches anisette from `ani.jkcoxson.com`; the `AnisetteServerURL` default overrides it.
The server receives provisioning data and an identifier, never the Apple ID or password.

## Status

1. First install: failed with HTTP 503 before the retry existed.
2. Second install, with retry: sign-in and install succeeded. AltStore then failed at launch because the IPA was unsigned.
3. Third install, signed IPA: all five attempts got HTTP 503 at 18:55.
   A credential-free probe at 18:56 also got 503, so Apple was throttling this network after repeated attempts.

4. Fourth install, at 19:04 after the throttling cleared: AltStore 2.3 installed and launched.
5. The unsigned third install had wiped AltStore's app group: sources, app records and AltStore backups were gone.
   Instagram (`com.fouadraheb.regram`) stayed installed, but AltServer had removed its profile to free an app slot.
6. The user re-added `https://altstore.fouadraheb.com` and installed Regram (Duplicate) over the existing app.
   The first attempt timed out; the retry worked. This was the first successful sign-in from the iPhone side.

Credential-free probes send a fake account and no anisette data.
An accepted request returns HTTP 200 with `-80009 MID is invalid`; a throttled one returns the HTML 503 page.
