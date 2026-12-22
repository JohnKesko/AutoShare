import AppKit
import SwiftUI

// Every way to send a file ends up here: the window, the menu bar,
// the right-click menu and the Share menu.
final class AppDelegate: NSObject, NSApplicationDelegate {
    let server = FileServer()
    private var window: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.servicesProvider = self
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

    func showWindow() {
        if window == nil {
            let content = MainView(server: server, chooseFiles: chooseFiles, send: send)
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
