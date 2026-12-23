import AppKit
import SwiftUI

struct NetworkTableView: View {
    let networks: [WiFiNetwork]
    @Binding var selection: WiFiNetwork.ID?
    @Binding var sortOrder: [KeyPathComparator<WiFiNetwork>]

    var body: some View {
        Table(networks, selection: $selection, sortOrder: $sortOrder) {
            TableColumn("") { network in
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .fill(network.accentColor)
                    .frame(width: 4, height: 18)
                    .padding(.leading, 2)
            }
            .width(12)

            TableColumn("BSSID", value: \.bssid) { network in
                Text(network.bssidDisplay)
                    .font(.system(.body, design: .monospaced))
                    .foregroundStyle(network.isConnected ? Color.accentColor : .primary)
            }
            .width(min: 140, ideal: 156)

            TableColumn("Network Name", value: \.displayName) { network in
                HStack(spacing: 6) {
                    Text(network.displayName)
                        .italic(network.isHidden)
                        .foregroundStyle(network.isHidden ? .secondary : .primary)
                    if network.isConnected {
                        Text("Connected")
                            .font(.caption2.weight(.semibold))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1)
                            .background(Color.accentColor.opacity(0.16), in: Capsule())
                    }
                }
            }
            .width(min: 130, ideal: 170)

            TableColumn("Security", value: \.security.label) { network in
                Label(network.security.label, systemImage: network.security.symbolName)
                    .labelStyle(.titleAndIcon)
                    .foregroundStyle(.secondary)
            }
            .width(min: 80, ideal: 96)

            TableColumn("Vendor", value: \.vendorDisplay) { network in
                Text(network.vendorDisplay)
                    .foregroundStyle(network.vendorDisplay == "—" ? .tertiary : .primary)
            }
            .width(min: 120, ideal: 170)

            TableColumn("Signal", value: \.rssi) { network in
                SignalCell(network: network)
            }
            .width(min: 150, ideal: 180)

            TableColumn("Channel", value: \.channel) { network in
                Text("\(network.channel)")
                    .monospacedDigit()
            }
            .width(min: 60, ideal: 70)

            TableColumn("Width / Band", value: \.widthMHz) { network in
                Text(network.widthBandLabel)
                    .foregroundStyle(.secondary)
            }
            .width(min: 110, ideal: 130)
        }
        .tableStyle(.inset(alternatesRowBackgrounds: true))
        .background(TableSelectionScroller(selection: selection, rowIDs: networks.map(\.id)))
    }
}

private struct TableSelectionScroller: NSViewRepresentable {
    let selection: WiFiNetwork.ID?
    let rowIDs: [WiFiNetwork.ID]

    func makeNSView(context: Context) -> NSView {
        NSView()
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        guard let selection, let index = rowIDs.firstIndex(of: selection) else { return }
        DispatchQueue.main.async {
            guard let table = findTableView(from: nsView) else { return }
            if index < table.numberOfRows {
                table.scrollRowToVisible(index)
            }
        }
    }

    private func findTableView(from view: NSView) -> NSTableView? {
        var current: NSView? = view
        while let node = current {
            if let table = node as? NSTableView {
                return table
            }
            if let table = firstTableView(in: node) {
                return table
            }
            current = node.superview
        }
        return nil
    }

    private func firstTableView(in view: NSView) -> NSTableView? {
        if let table = view as? NSTableView {
            return table
        }
        for subview in view.subviews {
            if let table = firstTableView(in: subview) {
                return table
            }
        }
        return nil
    }
}

struct SignalCell: View {
    let network: WiFiNetwork

    var body: some View {
        HStack(spacing: 8) {
            Text("\(network.signalPercent)%")
                .monospacedDigit()
                .frame(width: 38, alignment: .trailing)
            SignalBar(percent: network.signalPercent, color: network.accentColor)
            Text("\(network.rssi) dBm")
                .font(.caption)
                .foregroundStyle(.secondary)
                .monospacedDigit()
                .frame(width: 58, alignment: .leading)
        }
    }
}

struct SignalBar: View {
    let percent: Int
    let color: Color

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.primary.opacity(0.08))
                Capsule()
                    .fill(color.gradient)
                    .frame(width: max(4, proxy.size.width * CGFloat(percent) / 100.0))
            }
        }
        .frame(width: 54, height: 7)
    }
}
