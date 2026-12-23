import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var scanner: WiFiScanner
    @EnvironmentObject private var location: LocationAuthorizer

    @State private var filters = NetworkFilters()
    @State private var selection: WiFiNetwork.ID?
    @State private var sortOrder = [KeyPathComparator(\WiFiNetwork.rssi, order: .reverse)]
    @State private var detailTab: DetailTab = .details
    @State private var spectrumBand: SpectrumBand = .combined
    @State private var columnVisibility: NavigationSplitViewVisibility = .all

    private var visibleNetworks: [WiFiNetwork] {
        FilterLogic.apply(scanner.networks, filters: filters).sorted(using: sortOrder)
    }

    private var selectedNetwork: WiFiNetwork? {
        if let selection, let match = scanner.networks.first(where: { $0.id == selection }) {
            return match
        }
        return visibleNetworks.first
    }

    var body: some View {
        NavigationSplitView(columnVisibility: $columnVisibility) {
            SidebarView(
                networks: scanner.networks,
                filters: $filters
            )
            .navigationSplitViewColumnWidth(min: 190, ideal: 220, max: 280)
        } detail: {
            VStack(spacing: 0) {
                if location.needsPrompt && !scanner.demoMode {
                    LocationBanner()
                }
                if scanner.demoMode {
                    DemoBanner()
                }
                if let error = scanner.lastError, !scanner.demoMode {
                    ErrorBanner(message: error)
                }

                FilterStrip(filters: $filters)

                VSplitView {
                    NetworkTableView(
                        networks: visibleNetworks,
                        selection: $selection,
                        sortOrder: $sortOrder
                    )
                    .frame(minHeight: 220)

                    DetailPane(
                        tab: $detailTab,
                        spectrumBand: $spectrumBand,
                        selection: $selection,
                        network: selectedNetwork,
                        visibleNetworks: visibleNetworks,
                        history: scanner.history
                    )
                    .frame(minHeight: 220, idealHeight: 280)
                }
            }
            .background(Color(nsColor: .windowBackgroundColor))
        }
        .navigationTitle(scanner.statusText)
        .toolbar { toolbarContent }
        .onAppear {
            if scanner.demoMode || scanner.hardwareAvailable {
                scanner.start()
            }
            if !scanner.demoMode {
                location.requestAccess()
            }
            if selection == nil {
                selection = scanner.networks.first(where: { $0.isConnected })?.id ?? scanner.networks.first?.id
            }
        }
        .onChange(of: scanner.networks) { _, networks in
            if let selection, networks.contains(where: { $0.id == selection }) {
                return
            }
            self.selection = networks.first(where: { $0.isConnected })?.id ?? networks.first?.id
        }
        .onChange(of: location.status) { _, _ in
            if location.isAuthorized && scanner.isScanning && !scanner.demoMode {
                scanner.scanOnce()
            }
        }
    }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItemGroup(placement: .navigation) {
            Button {
                scanner.start()
            } label: {
                Image(systemName: "play.fill")
            }
            .help("Start scanning")
            .disabled(scanner.isScanning)

            Button {
                scanner.stop()
            } label: {
                Image(systemName: "stop.fill")
            }
            .help("Stop scanning")
            .disabled(!scanner.isScanning)
        }

        ToolbarItem(placement: .principal) {
            ConnectionPill(link: scanner.connected, scanning: scanner.isScanning, demoMode: scanner.demoMode)
        }

        ToolbarItemGroup(placement: .primaryAction) {
            Toggle(isOn: Binding(
                get: { scanner.demoMode },
                set: { newValue in
                    if newValue != scanner.demoMode {
                        scanner.toggleDemoMode()
                    }
                }
            )) {
                Label("Demo", systemImage: "sparkles")
            }
            .toggleStyle(.button)
            .help("Show sample networks for UI preview")
            .labelStyle(.titleAndIcon)
        }
    }
}

struct ConnectionPill: View {
    let link: ConnectedLink?
    let scanning: Bool
    let demoMode: Bool

    var body: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(scanning ? Color.green : Color.secondary.opacity(0.5))
                .frame(width: 7, height: 7)

            if let link {
                Image(systemName: link.security.symbolName)
                    .foregroundStyle(.secondary)
                Text(link.ssid)
                    .fontWeight(.semibold)
                Divider().frame(height: 12)
                Text("Ch \(link.channel)")
                Text(link.band.shortLabel)
                Text("\(link.widthMHz) MHz")
                Text("\(Int(link.transmitRateMbps.rounded())) Mbps")
                    .foregroundStyle(.secondary)
            } else {
                Text(demoMode ? "Demo Mode" : "Not connected")
                    .foregroundStyle(.secondary)
            }
        }
        .font(.caption)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(.quaternary.opacity(0.7), in: Capsule())
    }
}

struct DemoBanner: View {
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "sparkles")
            Text("Demo Mode is showing sample nearby networks so the interface can be explored without Wi-Fi hardware.")
            Spacer()
        }
        .font(.caption)
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(Color.accentColor.opacity(0.12))
    }
}

struct ErrorBanner: View {
    let message: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
            Text(message)
            Spacer()
        }
        .font(.caption)
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(Color.orange.opacity(0.12))
    }
}
