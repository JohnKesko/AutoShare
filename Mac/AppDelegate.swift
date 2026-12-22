import AppKit
import SwiftUI

// Every way to send a file ends up here: the window, the menu bar,
// the right-click menu and the Share menu.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let server = FileServer()
    lazy var updater = Updater()
    private var window: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.servicesProvider = self
        updater.checkEveryDay()
        showWindow()
    }

    // The app was opened again while already running.
    func applicationShouldHandleReopen(_ app: NSApplication, hasVisibleWindows: Bool) -> Bool {
        showWindow()
        return false
    }

    // Files from the Share menu.
    func application(_ application: NSApplication, open files: [URL]) {
        send(files)
    }

    // Files from the right-click menu. The name must match NSMessage in Info.plist.
    @objc func sendFiles(_ pasteboard: NSPasteboard, userData: String, error: AutoreleasingUnsafeMutablePointer<NSString>) {
        let files = pasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true])
        send(files as? [URL] ?? [])
    }

    func chooseFiles() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = true
        panel.prompt = "Send"
        NSApp.activate()
        if panel.runModal() == .OK {
            send(panel.urls)
        }
    }

    func send(_ files: [URL]) {
        server.share(files)
        showWindow()
    }

    // MARK: Updates

    func checkForUpdates() {
        Task {
            do {
                try await updater.check()
                if updater.newVersion == nil {
                    showMessage("AutoShare is up to date", "You have version \(AppVersion.number).")
                } else {
                    installUpdate()
                }
            } catch {
                showMessage("Couldn't check for updates", error.localizedDescription)
            }
        }
    }

    func installUpdate() {
        guard server.items.isEmpty else {
            showMessage("AutoShare is sharing right now", "Stop sharing, then update.")
            return
        }
        Task {
            do {
                try await updater.install()
                // Something may have been shared while the update was downloading.
                if server.items.isEmpty {
                    updater.restart()
                } else {
                    showMessage("The update is installed", "It starts the next time you open AutoShare.")
                }
            } catch {
                showMessage("Couldn't update AutoShare", error.localizedDescription)
            }
        }
    }

    private func showMessage(_ title: String, _ text: String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = text
        NSApp.activate()
        alert.runModal()
    }

    // MARK: The window

    func showWindow() {
        if window == nil {
            let content = MainView(server: server, updater: updater, chooseFiles: chooseFiles, send: send, installUpdate: installUpdate)
            let newWindow = NSWindow(contentViewController: NSHostingController(rootView: content))
            newWindow.title = "AutoShare"
            newWindow.styleMask = [.titled, .closable, .miniaturizable]
            newWindow.isReleasedWhenClosed = false
            newWindow.center()
            window = newWindow
        }
        NSApp.activate()
        window?.makeKeyAndOrderFront(nil)
    }
}
