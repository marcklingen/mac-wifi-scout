import Foundation

enum SignalMath {
    /// Maps RSSI in dBm to a 0...100 quality percentage.
    /// −50 dBm is treated as excellent (100%) and −100 dBm as unusable (0%).
    static func percent(fromRSSI rssi: Int) -> Int {
        let clamped = min(max(rssi, -100), -50)
        return Int((Double(clamped + 100) / 50.0 * 100.0).rounded())
    }

    static func snr(rssi: Int, noise: Int) -> Int {
        rssi - noise
    }

    static func qualityLabel(percent: Int) -> String {
        switch percent {
        case 80...: return "Excellent"
        case 60..<80: return "Good"
        case 40..<60: return "Fair"
        case 20..<40: return "Weak"
        default: return "Poor"
        }
    }
}

enum ChannelMath {
    static func band(forChannel channel: Int, reported: WiFiBand = .unknown) -> WiFiBand {
        if reported != .unknown {
            return reported
        }
        return band(forChannel: channel, is6GHz: false)
    }

    static func band(forChannel channel: Int, is6GHz: Bool) -> WiFiBand {
        if is6GHz { return .ghz6 }
        if (1...14).contains(channel) { return .ghz24 }
        if (32...177).contains(channel) { return .ghz5 }
        if (1...233).contains(channel) { return .ghz6 }
        return .unknown
    }

    static func generation(phy: String, band: WiFiBand) -> WiFiGeneration {
        let value = phy.lowercased()
        if value.contains("be") || value.contains("802.11be") {
            return .wifi7
        }
        if value.contains("ax") || value.contains("802.11ax") {
            return band == .ghz6 ? .wifi6E : .wifi6
        }
        if value.contains("ac") || value.contains("802.11ac") {
            return .wifi5
        }
        if value.contains("n") && (value.contains("11n") || value.contains("802.11n") || value == "n") {
            return .wifi4
        }
        if value.contains("wifi 7") { return .wifi7 }
        if value.contains("wifi 6e") { return .wifi6E }
        if value.contains("wifi 6") { return .wifi6 }
        if value.contains("wifi 5") { return .wifi5 }
        if value.contains("wifi 4") { return .wifi4 }
        return .legacy
    }

    static func widthMHz(fromWidthCode code: Int) -> Int {
        switch code {
        case 1: return 20
        case 2: return 40
        case 3: return 80
        case 4: return 160
        case 5: return 320
        default: return 20
        }
    }

    static func centerFrequencyMHz(channel: Int, band: WiFiBand) -> Double {
        switch band {
        case .ghz24:
            if channel == 14 { return 2484 }
            return 2407 + Double(channel) * 5
        case .ghz5:
            return 5000 + Double(channel) * 5
        case .ghz6:
            return 5950 + Double(channel) * 5
        case .unknown:
            return Double(channel)
        }
    }

    static func occupiedChannelSpan(widthMHz: Int, band: WiFiBand) -> Double {
        let channels = Double(widthMHz) / 5.0
        if band == .ghz24 {
            return max(channels, 4)
        }
        return max(channels, 4)
    }

    static let channels24: [Int] = Array(1...13)
    static let channels5: [Int] = [36, 40, 44, 48, 52, 56, 60, 64, 100, 104, 108, 112, 116, 120, 124, 128, 132, 136, 140, 144, 149, 153, 157, 161, 165]
}
