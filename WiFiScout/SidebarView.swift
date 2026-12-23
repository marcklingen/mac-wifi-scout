import SwiftUI

struct SidebarView: View {
    let networks: [WiFiNetwork]
    @Binding var filters: NetworkFilters

    @State private var namesExpanded = true
    @State private var modesExpanded = true
    @State private var channelsExpanded = true

    var body: some View {
        List {
            Section {
                DisclosureGroup(isExpanded: $namesExpanded) {
                    sidebarRow(title: "All Networks", count: networks.count, selected: filters.selectedSSID == nil) {
                        filters.selectedSSID = nil
                    }
                    ForEach(FilterLogic.ssidCounts(networks), id: \.name) { item in
                        sidebarRow(
                            title: item.name,
                            count: item.count,
                            selected: filters.selectedSSID == item.name,
                            italic: item.name == "Hidden Network"
                        ) {
                            filters.selectedSSID = item.name
                        }
                    }
                } label: {
                    Label("Network Name", systemImage: "wifi")
                        .badge(FilterLogic.ssidCounts(networks).count)
                }

                DisclosureGroup(isExpanded: $modesExpanded) {
                    sidebarRow(title: "All Modes", count: networks.count, selected: filters.selectedGeneration == nil) {
                        filters.selectedGeneration = nil
                    }
                    ForEach(FilterLogic.generationCounts(networks), id: \.mode) { item in
                        sidebarRow(
                            title: item.mode.rawValue,
                            count: item.count,
                            selected: filters.selectedGeneration == item.mode
                        ) {
                            filters.selectedGeneration = item.mode
                        }
                    }
                } label: {
                    Label("Mode", systemImage: "dot.radiowaves.left.and.right")
                        .badge(FilterLogic.generationCounts(networks).count)
                }

                DisclosureGroup(isExpanded: $channelsExpanded) {
                    sidebarRow(title: "All Channels", count: networks.count, selected: filters.selectedChannel == nil) {
                        filters.selectedChannel = nil
                    }
                    ForEach(FilterLogic.channelCounts(networks), id: \.channel) { item in
                        sidebarRow(
                            title: "Channel \(item.channel)",
                            count: item.count,
                            selected: filters.selectedChannel == item.channel
                        ) {
                            filters.selectedChannel = item.channel
                        }
                    }
                } label: {
                    Label("Channel", systemImage: "antenna.radiowaves.left.and.right")
                        .badge(FilterLogic.channelCounts(networks).count)
                }
            }
        }
        .listStyle(.sidebar)
        .navigationTitle("Filters")
    }

    private func sidebarRow(title: String, count: Int, selected: Bool, italic: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(title)
                    .italic(italic)
                    .foregroundStyle(italic ? .secondary : .primary)
                Spacer()
                Text("\(count)")
                    .foregroundStyle(.secondary)
                    .font(.caption)
            }
            .padding(.vertical, 1)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .listRowBackground(selected ? Color.accentColor.opacity(0.18) : Color.clear)
    }
}
