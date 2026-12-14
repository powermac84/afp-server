<p align="center">
  <img src="assets/afp-server-hero.png" alt="AFP Server — Classic Macs. Modern storage." width="100%">
</p>

# AFP Server

**Put a folder from your modern Mac on a Mac OS 9 desktop.** Leave the folder in Downloads, open Chooser on the old Mac and mount it like a disk. AFP Server shows you where to click and which address to type.

[**Download AFP Server 1.6.1 for macOS**](https://github.com/powermac84/afp-server/releases/download/v1.6.1/AFP-Server-1.6.1-macOS.zip) · [SHA-256](https://github.com/powermac84/afp-server/releases/download/v1.6.1/SHA256SUMS.txt) · [Release notes](RELEASE_NOTES.md) · [Test record](VALIDATION.md)

AFP Server is a native AppKit control panel. [Netatalk](https://netatalk.io/) shares your files using **AFP over TCP/IP**. The app can install and update Netatalk through an existing [Homebrew](https://brew.sh/) installation. The connection requires no AppleTalk network stack on the server.

The universal app targets **macOS 13 or later** on Apple silicon and Intel. It is signed with Developer ID and has not been notarized by Apple. macOS may block it on first launch. Runtime testing used Apple silicon on macOS 27.2.

## On the modern Mac

1. Unzip the download, move **AFP Server.app** to **Applications** and open it. Opening the app leaves the server in its current state.
2. If you need Netatalk, choose **Updates → Check Now → Install Netatalk…**. If prompted, use **Finish AFP Setup…** to configure authentication. macOS asks for administrator approval for privileged actions.
3. Check the path to Netatalk’s `afp.conf` in **Settings**. Use **Choose File…** if necessary. Under **Shares**, review existing shares or choose **Add Share…**. For a protected folder, select the share, click **Grant Folder Access…** and choose that exact folder in the macOS picker.
4. Check **Shares → Edit… → Allowed users** and the account’s file permissions. Use **Accounts** to review local accounts or create a sharing account. For an account without a login shell, review the corresponding option in **Settings**.
5. Click **Start Server**. In **Overview**, select the network interface the old Mac can reach if several are available. Open **Connection Guide…** for the illustrated walkthrough in English or German.

Use a trusted local network. Keep AFP off the public internet. The app adds no encryption to AFP traffic. See [Security and data handling](SECURITY.md) for authentication, permissions, backups and diagnostic privacy.

## On the Mac OS 9 computer

![The illustrated guide highlights AppleShare and Server IP Address in Chooser](assets/connection-guide.png)

The guide also opens from **Help → Connect from Mac OS 9…**. Jump straight to the dialog on your screen. The illustrations use example names. The instructions show your configured server and shares.

1. Click the desktop, then open the Apple menu and choose **Chooser**.
2. Click **AppleShare** on the left. Click **Server IP Address…** below the server list, even if the list is empty.
3. In **Enter the Server Address**, type the value in step 3 of the guide and click **Connect**. For example, an AFP URL of `afp://192.0.2.10:548` becomes `192.0.2.10`. The guide includes the port if it differs from 548.
4. Choose **Registered User**. Enter the sharing account’s short name and password on the old Mac and click **Connect**. The guide never asks for credentials.
5. Click the volume names and choose **OK**. Shift-click selects a contiguous range. The checkboxes on the right reconnect those volumes at startup.
6. Close Chooser and double-click a mounted disk on the desktop.

## Sharing a protected folder

**Keep AFP Server running while sharing folders in Downloads, Desktop, Documents or supported cloud locations.** You can close the window. Quitting the menu bar app stops the server it supervises. Save your work and disconnect clients first. An independent Netatalk service can keep running after you quit.

The app saves permission for the chosen folder in a macOS bookmark. Its helper checks access under the logged-in account at startup, including extended attributes. On writable shares it creates, tests and removes a temporary file. Pre-login boot startup cannot use these grants.

If a share is missing, check both columns in **Overview**. **App Permission** covers local folder access. **AFP Access** shows the configured share mode. **Saved, unchecked** means the helper still needs to check a saved grant. Even after a successful check, AFP account rules and filesystem permissions determine what the client can open. Reconnect in Chooser after making changes.

## Everyday controls

| Task | Where to go |
| --- | --- |
| Check the listener, folders or AFP URL | **Overview** (⌘1). Use **⌘R** to refresh. **Copy AFP Address** copies the full URL. |
| Inspect a folder | **Shares** (⌘2). Highlighting a row leaves the maintenance target unchanged. **Set as Target** selects the share for account permissions and Classic Metadata. |
| Check who is connected | **Connections** shows TCP endpoints and authenticated sessions when `afpstats` is available. The process UID and AFP username are separate. **Administrator Snapshot…** is a point-in-time report. |
| Restart the server | **Server → Restart Server…**. Disconnect clients first. |
| Check for Netatalk updates | **Updates** (⌘7). **Check Now** refreshes a stale result after an external package change. |
| Review startup choices | **Settings** (⌘,). App login, server boot and automatic metadata care are independent options. |
| Inspect logs and backups | **Activity → Logs & Backups**. Redact personal details before sharing reports. |

## What changes on your Mac

### Netatalk installation and updates

**Check daily while AFP Server is open** is on by default. It queries Netatalk’s public GitHub release endpoint roughly every 24 hours and stores the result locally. You can turn it off. A check never installs software.

When you choose **Install Netatalk…** or **Update Netatalk…**, AFP Server requires the server and catalog daemons to be stopped. It backs up existing configurations, refreshes Homebrew and compares the stable version, source URL and SHA-256 with the published upstream release. If Homebrew is behind or the metadata differs, the operation stops. Known installations outside Homebrew are left in place.

Homebrew runs as your normal user. The app checks the installed version and preserved configurations, then leaves the server stopped for review. A new default configuration can inherit settings from the previous one. Existing defaults and custom authentication policies are preserved.

### Configuration and accounts

Review the proposed configuration before applying it. The app backs up the old file, checks for concurrent edits and writes atomically. Stop a server using protected folders before editing. Other changes may require a restart that interrupts clients. If restart verification fails, the app attempts a rollback and reports the result.

App-created sharing accounts are hidden local accounts without administrator access or interactive login shells. Password resets and account removal are limited to accounts the app created. Passwords pass through a private pipe, outside command arguments and activity logs. Removing the app leaves Netatalk, accounts, shared files, configuration, logs and backups in place.

### Resource forks and Finder metadata

A Classic Mac file can carry a data fork, a resource fork and Finder Type and Creator codes. **Classic Metadata → Inspect** lets you check a share before changing it. Keep a recoverable backup and try maintenance on copies first.

- **Restore Missing…** backs up AppleDouble data, retains the sidecars and fills missing native attributes. It preserves conflicting metadata and pauses if clients are connected or their status is unknown. It cannot recreate lost resource-fork bytes.
- **Import…** requires Netatalk’s `nad` 4.6 or later. It stages a copy, verifies file data and native metadata, then uses `nad mv -n` to protect existing destinations. It rejects symlinks and nested mounts in the source and retains failed imports for inspection.
- **Catalog Database (CNID)** checks and repairs require an offline server. Repair also requires a recognized backup location.

## Build and verification

Open `AFP Server.xcodeproj` and choose **AFP Server → My Mac**. Xcode builds the app and its embedded helper. Building the project leaves Netatalk and startup services alone.

```sh
xcodebuild -project "AFP Server.xcodeproj" \
  -scheme "AFP Server" -destination 'platform=macOS' test
```

The **AFP Server - Sanitizers** scheme runs the suite with AddressSanitizer and UndefinedBehaviorSanitizer. The public 1.6.1 source passed 54 tests in both configurations. A physical Mac OS 9 client opened a protected share during 1.5 testing. The guide follows a Mac OS 9.2.2 session in an emulator with two simulated guest volumes. A physical client login with this release, Intel runtime and earlier macOS versions remain unverified. See [VALIDATION.md](VALIDATION.md) for test scope and limitations.

Built by Patrick Alan Banfield. This independent project uses Netatalk and Homebrew and has no affiliation with Apple or the Netatalk project.
