import SwiftUI

@main
struct WiFiScoutApp: App {
    @StateObject private var scanner = WiFiScanner()
    @StateObject private var location = LocationAuthorizer()

    var body: some Scene {
        WindowGroup("WiFi Scout") {
            ContentView()
                .environmentObject(scanner)
                .environmentObject(location)
                .frame(minWidth: 980, minHeight: 640)
        }
        .defaultSize(width: 1220, height: 760)
        .windowToolbarStyle(.unified)
        .commands {
            CommandMenu("Scan") {
                Button(scanner.isScanning ? "Stop Scanning" : "Start Scanning") {
                    if scanner.isScanning {
                        scanner.stop()
                    } else {
                        scanner.start()
                    }
                }
                .keyboardShortcut("r", modifiers: [.command])

                Button("Scan Once") {
                    scanner.scanOnce()
                }
                .keyboardShortcut("r", modifiers: [.command, .shift])

                Divider()

                Toggle("Demo Mode", isOn: Binding(
                    get: { scanner.demoMode },
                    set: { newValue in
                        if newValue != scanner.demoMode {
                            scanner.toggleDemoMode()
                        }
                    }
                ))
                .keyboardShortcut("d", modifiers: [.command, .shift])
            }
        }
    }
}
