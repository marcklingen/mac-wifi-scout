import Charts
import SwiftUI

struct DetailPane: View {
    @Binding var tab: DetailTab
    @Binding var spectrumBand: SpectrumBand
    @Binding var selection: WiFiNetwork.ID?
    let network: WiFiNetwork?
    let visibleNetworks: [WiFiNetwork]
    let history: [String: [SignalSample]]

    var body: some View {
        VStack(spacing: 0) {
            Picker("Detail", selection: $tab) {
                ForEach(DetailTab.allCases) { item in
                    Text(item.rawValue).tag(item)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .padding(.horizontal, 12)
            .padding(.vertical, 8)

            Divider()

            Group {
                switch tab {
                case .details:
                    NetworkDetailsView(network: network)
                case .signal:
                    SignalChartView(network: network, visibleNetworks: visibleNetworks, history: history)
                case .spectrum:
                    SpectrumChartView(
                        networks: visibleNetworks,
                        selected: network,
                        band: $spectrumBand,
                        selection: $selection
                    )
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(Color(nsColor: .controlBackgroundColor))
    }
}

struct NetworkDetailsView: View {
    let network: WiFiNetwork?

    var body: some View {
        if let network {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 10) {
                        RoundedRectangle(cornerRadius: 3)
                            .fill(network.accentColor)
                            .frame(width: 8, height: 28)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(network.displayName)
                                .font(.title3.weight(.semibold))
                            Text(network.bssidDisplay)
                                .font(.system(.caption, design: .monospaced))
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        if network.isConnected {
                            Label("Connected", systemImage: "checkmark.circle.fill")
                                .font(.caption.weight(.semibold))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Color.green.opacity(0.16), in: Capsule())
                                .foregroundStyle(.green)
                        }
                    }

                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], alignment: .leading, spacing: 12) {
                        detail("SSID", network.displayName)
                        detail("BSSID", network.bssidDisplay)
                        detail("Vendor", network.vendorDisplay)
                        detail("Signal", "\(network.rssi) dBm · \(network.signalPercent)%")
                        detail("Noise", "\(network.noise) dBm")
                        detail("SNR", "\(network.snr) dB")
                        detail("Channel", "\(network.channel)")
                        detail("Band", network.band.rawValue)
                        detail("Width", "\(network.widthMHz) MHz")
                        detail("PHY Mode", "\(network.phyModeLabel) · \(network.generation.rawValue)")
                        detail("Security", network.security.label)
                        detail("Quality", SignalMath.qualityLabel(percent: network.signalPercent))
                    }
                }
                .padding(16)
            }
        } else {
            emptyState("Select a network to inspect its details.")
        }
    }

    private func detail(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title.uppercased())
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.body)
                .textSelection(.enabled)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct SignalChartView: View {
    let network: WiFiNetwork?
    let visibleNetworks: [WiFiNetwork]
    let history: [String: [SignalSample]]

    private var series: [(network: WiFiNetwork, samples: [SignalSample])] {
        if let network, let samples = history[network.id], !samples.isEmpty {
            return [(network, samples)]
        }
        return visibleNetworks.prefix(5).compactMap { item in
            guard let samples = history[item.id], !samples.isEmpty else { return nil }
            return (item, samples)
        }
    }

    var body: some View {
        if series.isEmpty {
            emptyState("Signal history will appear after a few scans.")
        } else {
            VStack(alignment: .leading, spacing: 8) {
                Text(network == nil ? "Top visible networks" : "\(network!.displayName) · \(network!.bssidDisplay)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 16)
                    .padding(.top, 10)

                Chart {
                    ForEach(series, id: \.network.id) { item in
                        ForEach(item.samples) { sample in
                            LineMark(
                                x: .value("Time", sample.timestamp),
                                y: .value("Signal", sample.percent)
                            )
                            .foregroundStyle(by: .value("Network", item.network.displayName + " " + item.network.bssidDisplay))
                            .interpolationMethod(.catmullRom)
                        }
                    }
                }
                .chartYScale(domain: 0...100)
                .chartYAxisLabel("Signal %")
                .chartLegend(position: .bottom, alignment: .leading)
                .padding(.horizontal, 12)
                .padding(.bottom, 10)
            }
        }
    }
}

@ViewBuilder
func emptyState(_ message: String) -> some View {
    VStack(spacing: 8) {
        Image(systemName: "wifi")
            .font(.title2)
            .foregroundStyle(.secondary)
        Text(message)
            .foregroundStyle(.secondary)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
}
