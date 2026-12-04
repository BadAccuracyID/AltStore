# AltStore issue 1842: HTTP 503 on the iPhone, October 26, 2026

AltServer 1.8.2 signs in from the Mac, but AltStore on the iPhone gets HTTP 503 from Apple.
Upstream's error message blames rate limiting. Here the cause was a User-Agent mismatch.
See [AltStore issue 1842](https://github.com/altstoreio/AltStore/issues/1842).

## Cause

Between October 19 and 26, both anisette servers in AltStore's list switched from a Windows identity to a Mac one.
`ani.jkcoxson.com` and `ani2.stikstore.app` now report:

- client info `<MacBookPro13,3> <Mac OS X;10.12.6;16G29> <com.apple.AuthKit/1 (com.apple.akd/1.0)>`
- User-Agent `akd/1.0 CFNetwork/811.5.4 Darwin/16.7.0`

Apple's GrandSlam edge answers with an HTML 503 page when the User-Agent doesn't match the client info.
AltServer sets `ALTAppleAPI.authenticationUserAgent` from the server, so the Mac works.
AltStore on the iPhone never sets it, so AltSign falls back to `akd/1.0 CFNetwork/808.1.4`.
That User-Agent only matched the old Windows identity.
This holds for both the AltServer route and the Remote AltServer route.

Credential-free probes (fake account, no anisette data), October 26 at about 14:20:

| Client info | User-Agent | Result |
|---|---|---|
| Mac OS X 10.12.6 | `CFNetwork/811.5.4 Darwin/16.7.0` | HTTP 200, `-80009 MID is invalid` (accepted) |
| Mac OS X 10.12.6 | `CFNetwork/808.1.4` | HTTP 503 HTML page |

AltServer's log showed a successful Mac sign-in and AltStore 2.3.1 install at 10:43.
It then showed about 25 anisette requests from the iPhone until 14:04, and no 503 on the Mac side.

## Source

Worktree `../AltStore-classic`, branch `fix/phone-anisette-user-agent`, from upstream `classic` at `bbc10d69` (AltServer 1.8.2, AltStore 2.3.1).
Upstream `classic` already includes PR 1834 and AltSign PR 61, so the October 19 worktree `../AltStore-80045` is superseded.
The worktree is uncommitted; `phone-user-agent.patch` and `altsign-retry.patch` hold the changes.

| File | Change | Why |
|---|---|---|
| `AltStore/Operations/FetchAnisetteDataOperation.swift` | Sets `ALTAppleAPI.shared.authenticationUserAgent` after every anisette fetch | Fixes the 503 |
| | Remote route: uses the server's `user_agent` | |
| | AltServer route: takes the `user_agent` of the listed anisette server whose `client_info` matches AltServer's | AltServer's response carries no User-Agent |
| `AltStore/Operations/AuthenticationOperation.swift` | Sets `anisetteDataRefreshHandler` during sign-in | AltServer does the same; it was also in our October 19 build |
| `Dependencies/AltSign/.../ALTAppleAPI+Authentication.swift` | Retries GrandSlam 5xx responses up to 5 times | Carried over from October 19 |

AltServer stays on the official, notarized 1.8.2. Only the iPhone app is rebuilt.

## Build

```sh
SKIP_MACOS=1 ALTSTORE_SRC=../AltStore-classic ALTSTORE_BUILD_DIR=<dir> \
  bash local-fixes/issue-1828-80045/build-local.sh
ALTSTORE_SRC=../AltStore-classic ALTSTORE_BUILD_DIR=<dir> \
  bash local-fixes/issue-1828-80045/package-ipa.sh dist/AltStore-2.3.1-ua-fixed.ipa
```

Always package with `package-ipa.sh`. An unsigned IPA loses AltStore's app group, and iOS wipes AltStore's data.

## Install

The official AltServer has no local-IPA handoff, so install through its menu:

1. Hold Option and click the AltServer menu bar icon.
2. Choose **Sideload .ipa…**, pick `dist/AltStore-2.3.1-ua-fixed.ipa`, then the iPhone.
3. Sign in on the Mac.

AltServer handles the IPA as AltStore, because the bundle ID matches.
On a free account, it removes the other apps' profiles, so refresh them in AltStore afterwards.

## Status

1. October 26, 10:40: the user updated to the official AltServer 1.8.2 and reinstalled AltStore 2.3.1. AltStore then got HTTP 503 on the iPhone.
2. 14:20: probes confirmed the User-Agent mismatch, and showed this network was not throttled.
3. 14:22: built and packaged `dist/AltStore-2.3.1-ua-fixed.ipa`, AltStore 2.3.1 (69).
   The first build failed to link until the realigned `libcurl.a` was copied in. The iPhone app needs it too.
4. Sparkle auto-checks are back on, since the Mac now runs the official AltServer.
