import Foundation

enum OUILookup {
    /// Lightweight built-in OUI table for common consumer and enterprise AP vendors.
    static let table: [String: String] = {
        var map: [String: String] = [:]
        func add(_ vendor: String, _ prefixes: [String]) {
            for prefix in prefixes {
                map[normalize(prefix)] = vendor
            }
        }

        add("Apple", [
            "00:17:F2", "00:1B:63", "00:1E:C2", "00:1F:F3", "00:23:12", "00:25:00",
            "00:26:BB", "04:0C:CE", "04:15:52", "04:D3:CF", "0C:74:C2", "10:93:E9",
            "18:AF:61", "28:CF:E9", "3C:22:FB", "40:A6:D9", "60:F8:1D", "7C:D1:C3",
            "A4:83:E7", "AC:BC:32", "F0:18:98", "F4:5C:89"
        ])
        add("Ubiquiti", [
            "00:15:6D", "00:27:22", "04:18:D6", "18:E8:29", "24:5A:4C", "44:D9:E7",
            "68:D7:9A", "74:83:C2", "78:8A:20", "80:2A:A8", "B4:FB:E4", "DC:9F:DB",
            "F0:9F:C2", "FC:EC:DA"
        ])
        add("Cisco Meraki", [
            "00:18:0A", "0C:8D:DB", "34:56:FE", "88:15:44", "AC:17:C8", "E0:55:3D",
            "E0:CB:BC"
        ])
        add("Cisco", [
            "00:1A:A1", "00:1B:D4", "00:1C:0E", "00:40:96", "18:9C:5D", "58:97:BD"
        ])
        add("HPE Aruba Networking", [
            "00:0B:86", "00:1A:1E", "04:BD:88", "18:64:72", "20:4C:03", "24:DE:C6",
            "40:E3:D6", "6C:F3:7F", "94:B4:0F", "9C:1C:12", "D8:C7:C8"
        ])
        add("Netgear", [
            "00:09:5B", "00:0F:B5", "00:14:6C", "00:1B:2F", "00:1E:2A", "00:1F:33",
            "20:4E:7F", "28:C6:8E", "A0:04:60", "A0:40:A0", "9C:3D:CF", "C4:04:15"
        ])
        add("eero", [
            "50:DC:E7", "68:A4:0E", "8C:85:80", "F8:BB:BF"
        ])
        add("TP-Link", [
            "14:CC:20", "50:C7:BF", "60:A4:B7", "98:DA:C4", "C0:06:C3", "F4:F2:6D",
            "F8:1A:67"
        ])
        add("ASUS", [
            "00:1D:60", "04:D4:C4", "10:7B:44", "2C:4D:54", "2C:56:DC", "38:D5:47",
            "AC:9E:17"
        ])
        add("AVM FRITZ!Box", [
            "00:04:0E", "00:1A:4F", "3C:A6:2F", "C0:25:06", "DC:15:C8", "E0:28:6D"
        ])
        add("Google", [
            "3C:5A:B4", "54:60:09", "F4:F5:D8", "F4:F5:E8", "F8:8F:CA"
        ])
        add("Linksys", [
            "00:06:25", "00:0C:41", "00:0E:08", "00:12:17", "00:14:BF", "00:18:F8",
            "00:1A:70", "20:AA:4B", "C0:56:27"
        ])
        add("Synology", [
            "00:11:32"
        ])
        return map
    }()

    static func vendor(for bssid: String) -> String? {
        let normalized = normalize(bssid)
        guard normalized.count >= 8 else { return nil }
        let prefix = String(normalized.prefix(8))
        return table[prefix]
    }

    static func vendorDisplay(for bssid: String) -> String {
        vendor(for: bssid) ?? "—"
    }

    static func normalize(_ value: String) -> String {
        let hex = value.uppercased().filter { $0.isHexDigit }
        guard hex.count >= 6 else { return value.uppercased() }
        let chars = Array(hex.prefix(6))
        return "\(chars[0])\(chars[1]):\(chars[2])\(chars[3]):\(chars[4])\(chars[5])"
    }
}
