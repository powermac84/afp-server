# Validation

Each section records checks on a specific build. Results on one Mac do not establish compatibility with every client or filesystem.

## GitHub release 1.6.1 — 14 December 2026

The public release draws six original Chooser illustrations. The Xcode target
excludes the folder used for private captures. The release archive contains
only the signed app, including its helper. A separate checksum accompanies it.

- The public source passed all 54 XCTest methods in both standard and sanitizer
  runs on Apple silicon with Xcode 27.2 and macOS 27.2.
- ZIP integrity, archive contents and the extracted Developer ID signatures
  passed verification. Both binaries contain arm64 and x86_64 code. Each
  executable passed all 23 core self-checks. The build is not notarized.
- The extracted app rendered eight sections plus all six illustrations in both
  languages, in a compact dark window and a regular light window. Tests cover
  navigation, selection, stale addresses, custom ports and state changes.
- The tests left the production server and accounts alone. A registered-user
  login from physical Mac OS 9 hardware with this binary, operation on Intel
  and earlier macOS versions, and Gatekeeper behavior on another machine
  remain unverified. Historical tests below identify the build used.

## Functional baseline

The functionality carried into the public release was validated in **AFP Server 1.4.0 on 30 October 2026**, using Apple Silicon, macOS 27.2, Xcode 27.2, and Apple's macOS 27.2 SDK. Netatalk 4.6.1 was installed through Homebrew.

Public-release verification is recorded separately below. These baseline results must not be read as a test of a later binary merely because it contains the same functionality.

| Check | Observed result |
| --- | --- |
| Native Xcode tests | 24 XCTest methods passed; zero failures. |
| AddressSanitizer + UndefinedBehaviorSanitizer | The same 24 methods passed; no reported sanitizer findings. |
| Test coverage by suite | 3 core/layout methods, 1 administrative safety method, 14 metadata/import methods, and 6 package methods. Several methods contain multiple checks. |
| Objective-C layout regression | The native object-header layout guard and repeated configuration initialization/release checks passed. The core self-check remains on the normal launch path. |
| AppleDouble/path parser | 17,604 assertions and 100,000 malformed-input fuzz cases passed with both sanitizers. |
| AppKit and LaunchServices | All eight pages were built, rendered, and visually reviewed. Table values, control targets, read-only discovery, and the embedded helper self-check passed. |
| Ordinary app launch | The app opened from Downloads without test arguments, completed launching, and displayed a normal window. |
| Local signatures and ZIP | Strict recursive code-signing verification passed for the app, its embedded helper, and the app extracted from the ZIP. The extracted app's core self-check also passed. |

The administrative test exercises twelve checks on disposable files, including stale-write rejection, symlink/hardlink refusal, password-channel permissions, and create-only PAM policy handling. Package tests include five disposable configuration backup/migration cases.

## Public release 1.4.1

The public source replaces personal account and network examples with generic examples and updates the app version to 1.4.1. The following checks were repeated on **2 November 2026** on the same Apple Silicon/macOS 27.2/Xcode 27.2 environment:

| Check | Observed result |
| --- | --- |
| Native Xcode tests | All 24 XCTest methods passed; zero failures. |
| AddressSanitizer + UndefinedBehaviorSanitizer | All 24 methods passed; zero failures and no reported sanitizer findings. |
| Release build | Xcode completed the Release build successfully. |
| Architectures | `lipo -archs` reported both `x86_64` and `arm64` for the app executable and its embedded helper. Only the Apple Silicon code was run locally. |

This record does not repeat the real AFP server or `nad` integration checks listed below; those belong to the 1.4.0 functional baseline. A successful source build and test suite alone do not establish download, ZIP extraction, signature verification, or launch on another Mac.

## Real Netatalk checks

**AFP handshake:** Homebrew's Netatalk test started a temporary server using its own configuration and an available TCP port. `asip-status` received the expected AFP reply. The test server was stopped afterward.

**Live release check:** The app's native update backend contacted the official Netatalk release endpoint, identified installed and stable versions as 4.6.1, and confirmed matching Homebrew source metadata. The existing PAM configuration matched the packaged policy. The installer backend's already-current path returned successfully without reinstalling or starting the server.

**Real metadata import:** An isolated SQLite-backed test share exercised actual `nad` destination recognition, copy, and move operations. After import:

- `nad` reported file type `TEXT`, creator `ttxt`, and an assigned CNID.
- A MacBinary export contained the expected 21-byte data fork.
- Its 8-byte resource fork matched the original bytes exactly.
- No AFP/CNID test process remained afterward. Existing shares were not used for these writes.

This test exposed and led to a fix for native FinderInfo/resource-fork loss when importing a source outside an AFP volume. The app now preserves missing native attributes on the staged copy before final verification and publication.

## Not established by these tests

- Classic Mac login, password authentication, Finder appearance, and a complete Classic-client file-transfer session.
- Intel execution or compatibility with older macOS releases. The deployment target alone is not evidence of runtime compatibility.
- Launch of the downloaded binary on a different Mac. The 1.4.1 release used ad-hoc signing and had no notarization ticket.
- A real future Netatalk version upgrade: the installed version was already current. Release/formula validation and backup/migration behavior were tested, but an actual version transition was not available.
- Live changes to existing accounts, ACLs, share data, startup registrations, or a production CNID database. Privileged PAM creation was tested on disposable files; the real machine already had a matching policy.
- Full resistance to a malicious local user changing pathnames while an external `nad` process operates.

Machine-specific logs, account details, addresses, and crash reports are intentionally excluded from this public test summary.


### Final 1.4.1 download artifact

On 2 November 2026, the public Release build also passed:

- Strict recursive code-signature verification of the app and embedded helper.
- The 23-check core self-test in both the main executable and embedded helper.
- LaunchServices launch, read-only local discovery and rendering of all eight AppKit pages. All eight rendered pages were visually inspected for clipping and overlaps. No server/account changes were made by this UI test; it does not establish an AFP listener.
- A binary/source check for the development machine's private home path, private network example and account placeholder; none were present in the publication set.
- ZIP integrity testing, extraction and strict recursive signature verification of the extracted app.

The release archive contains the app only. Debug-symbol bundles, private test reports, live screenshots, account details, configuration files and backups are excluded. Its SHA-256 is published alongside it. These checks do not establish Gatekeeper acceptance or runtime compatibility on another Mac.


## Local 1.5.0 update — 12 November 2026

- 41 XCTest methods passed normally and with AddressSanitizer/UndefinedBehaviorSanitizer. This includes folder/EA preservation, bookmark validation and four FIFO lifecycle regression cases.
- The universal app and embedded native helper were signed using an existing Developer ID Application identity with Hardened Runtime. Strict recursive signature validation passed. This local build is not notarized.
- The installed app rendered all eight pages and ran the embedded helper's self-test. Both main and helper passed their 23-check core self-tests. ZIP integrity, extraction and the extracted app's signature passed. Runtime testing used Apple Silicon and macOS 27.2.
- A user selected the existing Downloads share in the app. Its delegated helper probe adopted the actual local account, successfully enumerated the folder, read extended attributes, and created/EA-tested/removed a temporary file.
- Start from the app launched foreground Netatalk under the retained native helper. A real AFP status request returned a response advertising AFP2.2 and the expected authentication methods.
- Both configured share paths remain in their existing locations. The user confirmed both shares are visible on the real Mac OS 9 client and the Downloads share opens. Server-side process inspection also showed the authenticated AFP child working in the original Downloads share with its CNID database and client connection open. Server shutdown/quit behavior has automated FIFO coverage; a live client disconnect/quit cycle has not yet been exercised.

This is a local installed update, separate from the published 1.4.1 release. No test report, bookmark, live screenshot, configuration, certificate credential or local account detail belongs in the public release assets.

## Local 1.6.0 interface update — 14 December 2026

- All 50 XCTest methods passed in both standard and AddressSanitizer/UndefinedBehaviorSanitizer runs. The nine additions cover address filtering, ports, changed installations, table identity and matching the selected client endpoints before disconnect.
- The signed universal app and embedded helper passed strict verification and 23 self-checks each. The ZIP passed integrity, extraction and signature checks. The local Developer ID build uses Hardened Runtime and has no notarization ticket. Runtime testing used Apple Silicon on macOS 27.2.
- The installed application rendered all eight sections in light and dark appearances. The extracted copy passed a compact 814 × 524 window run. Tests exercise sidebar selection, menu shortcuts, reachable scrolling, layout and action wiring. Simulated snapshots cover disappearing clients, folder permissions, network selection, configuration locks and stale update data.
- The normal installed application opened on Overview. The selected share changed independently of the maintenance target. Updates showed the current installed version, the matching stable release and daily checks enabled.
- Configuration and preferences hashes were identical before and after the installation. The existing server was stopped and remained stopped. The previous Mac OS 9 check covered 1.5.0. No new client connection, server start, live disconnect or package installation was performed for 1.6.0. Window images and reports contain local data and stay outside this checkout.

## Local 1.6.1 connection guide — 14 December 2026

- All 54 XCTest methods passed in normal and sanitizer runs. Four new tests cover
  the default port, an explicit listen endpoint, invalid addresses and share names.
- The signed local build passed the installed dark, compact dark and extracted
  light checks. The eight existing sections and all six guide steps in each
  language rendered. Navigation, dismissal and address changes were exercised.
  The running app opened the guide from Overview. German was selected and the
  address on step 3 matched the selected local interface.
- The regular server stayed stopped. Configuration and folder preferences retained
  their original hashes. The local universal binary and helper passed signature
  checks and 23 self-checks each. The private zip was extracted and verified.
- An isolated Mac OS 9.2.2 guest with AppleShare 3.9.2 opened Chooser, reached
  the login dialog, selected two sample shares with Shift-click, mounted both
  and opened one in Finder. A loopback-only simulation supplied the sample volumes.
  No real account, production server, file transfer or physical client was tested.
  The SRP-only advertisement test is documented in STORE-READINESS.md.
- A second build from the staged source alone passed the compact six-step
  walkthrough in both languages without proprietary screen captures. The
  minimum width keeps both navigation menus readable.
