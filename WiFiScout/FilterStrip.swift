import SwiftUI

struct FilterStrip: View {
    @Binding var filters: NetworkFilters

    var body: some View {
        HStack(spacing: 8) {
            ForEach(BandFilter.allCases) { filter in
                Button(filter.rawValue) {
                    filters.bandFilter = filter
                }
                .buttonStyle(FilterChipStyle(selected: filters.bandFilter == filter))
            }

            Spacer(minLength: 8)

            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField("Filter", text: $filters.searchText)
                    .textFieldStyle(.plain)
                if !filters.searchText.isEmpty {
                    Button {
                        filters.searchText = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(.quaternary.opacity(0.6), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
            .frame(maxWidth: 220)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.bar)
    }
}

struct FilterChipStyle: ButtonStyle {
    let selected: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.caption.weight(selected ? .semibold : .regular))
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(
                selected ? Color.accentColor.opacity(0.18) : Color.primary.opacity(configuration.isPressed ? 0.08 : 0.04),
                in: Capsule()
            )
            .overlay(
                Capsule()
                    .strokeBorder(selected ? Color.accentColor.opacity(0.45) : Color.primary.opacity(0.08), lineWidth: 1)
            )
    }
}
