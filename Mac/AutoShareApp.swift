import SwiftUI

@main
struct AutoShareApp: App {
    @NSApplicationDelegateAdaptor private var appDelegate: AppDelegate

    var body: some Scene {
        MenuBarExtra("AutoShare", systemImage: "paperplane") {
            MenuBarItems(server: appDelegate.server, updater: appDelegate.updater, appDelegate: appDelegate)
        }
    }
}

struct MenuBarItems: View {
    @ObservedObject var server: FileServer
    @ObservedObject var updater: Updater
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
        Text("Version \(AppVersion.number)")
        if updater.isInstalling {
            Text("Updating…")
        } else if let version = updater.newVersion {
            Button("Update to \(version)…") { appDelegate.installUpdate() }
        } else {
            Button("Check for Updates…") { appDelegate.checkForUpdates() }
        }
        Divider()
        Button("Quit AutoShare") { NSApp.terminate(nil) }
    }
}
