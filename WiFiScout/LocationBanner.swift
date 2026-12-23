import SwiftUI

struct LocationBanner: View {
    @EnvironmentObject private var location: LocationAuthorizer

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            Image(systemName: "location.slash")
                .foregroundStyle(.orange)
            VStack(alignment: .leading, spacing: 2) {
                Text("Location Services needed")
                    .font(.caption.weight(.semibold))
                Text(location.statusLabel)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if location.status == .notDetermined {
                Button("Allow Location Access") {
                    location.requestAccess()
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
            } else {
                Button("Open Location Settings") {
                    location.openSystemSettings()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                Button("Try Again") {
                    location.requestAccess()
                }
                .controlSize(.small)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color.orange.opacity(0.12))
    }
}
