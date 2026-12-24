import Foundation
import zlib

enum OUILookup {
    static func vendor(for bssid: String) -> String? {
        vendor(for: bssid, among: [])
    }

    /// Resolves a vendor for `bssid`. When `scannedBSSIDs` is non-empty, a locally
    /// administered address prefers the vendor of a matching globally administered
    /// BSSID from the same scan.
    static func vendor(for bssid: String, among scannedBSSIDs: [String]) -> String? {
        guard let mac = MACAddress(bssid) else { return nil }

        if !mac.isLocallyAdministered {
            return registry.vendor(for: mac)?.displayName
        }

        if let direct = registry.vendor(for: mac) {
            return direct.displayName
        }

        let derived = mac.clearingLocallyAdministeredBit()
        if let confirmed = confirmedVendor(for: derived, among: scannedBSSIDs) {
            return confirmed
        }
        return registry.vendor(for: derived)?.displayName
    }

    static func vendorDisplay(for bssid: String) -> String {
        vendorDisplay(for: bssid, among: [])
    }

    static func vendorDisplay(for bssid: String, among scannedBSSIDs: [String]) -> String {
        vendor(for: bssid, among: scannedBSSIDs) ?? "—"
    }

    static var registryEntryCount: Int {
        registry.entryCount
    }

    private static let registry = VendorRegistry.load()

    private static func confirmedVendor(for derived: MACAddress, among scannedBSSIDs: [String]) -> String? {
        guard !scannedBSSIDs.isEmpty else { return nil }

        var prefixMatch: String?
        let derivedMatch = registry.vendor(for: derived)

        for candidate in scannedBSSIDs {
            guard let mac = MACAddress(candidate), !mac.isLocallyAdministered else { continue }
            if mac.raw == derived.raw {
                return registry.vendor(for: mac)?.displayName
            }
            if prefixMatch == nil,
               let derivedMatch,
               let candidateMatch = registry.vendor(for: mac),
               candidateMatch.prefix == derivedMatch.prefix,
               candidateMatch.registry == derivedMatch.registry {
                prefixMatch = candidateMatch.displayName
            }
        }
        return prefixMatch
    }
}

private struct MACAddress {
    let raw: UInt64

    init?(_ value: String) {
        let hex = value.uppercased().filter(\.isHexDigit)
        guard hex.count >= 6, hex.count <= 12, hex.count.isMultiple(of: 2) else { return nil }
        var parsed: UInt64 = 0
        for character in hex {
            guard let digit = character.hexDigitValue else { return nil }
            parsed = (parsed << 4) | UInt64(digit)
        }
        let missingNibbles = 12 - hex.count
        self.raw = parsed << (missingNibbles * 4)
    }

    var firstOctet: UInt8 {
        UInt8((raw >> 40) & 0xFF)
    }

    var isLocallyAdministered: Bool {
        (firstOctet & 0x02) != 0
    }

    func clearingLocallyAdministeredBit() -> MACAddress {
        MACAddress(raw: raw & ~(UInt64(0x02) << 40))
    }

    var prefix24: UInt32 { UInt32((raw >> 24) & 0xFFFFFF) }
    var prefix28: UInt32 { UInt32((raw >> 20) & 0xFFFFFFF) }
    var prefix36: UInt64 { (raw >> 12) & 0xFFFFFFFFF }

    private init(raw: UInt64) {
        self.raw = raw
    }
}

private struct VendorMatch {
    let registry: String
    let prefix: String
    let organization: String

    var displayName: String {
        VendorRegistry.friendlyName(for: organization)
    }
}

private struct VendorRegistry {
    let maL: [UInt32: String]
    let maM: [UInt32: String]
    let maS: [UInt64: String]

    var entryCount: Int { maL.count + maM.count + maS.count }

    func vendor(for mac: MACAddress) -> VendorMatch? {
        if let organization = maS[mac.prefix36] {
            return VendorMatch(registry: "MA-S", prefix: String(mac.prefix36, radix: 16), organization: organization)
        }
        if let organization = maM[mac.prefix28] {
            return VendorMatch(registry: "MA-M", prefix: String(mac.prefix28, radix: 16), organization: organization)
        }
        if let organization = maL[mac.prefix24] {
            return VendorMatch(registry: "MA-L", prefix: String(mac.prefix24, radix: 16), organization: organization)
        }
        return nil
    }

    static func load() -> VendorRegistry {
        guard let url = resourceURL(),
              let compressed = try? Data(contentsOf: url),
              let data = try? gunzip(compressed),
              let text = String(data: data, encoding: .utf8) else {
            return VendorRegistry(maL: [:], maM: [:], maS: [:])
        }

        var maL: [UInt32: String] = [:]
        var maM: [UInt32: String] = [:]
        var maS: [UInt64: String] = [:]
        maL.reserveCapacity(41_000)
        maM.reserveCapacity(7_000)
        maS.reserveCapacity(7_500)

        for line in text.split(whereSeparator: \.isNewline) {
            if line.isEmpty || line.first == "#" { continue }
            let parts = line.split(separator: "\t", maxSplits: 2, omittingEmptySubsequences: false)
            guard parts.count == 3 else { continue }
            let registry = parts[0]
            let assignment = parts[1]
            let organization = String(parts[2])
            switch registry {
            case "MA-L":
                if let prefix = UInt32(assignment, radix: 16) {
                    maL[prefix] = organization
                }
            case "MA-M":
                if let prefix = UInt32(assignment, radix: 16) {
                    maM[prefix] = organization
                }
            case "MA-S":
                if let prefix = UInt64(assignment, radix: 16) {
                    maS[prefix] = organization
                }
            default:
                continue
            }
        }

        return VendorRegistry(maL: maL, maM: maM, maS: maS)
    }

    static func friendlyName(for organization: String) -> String {
        friendlyNames[organization] ?? organization
    }

    /// Keep familiar short names for common AP vendors without hiding the IEEE identity
    /// of everyone else.
    private static let friendlyNames: [String: String] = [
        "Apple, Inc.": "Apple",
        "ASUSTek COMPUTER INC.": "ASUS",
        "AVM Audiovisuelles Marketing und Computersysteme GmbH": "AVM FRITZ!Box",
        "AVM GmbH": "AVM FRITZ!Box",
        "Cisco Systems, Inc": "Cisco",
        "Cisco Systems, Inc.": "Cisco",
        "Cisco-Linksys, LLC": "Linksys",
        "Google, Inc.": "Google",
        "Google LLC": "Google",
        "Hewlett Packard Enterprise": "HPE Aruba Networking",
        "NETGEAR": "Netgear",
        "Synology Incorporated": "Synology",
        "TP-LINK TECHNOLOGIES CO.,LTD.": "TP-Link",
        "TP-Link Corporation Limited": "TP-Link",
        "Ubiquiti Inc": "Ubiquiti",
        "Ubiquiti Networks Inc.": "Ubiquiti",
        "devolo AG": "devolo",
        "eero inc.": "eero"
    ]

    private static func resourceURL() -> URL? {
        let bundles = [Bundle.main, Bundle(for: BundleToken.self)] + Bundle.allBundles
        var seen = Set<ObjectIdentifier>()
        for bundle in bundles {
            let identifier = ObjectIdentifier(bundle)
            if seen.contains(identifier) { continue }
            seen.insert(identifier)
            if let url = bundle.url(forResource: "ieee-oui.tsv", withExtension: "gz") {
                return url
            }
        }
        return nil
    }
}

private final class BundleToken {}

private enum RegistryError: Error {
    case decompressFailed
}

private func gunzip(_ data: Data) throws -> Data {
    guard !data.isEmpty else { return Data() }

    var stream = z_stream()
    var output = Data()
    let chunkSize = 64 * 1024
    var status: Int32 = Z_OK

    try data.withUnsafeBytes { source in
        guard let sourceBase = source.bindMemory(to: Bytef.self).baseAddress else {
            throw RegistryError.decompressFailed
        }

        stream.next_in = UnsafeMutablePointer(mutating: sourceBase)
        stream.avail_in = uInt(data.count)
        status = inflateInit2_(&stream, 15 + 32, ZLIB_VERSION, Int32(MemoryLayout<z_stream>.size))
        guard status == Z_OK else { throw RegistryError.decompressFailed }
        defer { inflateEnd(&stream) }

        var buffer = [UInt8](repeating: 0, count: chunkSize)
        repeat {
            let produced: Int = try buffer.withUnsafeMutableBytes { destination in
                guard let destinationBase = destination.bindMemory(to: Bytef.self).baseAddress else {
                    throw RegistryError.decompressFailed
                }
                stream.next_out = destinationBase
                stream.avail_out = uInt(chunkSize)
                status = inflate(&stream, Z_NO_FLUSH)
                return chunkSize - Int(stream.avail_out)
            }
            if produced > 0 {
                output.append(buffer, count: produced)
            }
            if status == Z_STREAM_END {
                break
            }
            guard status == Z_OK else { throw RegistryError.decompressFailed }
        } while stream.avail_in > 0 || stream.avail_out == 0
    }

    guard status == Z_STREAM_END else { throw RegistryError.decompressFailed }
    return output
}
