# ReviewBar

A minimal, native macOS menu bar app that shows the App Store review status of your apps at a glance.

Built with Swift 6 and SwiftUI. No Electron, no background helper daemons, and zero third-party dependencies.

**[⬇ Download ReviewBar for macOS](https://github.com/benjagc2002/reviewbar/releases/latest/download/ReviewBar.dmg)** — signed and notarized by Apple, macOS 14 Sonoma or later. Open the disk image and drag ReviewBar to Applications. Or with Homebrew: `brew tap benjagc2002/tap && brew trust benjagc2002/tap && brew install --cask reviewbar`.

<p align="center"><img src="docs/edge-demo.gif" width="480" alt="Pointing at the notch drops ReviewBar open"></p>

## Features

- **Menu bar status at a glance** — displays an SF Symbol and compact status text (e.g. `1 in review`, `Waiting`, `1 rejected`), or stays quiet with just an icon when everything is live.
- **Smart version selection & sorting** — surfaces any in-flight version first (`Rejected` → `In Review` → `Waiting` → `Ready` → `Draft` → `Live`), with relative `"since X"` timestamps.
- **Notch status island** — when an app changes state, a pure-black hardware island with concave top fillets drops from the top screen edge without stealing focus, showing an animated neon status ring, app icon, and a direct button to open App Store Connect.
- **Lives at the screen edge** — optionally hides in the notch, a corner or an edge and springs open on hover with every in-flight app on a road to the store; never takes focus, adapts to Macs with and without a notch, and warns you about Hot Corners or an auto-hiding Dock in the same spot.
- **Road to the store** — the popover opens on a track from *Submitted* to *On sale* with one dot per in-flight app, colored by state, plus a red card with **View reason** and **Open App Store Connect** when something is rejected.
- **Native macOS notifications** — polls every 10 minutes (configurable to 5, 10, or 30 minutes) and on wake, notifying you via `UNUserNotificationCenter` and/or the notch island when an app changes state.
- **Four appearance modes** — Automatic (follows macOS light/dark), Light (`#F5F5F7`), Dark (pure black `#000000`), and Glass (smoked black translucent material that respects *Reduce transparency*).
- **App icons** — automatically fetches icons for live apps via the iTunes Lookup API, with a colored initial badge for unreleased apps.
- **Demo mode** — launch with `-demo YES` for offline screenshots and UI previews with sample apps.

## Screenshots

### Lives at the screen edge

ReviewBar can also live hidden in the notch (the default), a screen corner or a screen edge, and drop open when you point at it: every in-flight app on a track from *Sent* to *On sale*. It never takes focus, steps aside for full-screen apps, and turns its collapsed hint red when an app is rejected. On Macs without a notch it draws a notch-shaped pill instead. Pick the spot, size and display in **Settings → Live at the edge**.

| Notch, open | Settings |
| :---: | :---: |
| <img src="docs/edge-notch.png" width="440" alt="ReviewBar open under the notch"> | <img src="docs/edge-settings.png" width="300" alt="Edge settings"> |

### Menu bar popover


| Island | Dark | Glass | Light |
| :---: | :---: | :---: | :---: |
| ![Island](docs/island.png) | ![Dark](docs/popover-dark-dark.png) | ![Glass](docs/popover-glass-dark.png) | ![Light](docs/popover-light-light.png) |

To preview the UI locally without connecting an App Store Connect account:

```bash
open -a /path/to/ReviewBar.app --args -demo YES
```

To preview the live notch island for 10 seconds with demo data, or export PNG snapshots:

```bash
open -a /path/to/ReviewBar.app --args -demo YES -island
/path/to/ReviewBar.app/Contents/MacOS/ReviewBar -demo YES -snapshot /tmp/rb-snap
```

## Build from Source

### Requirements

- macOS 14.0 (Sonoma) or later
- Xcode 16 or later
- [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`)

### Build & Run

```bash
git clone https://github.com/benjagc2002/reviewbar.git
cd reviewbar
xcodegen generate
xcodebuild -scheme ReviewBar -configuration Release -destination 'platform=macOS' build
```

Run the unit tests:

```bash
xcodegen generate
xcodebuild -scheme ReviewBar -destination 'platform=macOS' test
```

You can also open the generated `ReviewBar.xcodeproj` in Xcode and run the `ReviewBar` scheme directly.

## Creating an App Store Connect API Key

1. Sign in to [App Store Connect](https://appstoreconnect.apple.com) and go to **Users and Access → Integrations → App Store Connect API**.
2. Click **+** (Generate API Key) under **Team Keys**.
3. Give the key a name (for example, `ReviewBar`) and select the **App Manager** or **Developer** role (read access to apps and versions is sufficient).
4. Click **Generate**.
5. Copy the **Issuer ID** (shown at the top of the Integrations page) and the new **Key ID**, and download the `.p8` private key file (Apple only allows downloading it once).
6. Open ReviewBar from the menu bar → **Settings**, enter your Issuer ID and Key ID, choose the `.p8` file, click **Test Connection**, and click **Save**.

## Headless refresh

Refresh the status file without opening any UI (no window, notch island, edge panel or menu-bar item, and no notifications), e.g. from a script or another tool that reads it:

```bash
/path/to/ReviewBar.app/Contents/MacOS/ReviewBar -refreshStatus
```

It loads your App Store Connect key from the Keychain, fetches the current review states, writes `~/Library/Application Support/ReviewBar/status.json` (app names, versions and status labels only) and exits. Exit code `0` = refreshed, `1` = no credentials saved or the fetch failed (the previous file is left untouched).

## Privacy

- **Keychain only** — your Issuer ID, Key ID, and `.p8` private key are stored exclusively in your local macOS Keychain (`kSecAttrAccessibleWhenUnlockedThisDeviceOnly`). ReviewBar never writes credentials to `UserDefaults`, plain-text files, or logs.
- **Direct connections only** — ReviewBar communicates only with:
  - `api.appstoreconnect.apple.com` (to read your apps and App Store version states using short-lived 20-minute ES256 JWTs signed locally with CryptoKit)
  - `itunes.apple.com` (to look up public app icons for live apps by bundle identifier)
- **No tracking** — zero analytics, zero telemetry, zero third-party SDKs. Only last-known app status labels (keyed by app ID, for change notifications) and UI preferences are stored in `UserDefaults`.

## License

MIT License. See [LICENSE](LICENSE) for details.
