import SwiftUI

@main
struct AutoShareApp: App {
    @NSApplicationDelegateAdaptor private var appDelegate: AppDelegate

    var body: some Scene {
        MenuBarExtra("AutoShare", systemImage: "paperplane") {
            MenuBarItems(server: appDelegate.server, appDelegate: appDelegate)
        }
    }
}

struct MenuBarItems: View {
    @ObservedObject var server: FileServer
    let appDelegate: AppDelegate

    var body: some View {
        Button("Send Files or Folders…") { appDelegate.chooseFiles() }
        Button("Show AutoShare") { appDelegate.showWindow() }

        if !server.items.isEmpty {
            Divider()
            Text("Access code: \(server.code)")
            Button("Stop Sharing") { server.stop() }
        }

        Divider()
        Button("Quit AutoShare") { NSApp.terminate(nil) }
    }
}
