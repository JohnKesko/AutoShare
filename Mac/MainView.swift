import SwiftUI

struct MainView: View {
    @ObservedObject var server: FileServer
    let chooseFiles: () -> Void
    let send: ([URL]) -> Void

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
        .frame(width: 480, height: server.items.isEmpty ? 220 : 460)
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
            Text("Files are sent directly over your local network, without encryption.")
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer()
            if !server.items.isEmpty {
                Button("Stop Sharing") { server.stop() }
            }
        }
        .padding(.horizontal, 16)
        .frame(height: 44)
    }
}
