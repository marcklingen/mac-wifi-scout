import SwiftUI

struct SpectrumChartView: View {
    let networks: [WiFiNetwork]
    let selected: WiFiNetwork?
    @Binding var band: SpectrumBand
    @Binding var selection: WiFiNetwork.ID?

    @State private var hoveredID: WiFiNetwork.ID?
    @State private var hoveredOverlapCount = 0

    private var spectrumNetworks: [WiFiNetwork] {
        networks.filter { $0.band == .ghz24 || $0.band == .ghz5 }
    }

    private var hoveredNetwork: WiFiNetwork? {
        guard let hoveredID else { return nil }
        return spectrumNetworks.first { $0.id == hoveredID }
    }

    private var activeNetwork: WiFiNetwork? {
        hoveredNetwork ?? selected
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Picker("Band", selection: $band) {
                    ForEach(SpectrumBand.allCases) { item in
                        Text(item.rawValue).tag(item)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 280)

                Spacer(minLength: 8)

                if let activeNetwork {
                    SpectrumHoverHUD(
                        network: activeNetwork,
                        overlapCount: hoveredNetwork == nil
                            ? spectrumNetworks.filter { $0.channel == activeNetwork.channel && $0.band == activeNetwork.band && $0.id != activeNetwork.id }.count
                            : hoveredOverlapCount
                    )
                } else {
                    Text("Channel occupancy by signal strength")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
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
                    selection: $selection,
                    hoveredID: $hoveredID,
                    hoveredOverlapCount: $hoveredOverlapCount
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
    @Binding var hoveredID: WiFiNetwork.ID?
    @Binding var hoveredOverlapCount: Int

    @State private var lastClickHits: [String] = []
    @State private var labelHoverID: String?

    private var focusID: String? { hoveredID ?? selected?.id }
    private var isFocusing: Bool { focusID != nil }

    var body: some View {
        GeometryReader { proxy in
            let plot = SpectrumGeometry.plotRect(in: proxy.size, showsYAxis: showsYAxis)
            let labels = placedLabels(plot: plot, bounds: CGRect(origin: .zero, size: proxy.size))
            let orderedLabels = labels.sorted { lhs, rhs in
                labelRank(lhs.id) < labelRank(rhs.id)
            }

            ZStack(alignment: .topLeading) {
                Canvas { context, _ in
                    drawGrid(context: context, plot: plot)
                    let ordered = networks.sorted { lhs, rhs in
                        rank(lhs) < rank(rhs)
                    }
                    for network in ordered {
                        drawNetwork(network, context: context, plot: plot)
                    }
                    for label in orderedLabels where label.isDisplaced {
                        drawLeader(label, context: context)
                    }
                }

                ForEach(orderedLabels) { label in
                    labelPill(label)
                        .position(x: label.frame.midX, y: label.frame.midY)
                }
            }
            .contentShape(Rectangle())
            .onContinuousHover { phase in
                switch phase {
                case .active(let location):
                    if let labelHoverID {
                        setHover(id: labelHoverID)
                    } else {
                        updateHover(at: location, labels: labels, plot: plot)
                    }
                case .ended:
                    if labelHoverID == nil, hoveredID != nil, networks.contains(where: { $0.id == hoveredID }) {
                        hoveredID = nil
                        hoveredOverlapCount = 0
                    }
                }
            }
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onEnded { value in
                        handleClick(at: value.location, labels: labels, plot: plot)
                    }
            )
        }
    }

    private func labelPill(_ label: IdentifiedLabel) -> some View {
        let color = labelColor(for: label.id)
        let active = label.id == focusID
        let dimmed = isFocusing && !active
        return Text(label.text)
            .font(.caption2.weight(.semibold))
            .foregroundStyle(color)
            .lineLimit(1)
            .frame(width: label.frame.width, height: label.frame.height)
            .background(.regularMaterial, in: Capsule())
            .overlay(
                Capsule()
                    .strokeBorder(color.opacity(active ? 0.95 : 0.7), lineWidth: active ? 1.4 : 1)
            )
            .contentShape(Capsule())
            .opacity(dimmed ? 0.22 : 1)
            .onHover { hovering in
                if hovering {
                    labelHoverID = label.id
                    setHover(id: label.id)
                } else if labelHoverID == label.id {
                    labelHoverID = nil
                }
            }
            .onTapGesture {
                selection = label.id
                lastClickHits = [label.id]
            }
    }

    private func updateHover(at location: CGPoint, labels: [IdentifiedLabel], plot: CGRect) {
        if let label = SpectrumGeometry.labelHitTest(at: location, labels: labels.map(\.placed)) {
            setHover(id: label.id)
            return
        }
        let hits = SpectrumGeometry.hitTest(at: location, networks: networks, band: band, plot: plot)
        if let sticky = SpectrumGeometry.stickyHoverID(current: hoveredID, hits: hits) {
            hoveredID = sticky
            hoveredOverlapCount = max(0, hits.count - 1)
        } else if hoveredID != nil, networks.contains(where: { $0.id == hoveredID }) {
            hoveredID = nil
            hoveredOverlapCount = 0
        }
    }

    private func handleClick(at location: CGPoint, labels: [IdentifiedLabel], plot: CGRect) {
        if let label = SpectrumGeometry.labelHitTest(at: location, labels: labels.map(\.placed)) {
            selection = label.id
            lastClickHits = [label.id]
            return
        }
        let hits = SpectrumGeometry.hitTest(at: location, networks: networks, band: band, plot: plot)
        if let next = SpectrumGeometry.nextSelection(
            current: selection,
            hits: hits,
            previousHits: lastClickHits
        ) {
            selection = next
        }
        lastClickHits = hits.map(\.networkID)
    }

    private func setHover(id: String) {
        hoveredID = id
        if let network = networks.first(where: { $0.id == id }) {
            hoveredOverlapCount = networks.filter { $0.channel == network.channel && $0.id != id }.count
        } else {
            hoveredOverlapCount = 0
        }
    }

    private func rank(_ network: WiFiNetwork) -> Int {
        if network.id == hoveredID { return 3 }
        if network.id == selected?.id { return 2 }
        return 1
    }

    private func labelRank(_ id: String) -> Int {
        if id == hoveredID { return 3 }
        if id == selected?.id { return 2 }
        return 1
    }

    private func labelColor(for id: String) -> Color {
        networks.first(where: { $0.id == id })?.accentColor ?? .primary
    }

    private func placedLabels(plot: CGRect, bounds: CGRect) -> [IdentifiedLabel] {
        let visibleLabels = SpectrumGeometry.networksForLabels(
            from: labelNetworks.isEmpty ? networks : labelNetworks,
            limit: 20
        )
        let candidates: [SpectrumLabelCandidate] = visibleLabels.compactMap { network in
            guard networks.contains(where: { $0.id == network.id }) else { return nil }
            return labelCandidate(for: network, plot: plot)
        }

        var placed = SpectrumGeometry.placeLabels(candidates, in: bounds.insetBy(dx: 4, dy: 4)).map {
            IdentifiedLabel(id: $0.id, text: $0.text, frame: $0.frame, anchor: $0.anchor)
        }

        if let hoveredID,
           !placed.contains(where: { $0.id == hoveredID }),
           let network = networks.first(where: { $0.id == hoveredID }) {
            placed.append(temporaryLabel(for: network, plot: plot, bounds: bounds, existing: placed))
        }

        return placed
    }

    private func labelCandidate(for network: WiFiNetwork, plot: CGRect) -> SpectrumLabelCandidate {
        SpectrumLabelCandidate(
            id: network.id,
            text: network.displayName,
            anchor: SpectrumGeometry.plotPoint(
                channel: Double(network.channel),
                percent: Double(network.signalPercent),
                band: band,
                plot: plot
            ),
            size: SpectrumGeometry.estimatedLabelSize(for: network.displayName),
            priority: SpectrumGeometry.labelPriority(for: network)
        )
    }

    private func temporaryLabel(
        for network: WiFiNetwork,
        plot: CGRect,
        bounds: CGRect,
        existing: [IdentifiedLabel]
    ) -> IdentifiedLabel {
        let candidate = labelCandidate(for: network, plot: plot)
        let size = candidate.size
        var frame = CGRect(
            x: candidate.anchor.x - size.width / 2,
            y: candidate.anchor.y - size.height - 10,
            width: size.width,
            height: size.height
        )
        frame.origin.x = min(max(frame.origin.x, bounds.minX + 4), bounds.maxX - frame.width - 4)
        frame.origin.y = min(max(frame.origin.y, bounds.minY + 4), bounds.maxY - frame.height - 4)

        // Keep the temporary hover label readable without moving any frozen label.
        if existing.contains(where: { $0.frame.insetBy(dx: -4, dy: -3).intersects(frame) }) {
            frame.origin.y = min(bounds.maxY - frame.height - 4, frame.maxY + 8)
        }

        return IdentifiedLabel(id: network.id, text: network.displayName, frame: frame, anchor: candidate.anchor)
    }

    private func drawLeader(_ label: IdentifiedLabel, context: GraphicsContext) {
        var path = Path()
        path.move(to: label.anchor)
        path.addLine(to: CGPoint(x: label.frame.midX, y: label.frame.maxY))
        context.stroke(
            path,
            with: .color(labelColor(for: label.id).opacity(label.id == focusID || !isFocusing ? 0.55 : 0.18)),
            style: StrokeStyle(lineWidth: 1, lineCap: .round)
        )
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
        let opacity = dimmed ? 0.22 : (isActive ? 1.0 : 0.92)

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
    let anchor: CGPoint

    var isDisplaced: Bool {
        hypot(frame.midX - anchor.x, frame.midY - anchor.y) > 16
    }

    var placed: SpectrumPlacedLabel {
        SpectrumPlacedLabel(id: id, text: text, frame: frame, anchor: anchor)
    }
}

private struct SpectrumHoverHUD: View {
    let network: WiFiNetwork
    let overlapCount: Int

    var body: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(network.accentColor)
                .frame(width: 7, height: 7)
            Text(network.displayName)
                .font(.caption.weight(.semibold))
                .italic(network.isHidden)
            Text(network.bssidDisplay)
                .font(.system(.caption2, design: .monospaced))
                .foregroundStyle(.secondary)
            Text("\(network.signalPercent)% · \(network.rssi) dBm · Ch \(network.channel) · \(network.widthMHz) MHz")
                .font(.caption2)
                .foregroundStyle(.secondary)
            if overlapCount > 0 {
                Text("+\(overlapCount) at this channel")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(.regularMaterial, in: Capsule())
        .overlay(
            Capsule()
                .strokeBorder(network.accentColor.opacity(0.45), lineWidth: 1)
        )
        .allowsHitTesting(false)
    }
}
