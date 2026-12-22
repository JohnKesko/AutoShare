import SwiftUI
import UniformTypeIdentifiers

// AutoShare in the Share menu. The files are shared directly from here,
// so the user never has to leave the app they are in.
@objc(ShareViewController)
final class ShareViewController: UIViewController {
    private let server = FileServer()

    override func viewDidLoad() {
        super.viewDidLoad()
        let content = ShareMenuView(server: server, done: { [weak self] in self?.finish() })
        let host = UIHostingController(rootView: content)
        addChild(host)
        host.view.frame = view.bounds
        host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(host.view)
        host.didMove(toParent: self)

        Task { @MainActor in
            TemporaryFiles.removeAll()
            let files = await readFiles()
            server.share(files)
            if files.isEmpty {
                server.message = "These items can't be sent."
            }
        }
    }

    private func finish() {
        server.pause()
        server.stop()
        TemporaryFiles.removeAll()
        extensionContext?.completeRequest(returningItems: nil)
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
        // Skip plain links. We want the file itself.
        let fileType = attachment.registeredTypeIdentifiers.first { name in
            guard let type = UTType(name) else { return false }
            return (type.conforms(to: .data) || type.conforms(to: .directory)) && !type.conforms(to: .url)
        }
        guard let fileType else { return nil }

        return await withCheckedContinuation { continuation in
            _ = attachment.loadFileRepresentation(forTypeIdentifier: fileType) { file, _ in
                // The file disappears when this block ends, so copy it now.
                let copy = file.flatMap { try? TemporaryFiles.copy($0) }
                continuation.resume(returning: copy)
            }
        }
    }
}

struct ShareMenuView: View {
    @ObservedObject var server: FileServer
    let done: () -> Void

    var body: some View {
        NavigationStack {
            Group {
                if !server.items.isEmpty {
                    SharingDetails(server: server)
                } else if server.message.isEmpty {
                    ProgressView("Preparing items")
                } else {
                    Text(server.message)
                }
            }
            .navigationTitle("AutoShare")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done", action: done)
                }
            }
        }
        .modifier(BrandTint())
    }
}
