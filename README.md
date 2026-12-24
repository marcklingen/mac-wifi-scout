> [!NOTE]
> Built for my own use after I couldn't find the Wi-Fi scanner I used to rely on, and as an experiment in building a utility app like this with AI. Better alternatives probably exist, and I don't plan to actively maintain this.

# WiFi Scout

WiFi Scout is a native macOS SwiftUI app for exploring nearby Wi-Fi networks with CoreWLAN. It scans in the background, shows live signal and channel details, and includes a Demo Mode for machines without Wi-Fi hardware.

![WiFi Scout in Light Mode](docs/screenshots/wifi-scout-light.png)

## How to Install

Official releases are published at [https://github.com/marcklingen/mac-wifi-scout/releases/latest](https://github.com/marcklingen/mac-wifi-scout/releases/latest).

1. Download `WiFi-Scout.dmg` from the [latest release](https://github.com/marcklingen/mac-wifi-scout/releases/latest).
2. Open the DMG and drag **WiFi Scout** to **Applications**.
3. Launch **WiFi Scout** from Applications. Releases are signed with an Apple Developer ID certificate and notarized by Apple for macOS 15+.

## Features

- Live nearby-network scanning with Start / Stop controls
- Location Services prompt so SSIDs and BSSIDs can be read on modern macOS
- Sidebar filters for network name, Wi-Fi generation, and channel
- Sortable network table with IEEE vendor lookup, signal, and channel details
- Network inspector and live signal-strength chart
- Spectrum view with outline curves, hover tooltips, click-to-select, and always-visible labels
- Combined **2.4 + 5 GHz** spectrum, plus dedicated 2.4 GHz and 5 GHz views
- Demo Mode with sample networks when Wi-Fi hardware is unavailable

## Screenshots

### Light Mode

![WiFi Scout in Light Mode](docs/screenshots/wifi-scout-light.png)

### Dark Mode

![WiFi Scout in Dark Mode](docs/screenshots/wifi-scout-dark.png)

## Requirements

- macOS 15.0 or later
- Xcode 16 or later
- Location Services permission for live SSID / BSSID details

## Build and run

Open the project in Xcode:

```bash
open WiFiScout.xcodeproj
```

Or build and test from the command line:

```bash
xcodebuild -project WiFiScout.xcodeproj -scheme WiFiScout -configuration Debug build
xcodebuild -project WiFiScout.xcodeproj -scheme WiFiScout -configuration Debug test
xcodebuild -project WiFiScout.xcodeproj -scheme WiFiScout -configuration Release build
```

Use **Scan → Demo Mode** (`⇧⌘D`) to preview the interface with sample data.

## Vendor lookup

Vendor names come from a bundled snapshot of the IEEE Registration Authority MAC address registries:

- MA-L (24-bit): [https://standards-oui.ieee.org/oui/oui.csv](https://standards-oui.ieee.org/oui/oui.csv)
- MA-M (28-bit): [https://standards-oui.ieee.org/oui28/mam.csv](https://standards-oui.ieee.org/oui28/mam.csv)
- MA-S (36-bit): [https://standards-oui.ieee.org/oui36/oui36.csv](https://standards-oui.ieee.org/oui36/oui36.csv)

Lookups use the longest matching prefix first. The snapshot date and IEEE `Last-Modified` values are recorded in `WiFiScout/ieee-oui-SOURCE.txt`. Common AP vendors are shown with short display names such as `Apple` or `AVM FRITZ!Box`.

Locally administered BSSIDs (bit 1 of the first octet set) are also looked up after clearing that bit. When the matching globally administered BSSID, or another BSSID with the same IEEE prefix, is present in the same scan, that sibling is used to confirm the derived vendor.

To refresh the bundled registry:

```bash
python3 scripts/update_oui_registry.py
```

Then rebuild the app.

To produce a local Release `.app`, ZIP, and DMG:

```bash
./scripts/build_release.sh
```

## First launch

On macOS Sonoma 14 and later, CoreWLAN redacts SSID and BSSID unless the app is allowed to use Location Services. WiFi Scout asks for that permission and can open System Settings if access was previously denied.

Official GitHub releases are Developer ID signed, built with Hardened Runtime, and Apple notarized. Building locally from source still works ad-hoc (`Sign to Run Locally`) without an Apple Developer account. On first launch of a local ad-hoc build, Gatekeeper may ask you to confirm opening an app from an unidentified developer; right-click **WiFi Scout.app** and choose **Open** if needed.

## License

WiFi Scout is available under the [MIT License](LICENSE).
