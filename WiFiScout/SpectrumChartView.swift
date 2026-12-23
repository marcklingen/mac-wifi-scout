import SwiftUI

struct SpectrumChartView: View {
    let networks: [WiFiNetwork]
    let selected: WiFiNetwork?
    @Binding var band: SpectrumBand
    @Binding var selection: WiFiNetwork.ID?

    private var spectrumNetworks: [WiFiNetwork] {
        networks.filter { $0.band == .ghz24 || $0.band == .ghz5 }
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
                .frame(width: 280)
                Spacer()
                Text("Channel occupancy by signal strength")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 16)
            .padding(.top, 10)

            if spectrumNetworks.isEmpty {
                emptyState("No visible 2.4 GHz or 5 GHz networks.")
            } else if band == .combined {
                HStack(spacing: 0) {
                    bandPane(.ghz24, showsYAxis: true)
                    Rectangle()
                        .fill(Color.primary.opacity(0.10))
                        .frame(width: 1)
                        .padding(.vertical, 18)
                    bandPane(.ghz5, showsYAxis: false)
                }
                .padding(.horizontal, 8)
                .padding(.bottom, 10)
            } else {
                bandPane(band, showsYAxis: true)
                    .padding(.horizontal, 12)
                    .padding(.bottom, 10)
            }
        }
    }

    private func bandPane(_ paneBand: SpectrumBand, showsYAxis: Bool) -> some View {
        let paneNetworks = networks.filter { network in
            paneBand == .ghz24 ? network.band == .ghz24 : network.band == .ghz5
        }
        return VStack(spacing: 2) {
            Text(paneBand == .ghz24 ? "2.4 GHz" : "5 GHz")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
            if paneNetworks.isEmpty {
                emptyState("No \(paneBand == .ghz24 ? "2.4 GHz" : "5 GHz") networks")
            } else {
                SpectrumCanvas(
                    networks: paneNetworks,
                    labelNetworks: paneNetworks,
                    selected: selected,
                    band: paneBand,
                    showsYAxis: showsYAxis,
                    selection: $selection
                )
            }
        }
    }
}

struct SpectrumCanvas: View {
    let networks: [WiFiNetwork]
    let labelNetworks: [WiFiNetwork]
    let selected: WiFiNetwork?
    let band: SpectrumBand
    var showsYAxis: Bool = true
    @Binding var selection: WiFiNetwork.ID?

    @State private var hoverLocation: CGPoint?
    @State private var hoveredIDs: [String] = []
    @State private var lastClickHits: [String] = []

    private var hoveredID: String? { hoveredIDs.first }
    private var focusID: String? { hoveredID ?? selected?.id }
    private var isFocusing: Bool { focusID != nil }

    var body: some View {
        GeometryReader { proxy in
            let plot = SpectrumGeometry.plotRect(in: proxy.size, showsYAxis: showsYAxis)
            let hits = hoverLocation.map {
                SpectrumGeometry.hitTest(at: $0, networks: networks, band: band, plot: plot)
            } ?? []
            let hoveredNetworks = hits.compactMap { hit in networks.first(where: { $0.id == hit.networkID }) }

            ZStack(alignment: .topLeading) {
                Canvas { context, _ in
                    drawGrid(context: context, plot: plot)
                    let ordered = networks.sorted { lhs, rhs in
                        rank(lhs) < rank(rhs)
                    }
                    for network in ordered {
                        drawNetwork(network, context: context, plot: plot)
                    }
                }

                ForEach(placedLabels(plot: plot, bounds: CGRect(origin: .zero, size: proxy.size))) { label in
                    Text(label.text)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(labelColor(for: label.id))
                        .lineLimit(1)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(labelColor(for: label.id).opacity(label.id == focusID ? 0.18 : 0.10), in: Capsule())
                        .position(x: label.frame.midX, y: label.frame.midY)
                }

                if let hoverLocation, !hoveredNetworks.isEmpty {
                    SpectrumTooltip(networks: hoveredNetworks)
                        .position(tooltipPosition(for: hoverLocation, in: proxy.size, count: hoveredNetworks.count))
                }
            }
            .contentShape(Rectangle())
            .onContinuousHover { phase in
                switch phase {
                case .active(let location):
                    hoverLocation = location
                    hoveredIDs = SpectrumGeometry.hitTest(at: location, networks: networks, band: band, plot: plot).map(\.networkID)
                case .ended:
                    hoverLocation = nil
                    hoveredIDs = []
                }
            }
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onEnded { value in
                        let hits = SpectrumGeometry.hitTest(at: value.location, networks: networks, band: band, plot: plot)
                        if let next = SpectrumGeometry.nextSelection(
                            current: selection,
                            hits: hits,
                            previousHits: lastClickHits
                        ) {
                            selection = next
                        }
                        lastClickHits = hits.map(\.networkID)
                    }
            )
        }
    }

    private func rank(_ network: WiFiNetwork) -> Int {
        if network.id == hoveredID { return 3 }
        if network.id == selected?.id { return 2 }
        return 1
    }

    private func labelColor(for id: String) -> Color {
        networks.first(where: { $0.id == id })?.accentColor ?? .primary
    }

    private func placedLabels(plot: CGRect, bounds: CGRect) -> [IdentifiedLabel] {
        let visibleLabels = SpectrumGeometry.networksForLabels(
            from: labelNetworks.isEmpty ? networks : labelNetworks,
            selectedID: selected?.id,
            hoveredID: hoveredID,
            limit: 20
        )
        let candidates: [SpectrumLabelCandidate] = visibleLabels.compactMap { network in
            guard networks.contains(where: { $0.id == network.id }) else { return nil }
            let peak = SpectrumGeometry.plotPoint(
                channel: Double(network.channel),
                percent: Double(network.signalPercent),
                band: band,
                plot: plot
            )
            let priority: Int
            if network.id == hoveredID {
                priority = 120
            } else if network.id == selected?.id {
                priority = 110
            } else {
                priority = network.signalPercent
            }
            return SpectrumLabelCandidate(
                id: network.id,
                text: network.displayName,
                anchor: peak,
                size: SpectrumGeometry.estimatedLabelSize(for: network.displayName),
                priority: priority
            )
        }

        return SpectrumGeometry.placeLabels(candidates, in: bounds.insetBy(dx: 4, dy: 4)).map {
            IdentifiedLabel(id: $0.id, text: $0.text, frame: $0.frame)
        }
    }

    private func tooltipPosition(for location: CGPoint, in size: CGSize, count: Int) -> CGPoint {
        let width: CGFloat = 220
        let height = CGFloat(28 + min(count, 4) * 36)
        let x = min(max(location.x + 18 + width / 2, width / 2 + 8), size.width - width / 2 - 8)
        let y = min(max(location.y - height / 2 - 8, height / 2 + 8), size.height - height / 2 - 8)
        return CGPoint(x: x, y: y)
    }

    private func drawGrid(context: GraphicsContext, plot: CGRect) {
        for percent in stride(from: 0, through: 100, by: 25) {
            let y = SpectrumGeometry.plotPoint(channel: SpectrumGeometry.xDomain(for: band).lowerBound, percent: Double(percent), band: band, plot: plot).y
            var line = Path()
            line.move(to: CGPoint(x: plot.minX, y: y))
            line.addLine(to: CGPoint(x: plot.maxX, y: y))
            context.stroke(line, with: .color(.primary.opacity(0.08)), lineWidth: 1)
            if showsYAxis {
                context.draw(
                    Text("\(percent)%").font(.caption2).foregroundStyle(.secondary),
                    at: CGPoint(x: 20, y: y),
                    anchor: .center
                )
            }
        }

        for channel in SpectrumGeometry.tickChannels(for: band) {
            let x = SpectrumGeometry.plotPoint(channel: Double(channel), percent: 0, band: band, plot: plot).x
            context.draw(
                Text("\(channel)").font(.caption2).foregroundStyle(.secondary),
                at: CGPoint(x: x, y: plot.maxY + 12),
                anchor: .center
            )
        }
    }

    private func drawNetwork(_ network: WiFiNetwork, context: GraphicsContext, plot: CGRect) {
        let samples = SpectrumGeometry.samples(for: network, band: band)
        guard let first = samples.first, let last = samples.last else { return }

        var stroke = Path()
        stroke.move(to: SpectrumGeometry.plotPoint(channel: first.channel, percent: first.percent, band: band, plot: plot))
        for sample in samples.dropFirst() {
            stroke.addLine(to: SpectrumGeometry.plotPoint(channel: sample.channel, percent: sample.percent, band: band, plot: plot))
        }

        let isSelected = network.id == selected?.id
        let isHovered = network.id == hoveredID
        let isActive = isSelected || isHovered
        let dimmed = isFocusing && !isActive
        let opacity = dimmed ? 0.30 : (isActive ? 1.0 : 0.92)

        if isActive {
            var fill = stroke
            fill.addLine(to: SpectrumGeometry.plotPoint(channel: last.channel, percent: 0, band: band, plot: plot))
            fill.addLine(to: SpectrumGeometry.plotPoint(channel: first.channel, percent: 0, band: band, plot: plot))
            fill.closeSubpath()
            context.fill(fill, with: .color(network.accentColor.opacity(0.18)))
        }

        context.stroke(
            stroke,
            with: .color(network.accentColor.opacity(opacity)),
            style: StrokeStyle(lineWidth: isActive ? 2.6 : 1.6, lineCap: .round, lineJoin: .round)
        )
    }
}

private struct IdentifiedLabel: Identifiable {
    let id: String
    let text: String
    let frame: CGRect
}

private struct SpectrumTooltip: View {
    let networks: [WiFiNetwork]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(networks.prefix(4)) { network in
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(network.accentColor)
                            .frame(width: 7, height: 7)
                        Text(network.displayName)
                            .font(.caption.weight(.semibold))
                            .italic(network.isHidden)
                    }
                    Text(network.bssidDisplay)
                        .font(.system(.caption2, design: .monospaced))
                        .foregroundStyle(.secondary)
                    Text("\(network.signalPercent)% · \(network.rssi) dBm · Ch \(network.channel) · \(network.widthMHz) MHz")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            if networks.count > 4 {
                Text("+\(networks.count - 4) more overlapping")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(10)
        .frame(width: 220, alignment: .leading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.18), radius: 10, y: 4)
        .allowsHitTesting(false)
    }
}
