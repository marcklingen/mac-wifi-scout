import Foundation

struct NetworkFilters: Equatable {
    var bandFilter: BandFilter = .all
    var searchText: String = ""
    var selectedSSID: String?
    var selectedGeneration: WiFiGeneration?
    var selectedChannel: Int?
    var includeHidden: Bool = true
}

enum FilterLogic {
    static func apply(_ networks: [WiFiNetwork], filters: NetworkFilters) -> [WiFiNetwork] {
        networks.filter { network in
            matchesBand(network, filter: filters.bandFilter)
                && matchesSearch(network, text: filters.searchText)
                && matchesSSID(network, selected: filters.selectedSSID)
                && matchesGeneration(network, selected: filters.selectedGeneration)
                && matchesChannel(network, selected: filters.selectedChannel)
                && (filters.includeHidden || !network.isHidden)
        }
    }

    static func matchesBand(_ network: WiFiNetwork, filter: BandFilter) -> Bool {
        switch filter {
        case .all:
            return true
        case .ghz24:
            return network.band == .ghz24
        case .ghz5:
            return network.band == .ghz5
        case .ghz6:
            return network.band == .ghz6
        case .open:
            return network.security.isOpen
        case .secure:
            return !network.security.isOpen
        }
    }

    static func matchesSearch(_ network: WiFiNetwork, text: String) -> Bool {
        let query = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return true }
        let haystacks = [
            network.displayName,
            network.bssid,
            network.vendorDisplay,
            network.security.label,
            network.generation.rawValue,
            "\(network.channel)",
            network.band.rawValue
        ]
        return haystacks.contains { $0.localizedCaseInsensitiveContains(query) }
    }

    static func matchesSSID(_ network: WiFiNetwork, selected: String?) -> Bool {
        guard let selected else { return true }
        return network.displayName == selected
    }

    static func matchesGeneration(_ network: WiFiNetwork, selected: WiFiGeneration?) -> Bool {
        guard let selected else { return true }
        return network.generation == selected
    }

    static func matchesChannel(_ network: WiFiNetwork, selected: Int?) -> Bool {
        guard let selected else { return true }
        return network.channel == selected
    }

    static func ssidCounts(_ networks: [WiFiNetwork]) -> [(name: String, count: Int)] {
        var counts: [String: Int] = [:]
        for network in networks {
            counts[network.displayName, default: 0] += 1
        }
        return counts
            .map { (name: $0.key, count: $0.value) }
            .sorted { lhs, rhs in
                if lhs.name == "Hidden Network" { return false }
                if rhs.name == "Hidden Network" { return true }
                return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
            }
    }

    static func generationCounts(_ networks: [WiFiNetwork]) -> [(mode: WiFiGeneration, count: Int)] {
        WiFiGeneration.allCases.compactMap { mode in
            let count = networks.filter { $0.generation == mode }.count
            return count == 0 ? nil : (mode, count)
        }
    }

    static func channelCounts(_ networks: [WiFiNetwork]) -> [(channel: Int, count: Int)] {
        var counts: [Int: Int] = [:]
        for network in networks {
            counts[network.channel, default: 0] += 1
        }
        return counts.keys.sorted().map { (channel: $0, count: counts[$0] ?? 0) }
    }
}
