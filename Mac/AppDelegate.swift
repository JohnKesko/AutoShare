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
        if AppLocation.needsMove() {
            offerToMove()
        }
        updater.checkEveryDay()
        noticeUpdate()
        // The app starts quietly in the menu bar. The window only shows that an update is done.
        if updater.wasJustUpdated {
            showWindow()
        }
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
        updater.wasJustUpdated = false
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
        if AppLocation.needsMove() {
            offerToMove()
            return
        }
        guard server.items.isEmpty else {
            showMessage("AutoShare is sharing right now", "Stop sharing, then update.")
            return
        }
        guard userWantsUpdate() else { return }
        showWindow()    // Shows that the update is in progress.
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

    private func userWantsUpdate() -> Bool {
        let alert = NSAlert()
        alert.messageText = "Update to version \(updater.newVersion ?? "")?"
        alert.informativeText = "You have version \(AppVersion.number). AutoShare closes and opens again when the update is installed. It takes a few seconds."
        alert.addButton(withTitle: "Update and Restart")
        alert.addButton(withTitle: "Not Now")
        NSApp.activate()
        return alert.runModal() == .alertFirstButtonReturn
    }

    // The version is saved at every start, so we can see when it has changed.
    private func noticeUpdate() {
        let lastVersion = UserDefaults.standard.string(forKey: "lastVersion")
        if let lastVersion, lastVersion != AppVersion.number {
            updater.wasJustUpdated = true
        }
        UserDefaults.standard.set(AppVersion.number, forKey: "lastVersion")
    }

    // Moves this app to the Applications folder, or opens the one that is already there.
    private func offerToMove() {
        let alert = NSAlert()
        alert.messageText = "Open AutoShare from the Applications folder?"
        alert.informativeText = "This copy was opened from Downloads and can't update itself. AutoShare will be put in Applications if it isn't there, and opened again."
        alert.addButton(withTitle: "Open from Applications")
        alert.addButton(withTitle: "Not Now")
        NSApp.activate()
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        do {
            updater.restart(opening: try AppLocation.moveToApplications())
        } catch {
            showMessage("Couldn't move AutoShare", error.localizedDescription)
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
