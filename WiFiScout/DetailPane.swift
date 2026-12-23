import Charts
import SwiftUI

struct DetailPane: View {
    @Binding var tab: DetailTab
    @Binding var spectrumBand: SpectrumBand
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
                    SpectrumChartView(networks: visibleNetworks, selected: network, band: $spectrumBand)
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

struct SpectrumChartView: View {
    let networks: [WiFiNetwork]
    let selected: WiFiNetwork?
    @Binding var band: SpectrumBand

    private var bandNetworks: [WiFiNetwork] {
        networks.filter { network in
            switch band {
            case .ghz24: return network.band == .ghz24
            case .ghz5: return network.band == .ghz5
            }
        }
        .sorted { $0.signalPercent < $1.signalPercent }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Picker("Band", selection: $band) {
                    ForEach(SpectrumBand.allCases) { item in
                        Text(item.rawValue).tag(item)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 180)
                Spacer()
                Text("Channel occupancy by signal strength")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 16)
            .padding(.top, 10)

            if bandNetworks.isEmpty {
                emptyState("No visible networks on \(band.rawValue).")
            } else {
                SpectrumCanvas(networks: bandNetworks, selected: selected, band: band)
                    .padding(.horizontal, 12)
                    .padding(.bottom, 10)
            }
        }
        .onAppear {
            if selected?.band == .ghz24 {
                band = .ghz24
            } else if selected?.band == .ghz5 {
                band = .ghz5
            }
        }
    }
}

struct SpectrumCanvas: View {
    let networks: [WiFiNetwork]
    let selected: WiFiNetwork?
    let band: SpectrumBand

    private var xDomain: ClosedRange<Double> {
        switch band {
        case .ghz24: return 0.5...13.5
        case .ghz5: return 34...167
        }
    }

    private var tickChannels: [Int] {
        switch band {
        case .ghz24: return [1, 3, 6, 9, 11, 13]
        case .ghz5: return [36, 48, 64, 100, 116, 132, 149, 165]
        }
    }

    var body: some View {
        GeometryReader { proxy in
            let plot = plotRect(in: proxy.size)
            ZStack(alignment: .topLeading) {
                Canvas { context, _ in
                    drawGrid(context: context, plot: plot)
                    for network in networks {
                        drawNetwork(network, context: context, plot: plot)
                    }
                }

                ForEach(Array(labelNetworks.enumerated()), id: \.element.id) { index, network in
                    let point = point(forChannel: Double(network.channel), percent: Double(network.signalPercent), plot: plot)
                    let stackOffset = CGFloat(index % 3) * 14
                    Text(network.displayName)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(network.accentColor)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(network.accentColor.opacity(0.12), in: Capsule())
                        .position(
                            x: min(max(point.x, plot.minX + 36), plot.maxX - 36),
                            y: max(plot.minY + 10, point.y - 14 - stackOffset)
                        )
                }
            }
        }
    }

    private var labelNetworks: [WiFiNetwork] {
        var items = networks.filter { $0.id == selected?.id || $0.signalPercent >= 78 }
        if items.isEmpty, let strongest = networks.max(by: { $0.signalPercent < $1.signalPercent }) {
            items = [strongest]
        }
        return Array(items.prefix(6))
    }

    private func plotRect(in size: CGSize) -> CGRect {
        CGRect(x: 42, y: 12, width: max(10, size.width - 54), height: max(10, size.height - 36))
    }

    private func point(forChannel channel: Double, percent: Double, plot: CGRect) -> CGPoint {
        let xRatio = (channel - xDomain.lowerBound) / (xDomain.upperBound - xDomain.lowerBound)
        let yRatio = percent / 100.0
        return CGPoint(
            x: plot.minX + CGFloat(xRatio) * plot.width,
            y: plot.maxY - CGFloat(yRatio) * plot.height
        )
    }

    private func drawGrid(context: GraphicsContext, plot: CGRect) {
        for percent in stride(from: 0, through: 100, by: 25) {
            let y = point(forChannel: xDomain.lowerBound, percent: Double(percent), plot: plot).y
            var line = Path()
            line.move(to: CGPoint(x: plot.minX, y: y))
            line.addLine(to: CGPoint(x: plot.maxX, y: y))
            context.stroke(line, with: .color(.primary.opacity(0.08)), lineWidth: 1)
            context.draw(
                Text("\(percent)%").font(.caption2).foregroundStyle(.secondary),
                at: CGPoint(x: 20, y: y),
                anchor: .center
            )
        }

        for channel in tickChannels {
            let x = point(forChannel: Double(channel), percent: 0, plot: plot).x
            context.draw(
                Text("\(channel)").font(.caption2).foregroundStyle(.secondary),
                at: CGPoint(x: x, y: plot.maxY + 12),
                anchor: .center
            )
        }
    }

    private func drawNetwork(_ network: WiFiNetwork, context: GraphicsContext, plot: CGRect) {
        let halfSpan = ChannelMath.occupiedChannelSpan(widthMHz: network.widthMHz, band: network.band) / 2.0
        let center = Double(network.channel)
        let start = max(xDomain.lowerBound, center - halfSpan)
        let end = min(xDomain.upperBound, center + halfSpan)
        let steps = 28
        var path = Path()
        let baseline = point(forChannel: start, percent: 0, plot: plot)
        path.move(to: baseline)

        for step in 0...steps {
            let t = Double(step) / Double(steps)
            let channel = start + (end - start) * t
            let distance = abs(channel - center) / max(halfSpan, 0.1)
            let envelope = max(0, 1 - pow(min(distance, 1), 1.7))
            let raised = sin(envelope * .pi / 2)
            let percent = Double(network.signalPercent) * raised
            path.addLine(to: point(forChannel: channel, percent: percent, plot: plot))
        }

        path.addLine(to: point(forChannel: end, percent: 0, plot: plot))
        path.closeSubpath()

        let selectedMatch = network.id == selected?.id
        context.fill(path, with: .color(network.accentColor.opacity(selectedMatch ? 0.55 : 0.28)))
        context.stroke(path, with: .color(network.accentColor.opacity(selectedMatch ? 0.95 : 0.55)), lineWidth: selectedMatch ? 2 : 1)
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
