import AppKit
import CoreLocation
import Foundation

@MainActor
final class LocationAuthorizer: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published private(set) var status: CLAuthorizationStatus

    private let manager = CLLocationManager()

    override init() {
        status = manager.authorizationStatus
        super.init()
        manager.delegate = self
    }

    var isAuthorized: Bool {
        switch status {
        case .authorizedAlways, .authorizedWhenInUse:
            return true
        default:
            return false
        }
    }

    var needsPrompt: Bool {
        !isAuthorized
    }

    var statusLabel: String {
        switch status {
        case .notDetermined:
            return "Location Services permission is needed to show Wi-Fi names and BSSIDs."
        case .denied, .restricted:
            return "Location Services is off for WiFi Scout. Enable it to reveal SSIDs and BSSIDs."
        case .authorizedAlways, .authorizedWhenInUse:
            return "Location Services authorized."
        @unknown default:
            return "Location Services status is unknown."
        }
    }

    func requestAccess() {
        manager.requestWhenInUseAuthorization()
        status = manager.authorizationStatus
    }

    func openSystemSettings() {
        let candidates = [
            "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Privacy_LocationServices",
            "x-apple.systempreferences:com.apple.preference.security?Privacy_LocationServices"
        ]
        for candidate in candidates {
            if let url = URL(string: candidate), NSWorkspace.shared.open(url) {
                return
            }
        }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let newStatus = manager.authorizationStatus
        Task { @MainActor in
            self.status = newStatus
        }
    }
}
