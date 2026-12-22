import SwiftUI

@main
struct AutoShareApp: App {
    @StateObject private var server = FileServer()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            HomeView(server: server).modifier(BrandTint())
        }
        .onChange(of: scenePhase) {
            if scenePhase == .background {
                server.pause()
            } else if scenePhase == .active {
                server.resume()
            }
        }
        .onChange(of: server.items.isEmpty) {
            // Keep the screen on while sharing, since sharing stops when the iPhone locks.
            UIApplication.shared.isIdleTimerDisabled = !server.items.isEmpty
        }
    }
}
