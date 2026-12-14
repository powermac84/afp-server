# Mac App Store readiness · AFP Server 1.6.1

AFP Server 1.6.1 ships directly through GitHub. There has been no submission to Apple for review. This document covers the engineering work needed for a separate Store target.

## Current blockers

- Both Xcode configurations disable App Sandbox. `Source/Admin.m` and `Source/FolderServer.m` request administrator privileges and require a root helper for server operations.
- `Source/Packages.m` installs or upgrades Netatalk through Homebrew. The current workflow depends on external executables, shared configuration and system authentication policy.

These conflict with [App Review Guidelines 2.4.5 and 2.5.2](https://developer.apple.com/app-store/review/guidelines/#hardware-compatibility). Signing alone cannot resolve them. Keep actual file serving as the [standalone utility](https://developer.apple.com/app-store/review/guidelines/#minimum-functionality).

## Can the old Mac sign in?

The installed Netatalk 4.6.2 controller and AFP daemon omit `--single-user` from their help. The [development controller documentation](https://netatalk.io/docs/Dev-Docs-Netatalk-Controller-Daemon) describes a non-root mode requiring SRP-only authentication.

In an isolated simulation with stock Mac OS 9.2.2 and AppleShare 3.9.2, advertising only SRP produced a missing authentication module error. Advertising DHCAST128 and guest reached the login sheet. Guest mounted two sample volumes. The test double did not establish registered-user authentication or exercise a running Netatalk server. Prove authenticated access against the proposed server before committing to that design.

## Acceptance tests for the Store target

- [ ] On a clean Mac without Homebrew, launch a sandboxed, self-contained build as a standard user. Start and stop the bundled server with [incoming connections](https://developer.apple.com/documentation/bundleresources/entitlements/com.apple.security.network.server) enabled. Verify no privilege prompts, external downloads, system modifications or surviving workers after quit. Deliver code updates through the Store.
- [ ] Share two [user-selected folders](https://developer.apple.com/documentation/bundleresources/entitlements/com.apple.security.files.user-selected.read-write), including one in Downloads. Relaunch, revoke one grant and verify access stops for that folder alone. Confirm unrelated files remain inaccessible.
- [ ] On a real Mac OS 9 client, follow the guide, sign in as a registered user, mount both volumes, round-trip a file with its resource fork and Finder metadata, then reconnect. Verify denied access with guest disabled.

## Before submission

Check redistribution rights for the engine, dependencies and [artwork](https://developer.apple.com/app-store/review/guidelines/#intellectual-property). The public guide uses original illustrations. Keep private captures out of the archive. Check the exported bundle and screenshots for personal data. Prepare accurate feature descriptions, support and [privacy information](https://developer.apple.com/app-store/review/guidelines/#privacy), a policy link in the app and listing, and reproducible review instructions with safe sample data. Validate the signed archive. Verify the intended seller, distribution territories, pricing and release date in App Store Connect before publication.
