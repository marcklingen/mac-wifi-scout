# WiFi Scout

WiFi Scout is a native macOS SwiftUI app for exploring nearby Wi-Fi networks with CoreWLAN. It scans in the background, shows live signal and channel details, and includes a Demo Mode for machines without Wi-Fi hardware.

## Features

- Live nearby-network scanning with Start / Stop controls
- Location Services prompt so SSIDs and BSSIDs can be read on modern macOS
- Sidebar filters for network name, Wi-Fi generation, and channel
- Sortable network table with vendor lookup, signal, and channel details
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

## First launch

On macOS Sonoma 14 and later, CoreWLAN redacts SSID and BSSID unless the app is allowed to use Location Services. WiFi Scout asks for that permission and can open System Settings if access was previously denied.

Release builds in this repository are ad-hoc signed (`Sign to Run Locally`) with Hardened Runtime off. On first launch, Gatekeeper may ask you to confirm opening an app from an unidentified developer; right-click **WiFi Scout.app** and choose **Open** if needed.
