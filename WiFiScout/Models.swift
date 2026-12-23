import Foundation
import SwiftUI

enum WiFiBand: String, CaseIterable, Identifiable, Hashable, Codable {
    case ghz24 = "2.4 GHz"
    case ghz5 = "5 GHz"
    case ghz6 = "6 GHz"
    case unknown = "Unknown"

    var id: String { rawValue }

    var shortLabel: String { rawValue }
}

enum WiFiGeneration: String, CaseIterable, Identifiable, Hashable, Codable {
    case legacy = "Legacy"
    case wifi4 = "Wi-Fi 4"
    case wifi5 = "Wi-Fi 5"
    case wifi6 = "Wi-Fi 6"
    case wifi6E = "Wi-Fi 6E"
    case wifi7 = "Wi-Fi 7"

    var id: String { rawValue }
}

enum SecurityKind: String, Hashable, Codable {
    case open
    case wep
    case wpa
    case wpa2
    case wpa3
    case enterprise
    case owe
    case unknown

    var label: String {
        switch self {
        case .open: return "Open"
        case .wep: return "WEP"
        case .wpa: return "WPA"
        case .wpa2: return "WPA2"
        case .wpa3: return "WPA3"
        case .enterprise: return "Enterprise"
        case .owe: return "OWE"
        case .unknown: return "Unknown"
        }
    }

    var isOpen: Bool {
        self == .open || self == .owe
    }

    var symbolName: String {
        isOpen ? "lock.open" : "lock.fill"
    }
}

enum BandFilter: String, CaseIterable, Identifiable {
    case all = "All"
    case ghz24 = "2.4 GHz"
    case ghz5 = "5 GHz"
    case ghz6 = "6 GHz"
    case open = "Open"
    case secure = "Secure"

    var id: String { rawValue }
}

enum DetailTab: String, CaseIterable, Identifiable {
    case details = "Network Details"
    case signal = "Signal Strength"
    case spectrum = "Spectrum 2.4 / 5 GHz"

    var id: String { rawValue }
}

enum SpectrumBand: String, CaseIterable, Identifiable {
    case combined = "2.4 + 5 GHz"
    case ghz24 = "2.4 GHz"
    case ghz5 = "5 GHz"

    var id: String { rawValue }

    var drawableBands: [SpectrumBand] {
        switch self {
        case .combined: return [.ghz24, .ghz5]
        case .ghz24, .ghz5: return [self]
        }
    }
}

struct ConnectedLink: Equatable {
    var ssid: String
    var bssid: String?
    var security: SecurityKind
    var channel: Int
    var band: WiFiBand
    var widthMHz: Int
    var transmitRateMbps: Double
    var rssi: Int
    var noise: Int
}

struct SignalSample: Identifiable, Hashable {
    let id: UUID
    let timestamp: Date
    let rssi: Int
    let percent: Int

    init(timestamp: Date = Date(), rssi: Int, percent: Int) {
        self.id = UUID()
        self.timestamp = timestamp
        self.rssi = rssi
        self.percent = percent
    }
}

struct WiFiNetwork: Identifiable, Hashable {
    var id: String { bssid.isEmpty ? "\(ssid)-\(channel)-\(rssi)" : bssid }

    var ssid: String
    var bssid: String
    var rssi: Int
    var noise: Int
    var channel: Int
    var band: WiFiBand
    var widthMHz: Int
    var generation: WiFiGeneration
    var phyModeLabel: String
    var security: SecurityKind
    var vendor: String
    var isHidden: Bool
    var isConnected: Bool
    var colorIndex: Int

    var displayName: String {
        if isHidden || ssid.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return "Hidden Network"
        }
        return ssid
    }

    var snr: Int {
        SignalMath.snr(rssi: rssi, noise: noise)
    }

    var signalPercent: Int {
        SignalMath.percent(fromRSSI: rssi)
    }

    var vendorDisplay: String {
        vendor.isEmpty ? "—" : vendor
    }

    var bssidDisplay: String {
        bssid.isEmpty ? "—" : bssid.uppercased()
    }

    var widthBandLabel: String {
        "\(widthMHz) MHz · \(band.shortLabel)"
    }

    var accentColor: Color {
        NetworkPalette.color(at: colorIndex)
    }
}

enum NetworkPalette {
    static let colors: [Color] = [
        Color(red: 0.20, green: 0.48, blue: 0.96),
        Color(red: 0.96, green: 0.55, blue: 0.18),
        Color(red: 0.18, green: 0.72, blue: 0.45),
        Color(red: 0.86, green: 0.28, blue: 0.42),
        Color(red: 0.58, green: 0.36, blue: 0.90),
        Color(red: 0.12, green: 0.68, blue: 0.78),
        Color(red: 0.92, green: 0.72, blue: 0.16),
        Color(red: 0.40, green: 0.42, blue: 0.90),
        Color(red: 0.90, green: 0.38, blue: 0.62),
        Color(red: 0.32, green: 0.62, blue: 0.28),
        Color(red: 0.95, green: 0.42, blue: 0.28),
        Color(red: 0.22, green: 0.58, blue: 0.70)
    ]

    static func color(at index: Int) -> Color {
        colors[abs(index) % colors.count]
    }

    static func index(for key: String) -> Int {
        var hash = 5381
        for scalar in key.unicodeScalars {
            hash = ((hash << 5) &+ hash) &+ Int(scalar.value)
        }
        return abs(hash) % colors.count
    }
}
