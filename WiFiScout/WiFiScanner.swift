import CoreWLAN
import Foundation

@MainActor
final class WiFiScanner: ObservableObject {
    @Published private(set) var networks: [WiFiNetwork] = []
    @Published private(set) var connected: ConnectedLink?
    @Published private(set) var history: [String: [SignalSample]] = [:]
    @Published private(set) var isScanning = false
    @Published private(set) var isScanInFlight = false
    @Published private(set) var lastScanDate: Date?
    @Published private(set) var lastError: String?
    @Published private(set) var hardwareAvailable = false
    @Published var demoMode = false

    private var timer: Timer?
    private var demoTick = 0
    private let scanQueue = DispatchQueue(label: "com.marcklingen.wifiscout.scan", qos: .userInitiated)
    private let historyLimit = 40

    init() {
        hardwareAvailable = Self.detectHardware()
        if !hardwareAvailable || ProcessInfo.processInfo.arguments.contains("--demo") {
            demoMode = true
        }
    }

    var statusText: String {
        if demoMode {
            return isScanning ? "Demo scan · sample networks" : "Demo Mode"
        }
        if isScanning {
            if let ssid = connected?.ssid, !ssid.isEmpty {
                return "Scanning · \(ssid)"
            }
            return "Scanning nearby networks"
        }
        if let lastScanDate {
            return "Idle · last scan \(Self.timeFormatter.string(from: lastScanDate))"
        }
        return hardwareAvailable ? "Ready to scan" : "No Wi-Fi hardware"
    }

    func start() {
        guard !isScanning else { return }
        isScanning = true
        lastError = nil
        scanOnce()
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 4.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.scanOnce()
            }
        }
        if let timer {
            RunLoop.main.add(timer, forMode: .common)
        }
    }

    func stop() {
        isScanning = false
        timer?.invalidate()
        timer = nil
    }

    func toggleDemoMode() {
        demoMode.toggle()
        networks = []
        history = [:]
        connected = nil
        demoTick = 0
        if isScanning {
            scanOnce()
        } else if demoMode {
            applyDemoSnapshot()
        }
    }

    func scanOnce() {
        guard !isScanInFlight else { return }
        if demoMode {
            applyDemoSnapshot()
            return
        }
        guard hardwareAvailable else {
            lastError = "No Wi-Fi interface found. Turn on Demo Mode to explore sample networks."
            demoMode = true
            applyDemoSnapshot()
            return
        }

        isScanInFlight = true
        scanQueue.async { [weak self] in
            let snapshot = Self.performLiveScan()
            Task { @MainActor in
                guard let self else { return }
                self.isScanInFlight = false
                switch snapshot {
                case .success(let result):
                    self.lastError = nil
                    self.connected = result.connected
                    self.replaceNetworks(result.networks)
                case .failure(let error):
                    self.lastError = error.localizedDescription
                }
            }
        }
    }

    private func applyDemoSnapshot() {
        demoTick += 1
        let sample = DemoCatalog.networks(tick: demoTick)
        connected = DemoCatalog.connected
        if history.isEmpty {
            history = DemoCatalog.seededHistory(for: sample)
        }
        replaceNetworks(sample)
        lastError = nil
    }

    private func replaceNetworks(_ incoming: [WiFiNetwork]) {
        networks = incoming.sorted { lhs, rhs in
            if lhs.rssi == rhs.rssi {
                return lhs.displayName.localizedStandardCompare(rhs.displayName) == .orderedAscending
            }
            return lhs.rssi > rhs.rssi
        }
        lastScanDate = Date()
        appendHistory(from: networks)
    }

    private func appendHistory(from networks: [WiFiNetwork]) {
        let now = Date()
        var next = history
        for network in networks {
            var series = next[network.id] ?? []
            series.append(SignalSample(timestamp: now, rssi: network.rssi, percent: network.signalPercent))
            if series.count > historyLimit {
                series.removeFirst(series.count - historyLimit)
            }
            next[network.id] = series
        }
        history = next
    }

    private static func detectHardware() -> Bool {
        let client = CWWiFiClient.shared()
        if let names = client.interfaceNames(), !names.isEmpty {
            return true
        }
        return client.interface() != nil
    }

    private struct LiveScanResult {
        let networks: [WiFiNetwork]
        let connected: ConnectedLink?
    }

    nonisolated private static func performLiveScan() -> Result<LiveScanResult, Error> {
        let client = CWWiFiClient.shared()
        guard let interface = client.interface() else {
            return .failure(ScanError.noInterface)
        }

        do {
            let found = try interface.scanForNetworks(withName: nil, includeHidden: true)
            let connectedBSSID = interface.bssid()?.uppercased()
            let scannedBSSIDs = found.compactMap { $0.bssid?.uppercased() }.filter { !$0.isEmpty }
            let mapped = found.map { network in
                map(network: network, connectedBSSID: connectedBSSID, scannedBSSIDs: scannedBSSIDs)
            }
            return .success(LiveScanResult(networks: mapped, connected: connectedLink(from: interface)))
        } catch {
            return .failure(error)
        }
    }

    nonisolated private static func connectedLink(from interface: CWInterface) -> ConnectedLink? {
        guard interface.interfaceMode() == .station || interface.serviceActive() else {
            if interface.ssid() == nil && interface.rssiValue() == 0 {
                return nil
            }
            return nil
        }
        let channel = interface.wlanChannel()
        let band = mapBand(channel?.channelBand ?? .bandUnknown, channel: channel?.channelNumber ?? 0)
        let security = mapSecurity(interface.security())
        return ConnectedLink(
            ssid: interface.ssid() ?? "Wi-Fi",
            bssid: interface.bssid(),
            security: security,
            channel: channel?.channelNumber ?? 0,
            band: band,
            widthMHz: ChannelMath.widthMHz(fromWidthCode: Int(channel?.channelWidth.rawValue ?? 1)),
            transmitRateMbps: interface.transmitRate(),
            rssi: interface.rssiValue(),
            noise: interface.noiseMeasurement()
        )
    }

    nonisolated private static func map(network: CWNetwork, connectedBSSID: String?, scannedBSSIDs: [String]) -> WiFiNetwork {
        let channel = network.wlanChannel
        let channelNumber = channel?.channelNumber ?? 0
        let band = mapBand(channel?.channelBand ?? .bandUnknown, channel: channelNumber)
        let phy = highestPHY(for: network)
        let generation = generation(for: phy, band: band)
        let bssid = network.bssid?.uppercased() ?? ""
        let ssid = network.ssid ?? ""
        let security = strongestSecurity(for: network)
        return WiFiNetwork(
            ssid: ssid,
            bssid: bssid,
            rssi: network.rssiValue,
            noise: network.noiseMeasurement,
            channel: channelNumber,
            band: band,
            widthMHz: ChannelMath.widthMHz(fromWidthCode: Int(channel?.channelWidth.rawValue ?? 1)),
            generation: generation,
            phyModeLabel: phyLabel(phy),
            security: security,
            vendor: OUILookup.vendorDisplay(for: bssid, among: scannedBSSIDs),
            isHidden: ssid.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
            isConnected: !bssid.isEmpty && bssid == connectedBSSID,
            colorIndex: NetworkPalette.index(for: bssid.isEmpty ? ssid + "\(channelNumber)" : bssid)
        )
    }

    nonisolated private static func mapBand(_ band: CWChannelBand, channel: Int) -> WiFiBand {
        switch band {
        case .band2GHz: return .ghz24
        case .band5GHz: return .ghz5
        case .band6GHz: return .ghz6
        default: return ChannelMath.band(forChannel: channel, is6GHz: false)
        }
    }

    nonisolated private static func highestPHY(for network: CWNetwork) -> CWPHYMode {
        let modes: [CWPHYMode] = [.mode11be, .mode11ax, .mode11ac, .mode11n, .mode11a, .mode11g, .mode11b]
        return modes.first { network.supportsPHYMode($0) } ?? .modeNone
    }

    nonisolated private static func generation(for phy: CWPHYMode, band: WiFiBand) -> WiFiGeneration {
        switch phy {
        case .mode11be: return .wifi7
        case .mode11ax: return band == .ghz6 ? .wifi6E : .wifi6
        case .mode11ac: return .wifi5
        case .mode11n: return .wifi4
        default: return .legacy
        }
    }

    nonisolated private static func phyLabel(_ phy: CWPHYMode) -> String {
        switch phy {
        case .mode11be: return "802.11be"
        case .mode11ax: return "802.11ax"
        case .mode11ac: return "802.11ac"
        case .mode11n: return "802.11n"
        case .mode11a: return "802.11a"
        case .mode11g: return "802.11g"
        case .mode11b: return "802.11b"
        default: return "Unknown"
        }
    }

    nonisolated private static func strongestSecurity(for network: CWNetwork) -> SecurityKind {
        let checks: [(CWSecurity, SecurityKind)] = [
            (.wpa3Enterprise, .enterprise),
            (.wpa2Enterprise, .enterprise),
            (.wpaEnterprise, .enterprise),
            (.enterprise, .enterprise),
            (.wpa3Personal, .wpa3),
            (.wpa3Transition, .wpa3),
            (.wpa2Personal, .wpa2),
            (.personal, .wpa2),
            (.wpaPersonal, .wpa),
            (.wpaPersonalMixed, .wpa),
            (.OWE, .owe),
            (.oweTransition, .owe),
            (.WEP, .wep),
            (.dynamicWEP, .wep),
            (.none, .open)
        ]
        for (cw, kind) in checks where network.supportsSecurity(cw) {
            return kind
        }
        if network.supportsSecurity(.none) {
            return .open
        }
        return .unknown
    }

    nonisolated private static func mapSecurity(_ security: CWSecurity) -> SecurityKind {
        switch security {
        case .none: return .open
        case .WEP, .dynamicWEP: return .wep
        case .wpaPersonal, .wpaPersonalMixed: return .wpa
        case .wpa2Personal, .personal: return .wpa2
        case .wpa3Personal, .wpa3Transition: return .wpa3
        case .wpaEnterprise, .wpaEnterpriseMixed, .wpa2Enterprise, .enterprise, .wpa3Enterprise:
            return .enterprise
        case .OWE, .oweTransition: return .owe
        default: return .unknown
        }
    }

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.timeStyle = .medium
        formatter.dateStyle = .none
        return formatter
    }()

    enum ScanError: LocalizedError {
        case noInterface

        var errorDescription: String? {
            "No Wi-Fi interface is available on this Mac."
        }
    }
}
