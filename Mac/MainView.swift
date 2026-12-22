import SwiftUI

struct MainView: View {
    @ObservedObject var server: FileServer
    @ObservedObject var updater: Updater
    let chooseFiles: () -> Void
    let send: ([URL]) -> Void
    let installUpdate: () -> Void

    @State private var isDraggingOver = false

    var body: some View {
        VStack(spacing: 0) {
            if server.items.isEmpty {
                dropArea
            } else {
                SharingDetails(server: server)
            }
            Divider()
            bottomBar
        }
        .frame(width: 480, height: server.items.isEmpty ? 250 : 620)
        .tint(.brand)
        .dropDestination(for: URL.self) { files, _ in
            guard !server.isDownloading else { return false }
            send(files)
            return true
        } isTargeted: { isDraggingOver = $0 }
    }

    private var dropArea: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("New share").font(.title3.weight(.semibold))
            Text("Drop files or folders in this window, or choose them. Any computer on the same network can download them with the access code.")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Button("Choose…", action: chooseFiles)
                .buttonStyle(.borderedProminent)
                .padding(.top, 10)
            if !server.message.isEmpty {
                Text(server.message).padding(.top, 10)
            }
            Spacer()
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(isDraggingOver ? Color.brand.opacity(0.12) : .clear)
    }

    private var bottomBar: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("Files are sent directly over your local network, without encryption.")
                Text("Version \(AppVersion.number)")
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            Spacer()
            if !server.items.isEmpty {
                Button("Stop Sharing") { server.stop() }
            } else if updater.isInstalling {
                ProgressView().controlSize(.small)
                Text("Updating…")
            } else if let version = updater.newVersion {
                Button("Update to \(version)", action: installUpdate)
            } else if updater.wasJustUpdated {
                Label("Updated to \(AppVersion.number)", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green)
            }
        }
        .padding(.horizontal, 16)
        .frame(height: 44)
    }
}
