import AppKit

// Adds AutoShare to the Share menu, next to AirDrop.
// It only passes the files on to the AutoShare app.
@objc(ShareViewController)
final class ShareViewController: NSViewController {
    override func loadView() {
        view = NSView(frame: NSRect(x: 0, y: 0, width: 1, height: 1))
    }

    override func viewDidAppear() {
        super.viewDidAppear()
        Task { @MainActor in
            let files = await readFiles()
            await openInAutoShare(files)
            extensionContext?.completeRequest(returningItems: nil)
        }
    }

    private func readFiles() async -> [URL] {
        var files: [URL] = []
        let items = extensionContext?.inputItems as? [NSExtensionItem] ?? []
        for item in items {
            for attachment in item.attachments ?? [] {
                if let file = await readFile(from: attachment) {
                    files.append(file)
                }
            }
        }
        return files
    }

    private func readFile(from attachment: NSItemProvider) async -> URL? {
        await withCheckedContinuation { continuation in
            _ = attachment.loadObject(ofClass: URL.self) { file, _ in
                continuation.resume(returning: file)
            }
        }
    }

    private func openInAutoShare(_ files: [URL]) async {
        guard !files.isEmpty else { return }
        // This extension is inside AutoShare.app/Contents/PlugIns.
        let app = Bundle.main.bundleURL
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        do {
            _ = try await NSWorkspace.shared.open(files, withApplicationAt: app, configuration: NSWorkspace.OpenConfiguration())
        } catch {
            NSLog("AutoShare couldn't open the files: \(error)")
        }
    }
}
