import CoreGraphics
import Foundation

struct SpectrumCurveSample: Equatable {
    let channel: Double
    let percent: Double
}

struct SpectrumHit: Equatable {
    let networkID: String
    let distance: Double
    let signalPercent: Int
}

struct SpectrumLabelCandidate: Equatable {
    let id: String
    let text: String
    let anchor: CGPoint
    let size: CGSize
    let priority: Int
}

struct SpectrumPlacedLabel: Equatable {
    let id: String
    let text: String
    let frame: CGRect
    let anchor: CGPoint

    var isDisplaced: Bool {
        hypot(frame.midX - anchor.x, frame.midY - anchor.y) > 16
    }
}

enum SpectrumGeometry {
    static func xDomain(for band: SpectrumBand) -> ClosedRange<Double> {
        switch band {
        case .ghz24, .combined:
            // Extra room so 20 MHz curves on channels 1 and 13 are fully visible.
            return -2...16
        case .ghz5:
            // 80/160 MHz curves on the lowest and highest 5 GHz channels need side padding.
            return 24...177
        }
    }

    static func tickChannels(for band: SpectrumBand) -> [Int] {
        switch band {
        case .ghz24, .combined:
            return [1, 3, 6, 9, 11, 13]
        case .ghz5:
            return [36, 48, 64, 100, 116, 132, 149, 165]
        }
    }

    static func halfSpan(for network: WiFiNetwork) -> Double {
        ChannelMath.occupiedChannelSpan(widthMHz: network.widthMHz, band: network.band) / 2.0
    }

    static func percent(on network: WiFiNetwork, atChannel channel: Double) -> Double {
        let half = halfSpan(for: network)
        let distance = abs(channel - Double(network.channel)) / max(half, 0.1)
        guard distance <= 1 else { return 0 }
        let envelope = max(0, 1 - pow(distance, 1.7))
        let raised = sin(envelope * .pi / 2)
        return Double(network.signalPercent) * raised
    }

    static func samples(for network: WiFiNetwork, band: SpectrumBand, steps: Int = 36) -> [SpectrumCurveSample] {
        let domain = xDomain(for: band)
        let half = halfSpan(for: network)
        let center = Double(network.channel)
        let start = max(domain.lowerBound, center - half)
        let end = min(domain.upperBound, center + half)
        guard end > start else { return [] }
        return (0...steps).map { step in
            let t = Double(step) / Double(steps)
            let channel = start + (end - start) * t
            return SpectrumCurveSample(channel: channel, percent: percent(on: network, atChannel: channel))
        }
    }

    static func plotRect(in size: CGSize, showsYAxis: Bool = true) -> CGRect {
        let left: CGFloat = showsYAxis ? 42 : 10
        return CGRect(x: left, y: 46, width: max(10, size.width - left - 12), height: max(10, size.height - 70))
    }

    static func networksForLabels(
        from networks: [WiFiNetwork],
        limit: Int = 20
    ) -> [WiFiNetwork] {
        Array(
            networks.sorted { lhs, rhs in
                if lhs.signalPercent != rhs.signalPercent {
                    return lhs.signalPercent > rhs.signalPercent
                }
                return lhs.bssid < rhs.bssid
            }
            .prefix(limit)
        )
    }

    static func labelPriority(for network: WiFiNetwork) -> Int {
        network.signalPercent
    }

    static func stickyHoverID(current: String?, hits: [SpectrumHit], stickiness: Double = 6) -> String? {
        guard let first = hits.first else { return nil }
        guard let current, let currentHit = hits.first(where: { $0.networkID == current }) else {
            return first.networkID
        }
        if first.networkID == current {
            return current
        }
        if currentHit.distance - first.distance < stickiness {
            return current
        }
        return first.networkID
    }

    static func plotPoint(channel: Double, percent: Double, band: SpectrumBand, plot: CGRect) -> CGPoint {
        let domain = xDomain(for: band)
        let xRatio = (channel - domain.lowerBound) / (domain.upperBound - domain.lowerBound)
        let yRatio = percent / 100.0
        return CGPoint(
            x: plot.minX + CGFloat(xRatio) * plot.width,
            y: plot.maxY - CGFloat(yRatio) * plot.height
        )
    }

    static func channelAndPercent(at point: CGPoint, band: SpectrumBand, plot: CGRect) -> (channel: Double, percent: Double) {
        let domain = xDomain(for: band)
        let xRatio = Double((point.x - plot.minX) / max(plot.width, 1))
        let yRatio = Double((plot.maxY - point.y) / max(plot.height, 1))
        let channel = domain.lowerBound + xRatio * (domain.upperBound - domain.lowerBound)
        let percent = min(max(yRatio * 100.0, 0), 100)
        return (channel, percent)
    }

    static func labelHitTest(at point: CGPoint, labels: [SpectrumPlacedLabel]) -> SpectrumPlacedLabel? {
        labels.reversed().first { $0.frame.insetBy(dx: -10, dy: -8).contains(point) }
    }

    static func hitTest(
        at point: CGPoint,
        networks: [WiFiNetwork],
        band: SpectrumBand,
        plot: CGRect,
        strokeTolerance: CGFloat = 10
    ) -> [SpectrumHit] {
        guard plot.insetBy(dx: -8, dy: -28).contains(point) else { return [] }
        let cursor = channelAndPercent(at: point, band: band, plot: plot)
        var hits: [SpectrumHit] = []

        for network in networks {
            let curvePercent = percent(on: network, atChannel: cursor.channel)
            guard curvePercent > 0.5 else { continue }
            let curvePoint = plotPoint(channel: cursor.channel, percent: curvePercent, band: band, plot: plot)
            let distance = abs(curvePoint.y - point.y)
            let underCurve = point.y >= curvePoint.y - 1 && cursor.percent <= curvePercent + 2
            let nearPeak = abs(cursor.channel - Double(network.channel)) <= 0.85
                && abs(cursor.percent - Double(network.signalPercent)) <= 28
            if distance <= strokeTolerance || underCurve || nearPeak {
                hits.append(
                    SpectrumHit(
                        networkID: network.id,
                        distance: Double(distance),
                        signalPercent: network.signalPercent
                    )
                )
            }
        }

        return hits.sorted { lhs, rhs in
            if abs(lhs.distance - rhs.distance) > 1.5 {
                return lhs.distance < rhs.distance
            }
            if lhs.signalPercent != rhs.signalPercent {
                return lhs.signalPercent > rhs.signalPercent
            }
            return lhs.networkID < rhs.networkID
        }
    }

    static func nextSelection(current: String?, hits: [SpectrumHit], previousHits: [String]) -> String? {
        let ids = hits.map(\.networkID)
        guard !ids.isEmpty else { return current }
        if ids == previousHits, let current, let index = ids.firstIndex(of: current) {
            return ids[(index + 1) % ids.count]
        }
        return ids.first
    }

    static func placeLabels(
        _ candidates: [SpectrumLabelCandidate],
        in bounds: CGRect,
        spacing: CGFloat = 4
    ) -> [SpectrumPlacedLabel] {
        let ordered = candidates.sorted { lhs, rhs in
            if lhs.priority != rhs.priority {
                return lhs.priority > rhs.priority
            }
            return lhs.id < rhs.id
        }
        // Placement order is part of the frozen layout: callers must pass a
        // hover-independent priority so labels do not jump while the mouse moves.

        var placed: [SpectrumPlacedLabel] = []
        var offsets: [(CGFloat, CGFloat)] = [(0, 0)]
        for step in 1...10 {
            let dy = CGFloat(step) * 20
            offsets.append((0, -dy))
            offsets.append((-28, -dy))
            offsets.append((28, -dy))
            offsets.append((-52, -dy + 6))
            offsets.append((52, -dy + 6))
            offsets.append((-74, -dy))
            offsets.append((74, -dy))
        }
        for step in 1...5 {
            let dy = CGFloat(step) * 20
            offsets.append((0, dy))
            offsets.append((-28, dy))
            offsets.append((28, dy))
            offsets.append((-52, dy))
            offsets.append((52, dy))
        }

        for candidate in ordered {
            var chosen: CGRect?
            for offset in offsets {
                var frame = CGRect(
                    x: candidate.anchor.x - candidate.size.width / 2 + offset.0,
                    y: candidate.anchor.y - candidate.size.height - 8 + offset.1,
                    width: candidate.size.width,
                    height: candidate.size.height
                )
                frame.origin.x = min(max(frame.origin.x, bounds.minX + 2), bounds.maxX - frame.width - 2)
                frame.origin.y = min(max(frame.origin.y, bounds.minY + 2), bounds.maxY - frame.height - 2)
                let inflated = frame.insetBy(dx: -spacing, dy: -3)
                if !placed.contains(where: { overlaps($0.frame, inflated) }) {
                    chosen = frame
                    break
                }
            }

            if let chosen {
                placed.append(SpectrumPlacedLabel(id: candidate.id, text: candidate.text, frame: chosen, anchor: candidate.anchor))
            } else if candidate.priority >= 100 {
                var frame = CGRect(
                    x: candidate.anchor.x - candidate.size.width / 2,
                    y: max(bounds.minY + 2, candidate.anchor.y - candidate.size.height - 28),
                    width: candidate.size.width,
                    height: candidate.size.height
                )
                frame.origin.x = min(max(frame.origin.x, bounds.minX + 2), bounds.maxX - frame.width - 2)
                placed.append(SpectrumPlacedLabel(id: candidate.id, text: candidate.text, frame: frame, anchor: candidate.anchor))
            }
        }

        return placed
    }

    static func estimatedLabelSize(for text: String) -> CGSize {
        let width = min(max(CGFloat(text.count) * 7.8 + 20, 56), 148)
        return CGSize(width: width, height: 20)
    }

    private static func overlaps(_ lhs: CGRect, _ rhs: CGRect) -> Bool {
        lhs.insetBy(dx: -2, dy: -2).intersects(rhs)
    }
}
