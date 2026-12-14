# AFP Server 1.6.1 — Back to Chooser

The server list in Mac OS 9 is empty. Where do you type the address? Open **Connection Guide…** on the modern Mac and follow along in Chooser. Step 3 shows exactly what to enter, using the network interface you selected.

[**Download AFP Server 1.6.1 for macOS**](https://github.com/powermac84/afp-server/releases/download/v1.6.1/AFP-Server-1.6.1-macOS.zip) · [SHA-256](https://github.com/powermac84/afp-server/releases/download/v1.6.1/SHA256SUMS.txt)

![AFP Server’s illustrated guide highlights the AppleShare connection controls](https://raw.githubusercontent.com/powermac84/afp-server/v1.6.1/assets/connection-guide.png)

## New since 1.4.1

- **An illustrated guide in English and German.** Six steps take you from the Apple menu to mounted disks. Jump to the dialog in front of you. The guide shows the selected IPv4 address, adds a nonstandard port when needed and lists your configured shares. Enter your password only on the old Mac.
- **Share a folder where it already lives.** In **Shares**, select a protected folder such as one in Downloads, choose **Grant Folder Access…** and select that folder in the macOS picker. The app saves the grant and the helper checks it at startup.
- **A new native macOS interface.** Overview puts the server state, network address, folders and permissions together. Use the sidebar or jump to **Overview** (⌘1), **Shares** (⌘2) and **Updates** (⌘7). Press **⌘R** to refresh.
- **Separate inspection and maintenance.** Click a share to inspect it. Choose **Set as Target** when you want account permissions and metadata tools to act on it. If a client disappears during a refresh, a new connection cannot inherit its selection by row number.
- **Clearer update status.** If the installed Netatalk version changes outside the app, **Check Now** refreshes the comparison before you can install another update.

## Before you connect

Unzip the download, move **AFP Server.app** to **Applications** and open it. The universal build targets macOS 13 or later on Apple silicon and Intel. It is Developer ID signed and has not been notarized by Apple. macOS may block it on first launch.

Netatalk is a separate installation. With Homebrew already installed, choose **Updates → Check Now** and follow the prompts. Daily checks run while the app is open. Package changes require your approval and leave the server stopped. Check your shares, then click **Start Server**. Use AFP only on a trusted local network.

**Keep the app running for protected folders.** Closing the window is fine. Quitting stops the server the app supervises. Disconnect clients before stopping, editing protected shares or replacing the app. Pre-login server startup cannot use the app’s folder grants.

[Setup and troubleshooting](https://github.com/powermac84/afp-server/blob/v1.6.1/README.md) · [Validation and limitations](https://github.com/powermac84/afp-server/blob/v1.6.1/VALIDATION.md) · [Security and data handling](https://github.com/powermac84/afp-server/blob/v1.6.1/SECURITY.md)

Independent project by Patrick Alan Banfield. File serving by [Netatalk](https://netatalk.io/).
