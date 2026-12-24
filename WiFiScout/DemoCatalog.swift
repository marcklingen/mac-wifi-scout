import Foundation

enum DemoCatalog {
    static let connected = ConnectedLink(
        ssid: "Office-Staff",
        bssid: "00:0B:86:7A:31:20",
        security: .wpa3,
        channel: 36,
        band: .ghz5,
        widthMHz: 80,
        transmitRateMbps: 1201,
        rssi: -51,
        noise: -94
    )

    static func networks(tick: Int = 0) -> [WiFiNetwork] {
        let scannedBSSIDs = records.map(\.bssid)
        return records.enumerated().map { index, record in
            let jitter = jitterValue(tick: tick, index: index)
            let rssi = min(-30, max(-95, record.rssi + jitter))
            return WiFiNetwork(
                ssid: record.ssid,
                bssid: record.bssid,
                rssi: rssi,
                noise: record.noise,
                channel: record.channel,
                band: record.band,
                widthMHz: record.widthMHz,
                generation: record.generation,
                phyModeLabel: record.phy,
                security: record.security,
                vendor: OUILookup.vendorDisplay(for: record.bssid, among: scannedBSSIDs),
                isHidden: record.ssid.isEmpty,
                isConnected: record.bssid == connected.bssid,
                colorIndex: NetworkPalette.index(for: record.bssid)
            )
        }
        .sorted { $0.rssi > $1.rssi }
    }

    static func seededHistory(for networks: [WiFiNetwork], samples: Int = 18) -> [String: [SignalSample]] {
        var history: [String: [SignalSample]] = [:]
        let now = Date()
        for (index, network) in networks.enumerated() {
            var series: [SignalSample] = []
            for step in 0..<samples {
                let age = TimeInterval((samples - 1 - step) * 4)
                let wobble = jitterValue(tick: step, index: index)
                let rssi = min(-30, max(-95, network.rssi + wobble - 1))
                series.append(
                    SignalSample(
                        timestamp: now.addingTimeInterval(-age),
                        rssi: rssi,
                        percent: SignalMath.percent(fromRSSI: rssi)
                    )
                )
            }
            history[network.id] = series
        }
        return history
    }

    private static func jitterValue(tick: Int, index: Int) -> Int {
        let wave = sin(Double(tick) * 0.55 + Double(index) * 0.7)
        return Int((wave * 3.0).rounded())
    }

    private struct Record {
        let ssid: String
        let bssid: String
        let rssi: Int
        let noise: Int
        let channel: Int
        let band: WiFiBand
        let widthMHz: Int
        let generation: WiFiGeneration
        let phy: String
        let security: SecurityKind
    }

    private static let records: [Record] = [
        Record(ssid: "Office-Staff", bssid: "00:0B:86:7A:31:10", rssi: -52, noise: -94, channel: 1, band: .ghz24, widthMHz: 20, generation: .wifi6, phy: "802.11ax", security: .wpa3),
        Record(ssid: "Office-Guest", bssid: "00:0B:86:7A:31:11", rssi: -52, noise: -94, channel: 1, band: .ghz24, widthMHz: 20, generation: .wifi6, phy: "802.11ax", security: .wpa2),
        Record(ssid: "Office-Devices", bssid: "00:0B:86:7A:31:12", rssi: -52, noise: -93, channel: 1, band: .ghz24, widthMHz: 20, generation: .wifi6, phy: "802.11ax", security: .wpa2),
        Record(ssid: "Office-Staff", bssid: "00:0B:86:7A:31:20", rssi: -51, noise: -94, channel: 36, band: .ghz5, widthMHz: 80, generation: .wifi6, phy: "802.11ax", security: .wpa3),
        Record(ssid: "Office-Guest", bssid: "00:0B:86:7A:31:21", rssi: -53, noise: -94, channel: 36, band: .ghz5, widthMHz: 80, generation: .wifi6, phy: "802.11ax", security: .wpa2),
        Record(ssid: "Office-Staff", bssid: "00:0B:86:7A:31:30", rssi: -58, noise: -95, channel: 37, band: .ghz6, widthMHz: 160, generation: .wifi6E, phy: "802.11ax", security: .wpa3),
        Record(ssid: "Suite 210", bssid: "E0:55:3D:4A:B7:10", rssi: -62, noise: -92, channel: 11, band: .ghz24, widthMHz: 20, generation: .wifi6, phy: "802.11ax", security: .wpa2),
        Record(ssid: "Suite 210", bssid: "E0:55:3D:4A:B7:20", rssi: -66, noise: -93, channel: 52, band: .ghz5, widthMHz: 80, generation: .wifi6, phy: "802.11ax", security: .wpa2),
        Record(ssid: "Unit 9", bssid: "A0:40:A0:5E:21:07", rssi: -70, noise: -91, channel: 1, band: .ghz24, widthMHz: 20, generation: .wifi5, phy: "802.11ac", security: .wpa2),
        Record(ssid: "Unit 9", bssid: "A0:40:A0:5E:21:08", rssi: -78, noise: -92, channel: 116, band: .ghz5, widthMHz: 80, generation: .wifi5, phy: "802.11ac", security: .wpa2),
        Record(ssid: "Unit 12", bssid: "F8:BB:BF:62:7D:40", rssi: -64, noise: -93, channel: 6, band: .ghz24, widthMHz: 20, generation: .wifi6, phy: "802.11ax", security: .wpa2),
        Record(ssid: "Unit 12", bssid: "F8:BB:BF:62:7D:41", rssi: -72, noise: -94, channel: 44, band: .ghz5, widthMHz: 80, generation: .wifi6, phy: "802.11ax", security: .wpa2),
        Record(ssid: "Office-Staff", bssid: "00:0B:86:7A:52:10", rssi: -60, noise: -94, channel: 6, band: .ghz24, widthMHz: 20, generation: .wifi6, phy: "802.11ax", security: .wpa3),
        Record(ssid: "Office-Guest", bssid: "00:0B:86:7A:52:11", rssi: -61, noise: -94, channel: 6, band: .ghz24, widthMHz: 20, generation: .wifi6, phy: "802.11ax", security: .wpa2),
        Record(ssid: "Building-Lobby", bssid: "18:E8:29:11:20:01", rssi: -68, noise: -92, channel: 3, band: .ghz24, widthMHz: 20, generation: .wifi6, phy: "802.11ax", security: .wpa2),
        Record(ssid: "Corner Cafe", bssid: "50:C7:BF:22:18:90", rssi: -74, noise: -90, channel: 9, band: .ghz24, widthMHz: 20, generation: .wifi5, phy: "802.11ac", security: .open),
        Record(ssid: "DIRECT-4F-Printer", bssid: "04:D4:C4:90:11:2A", rssi: -71, noise: -91, channel: 6, band: .ghz24, widthMHz: 20, generation: .wifi4, phy: "802.11n", security: .wpa2),
        Record(ssid: "Loft 6E", bssid: "F4:F5:D8:33:09:44", rssi: -63, noise: -95, channel: 53, band: .ghz6, widthMHz: 160, generation: .wifi6E, phy: "802.11ax", security: .wpa3),
        Record(ssid: "Studio 4B", bssid: "3C:A6:2F:18:77:01", rssi: -69, noise: -92, channel: 60, band: .ghz5, widthMHz: 80, generation: .wifi6, phy: "802.11ax", security: .wpa2),
        Record(ssid: "Suite 300", bssid: "00:11:32:44:90:12", rssi: -73, noise: -91, channel: 149, band: .ghz5, widthMHz: 40, generation: .wifi5, phy: "802.11ac", security: .wpa2),
        Record(ssid: "Unit 3", bssid: "20:AA:4B:70:12:08", rssi: -80, noise: -90, channel: 11, band: .ghz24, widthMHz: 20, generation: .wifi4, phy: "802.11n", security: .wpa2),
        Record(ssid: "Harbor-Guest", bssid: "50:C7:BF:88:13:01", rssi: -57, noise: -92, channel: 13, band: .ghz24, widthMHz: 20, generation: .wifi6, phy: "802.11ax", security: .wpa2),
        Record(ssid: "Harbor-Staff", bssid: "50:C7:BF:88:13:02", rssi: -55, noise: -93, channel: 13, band: .ghz24, widthMHz: 20, generation: .wifi6, phy: "802.11ax", security: .wpa3),
        Record(ssid: "Cafe-Backhaul", bssid: "14:CC:20:44:06:18", rssi: -66, noise: -91, channel: 6, band: .ghz24, widthMHz: 40, generation: .wifi5, phy: "802.11ac", security: .wpa2),
        Record(ssid: "", bssid: "00:0B:86:7A:31:13", rssi: -69, noise: -93, channel: 1, band: .ghz24, widthMHz: 20, generation: .wifi6, phy: "802.11ax", security: .wpa2),
        Record(ssid: "Unit 7", bssid: "FC:EC:DA:19:40:22", rssi: -67, noise: -93, channel: 100, band: .ghz5, widthMHz: 80, generation: .wifi6, phy: "802.11ax", security: .wpa3),
        Record(ssid: "Unit 14", bssid: "78:8A:20:55:01:19", rssi: -76, noise: -92, channel: 157, band: .ghz5, widthMHz: 80, generation: .wifi6, phy: "802.11ax", security: .wpa2),
        Record(ssid: "Unit 21", bssid: "A4:83:E7:90:22:10", rssi: -58, noise: -94, channel: 5, band: .ghz6, widthMHz: 320, generation: .wifi7, phy: "802.11be", security: .wpa3),
        Record(ssid: "", bssid: "00:0B:86:7A:52:23", rssi: -65, noise: -93, channel: 36, band: .ghz5, widthMHz: 80, generation: .wifi6, phy: "802.11ax", security: .wpa2)
    ]
}
