# ReviewBar

A minimal, native macOS menu bar app that shows the App Store review status of your apps at a glance.

Built with Swift 6 and SwiftUI. No Electron, no background helper daemons, and zero third-party dependencies.

## Features

- **Menu bar status at a glance** — displays an SF Symbol and compact status text (e.g. `1 in review`, `Waiting`, `1 rejected`), or stays quiet with just an icon when everything is live.
- **Smart version selection & sorting** — surfaces any in-flight version first (`Rejected` → `In Review` → `Waiting` → `Ready` → `Draft` → `Live`), with relative `"since X"` timestamps.
- **Notch status island** — when an app changes state, a pure-black hardware island with concave top fillets drops from the top screen edge without stealing focus, showing an animated neon status ring, app icon, and a direct button to open App Store Connect.
- **Neon status rings & hero card** — every app displays a pipeline progress ring around its icon (`Draft 15%` → `Waiting 35%` → `In Review 70%` → `Ready 90%` → `Live 100%`, or full red for `Rejected`), with a hero card highlighting the most recently changed app.
- **Native macOS notifications** — polls every 10 minutes (configurable to 5, 10, or 30 minutes) and on wake, notifying you via `UNUserNotificationCenter` and/or the notch island when an app changes state.
- **Four appearance modes** — Automatic (follows macOS light/dark), Light (`#F5F5F7`), Dark (pure black `#000000`), and Glass (smoked black translucent material that respects *Reduce transparency*).
- **App icons** — automatically fetches icons for live apps via the iTunes Lookup API, with a colored initial badge for unreleased apps.
- **Demo mode** — launch with `-demo YES` for offline screenshots and UI previews with sample apps.

## Screenshots

<!-- Replace placeholders with captured screenshots from Demo Mode (`-demo YES -snapshot <dir>`) -->

| Island | Dark | Glass | Light |
| :---: | :---: | :---: | :---: |
| *Screenshot placeholder (`island.png`)* | *Screenshot placeholder (`popover-dark-dark.png`)* | *Screenshot placeholder (`popover-glass-dark.png`)* | *Screenshot placeholder (`popover-light-light.png`)* |

To preview the UI locally without connecting an App Store Connect account:

```bash
open -a /path/to/ReviewBar.app --args -demo YES
```

To preview the live notch island for 10 seconds with demo data, or export PNG snapshots:

```bash
open -a /path/to/ReviewBar.app --args -demo YES -island
/path/to/ReviewBar.app/Contents/MacOS/ReviewBar -demo YES -snapshot /tmp/rb-snap
```

## Install (Build from Source)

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

## Privacy

- **Keychain only** — your Issuer ID, Key ID, and `.p8` private key are stored exclusively in your local macOS Keychain (`kSecAttrAccessibleWhenUnlockedThisDeviceOnly`). ReviewBar never writes credentials to `UserDefaults`, plain-text files, or logs.
- **Direct connections only** — ReviewBar communicates only with:
  - `api.appstoreconnect.apple.com` (to read your apps and App Store version states using short-lived 20-minute ES256 JWTs signed locally with CryptoKit)
  - `itunes.apple.com` (to look up public app icons for live apps by bundle identifier)
- **No tracking** — zero analytics, zero telemetry, zero third-party SDKs. Only last-known app status labels (keyed by app ID, for change notifications) and UI preferences are stored in `UserDefaults`.

## License

MIT License. See [LICENSE](LICENSE) for details.
