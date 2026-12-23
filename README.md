# WiFi Scout

A native macOS SwiftUI app for exploring nearby Wi-Fi networks with CoreWLAN.

## Features

- Live nearby-network scanning with Start / Stop controls
- Location Services prompt so SSIDs and BSSIDs can be read on modern macOS
- Sidebar filters for network name, Wi-Fi generation, and channel
- Sortable network table with vendor lookup, signal, and channel details
- Network inspector, live signal chart, and 2.4 / 5 GHz spectrum view
- Demo Mode with sample networks when Wi-Fi hardware is unavailable

## Requirements

- macOS 15.0 or later
- Xcode 16 or later
- Location Services permission for live SSID / BSSID details

## Build

```bash
xcodebuild -project WiFiScout.xcodeproj -scheme WiFiScout -configuration Debug build
xcodebuild -project WiFiScout.xcodeproj -scheme WiFiScout -configuration Debug test
```

Open `WiFiScout.xcodeproj` in Xcode to run the app. Use **Scan → Demo Mode** (`⇧⌘D`) to preview the interface with sample data.

Release builds in this repository are ad-hoc signed (`Sign to Run Locally`) with Hardened Runtime off so the app can be launched locally. On first launch, macOS may ask you to confirm opening an app from an unidentified developer; right-click the app and choose Open if needed.

## Privacy

On macOS Sonoma and later, CoreWLAN redacts SSID and BSSID unless the app is allowed to use Location Services. WiFi Scout asks for that permission and can open System Settings if access was previously denied.
