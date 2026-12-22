import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

struct HomeView: View {
    @ObservedObject var server: FileServer
    @State private var photos: [PhotosPickerItem] = []
    @State private var isChoosing = false
    @State private var choosingType = UTType.data
    @State private var isPreparing = false
    @State private var problem = ""

    var body: some View {
        NavigationStack {
            Group {
                if isPreparing {
                    ProgressView("Preparing items").frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if server.items.isEmpty {
                    startView
                } else {
                    SharingDetails(server: server)
                        .toolbar { Button("Stop", role: .destructive) { stop() } }
                }
            }
            .navigationTitle("AutoShare")
            .navigationBarTitleDisplayMode(.inline)
        }
        .fileImporter(isPresented: $isChoosing, allowedContentTypes: [choosingType], allowsMultipleSelection: true) { result in
            if let files = try? result.get() {
                Task { await shareFiles(files) }
            }
        }
        .onChange(of: photos) {
            guard !photos.isEmpty else { return }
            let chosen = photos
            photos = []
            Task { await sharePhotos(chosen) }
        }
    }

    private var startView: some View {
        Form {
            Section {
                // "compatible" gives picture and video formats that also open on Windows.
                PhotosPicker(selection: $photos, matching: .any(of: [.images, .videos]), preferredItemEncoding: .compatible) {
                    SourceRow(icon: "photo", title: "Photos and videos", detail: "From the photo library")
                }
                Button { choose(.data) } label: {
                    SourceRow(icon: "doc", title: "Files", detail: "One or more files")
                }
                Button { choose(.folder) } label: {
                    SourceRow(icon: "folder", title: "Folder", detail: "Everything inside, sent as a zip file")
                }
            } header: {
                Text("New share")
            } footer: {
                Text("Any device on the same network, or on your Personal Hotspot, can download the items with an access code.")
            }

            Section("Network") {
                // Looks again every other second, because the network can change.
                TimelineView(.periodic(from: .now, by: 2)) { _ in
                    LabeledContent("Address", value: LocalNetwork.addresses().first ?? "Not connected")
                }
                LabeledContent("Encryption", value: "Off")
            }

            Section("About") {
                LabeledContent("Version", value: AppVersion.number)
            }

            let text = problem.isEmpty ? server.message : problem
            if !text.isEmpty {
                Section { Text(text) }
            }
        }
    }

    private func choose(_ type: UTType) {
        choosingType = type
        isChoosing = true
    }

    private func shareFiles(_ files: [URL]) async {
        problem = ""
        isPreparing = true
        defer { isPreparing = false }
        do {
            // Copying a large folder can take time, so it happens in the background.
            let copies = try await Task.detached {
                TemporaryFiles.removeAll()
                return try files.map(copyFromOtherApp)
            }.value
            server.share(copies)
        } catch {
            problem = "The files couldn't be read. Choose them again."
        }
    }

    private func sharePhotos(_ photos: [PhotosPickerItem]) async {
        TemporaryFiles.removeAll()
        problem = ""
        isPreparing = true
        defer { isPreparing = false }
        do {
            var copies: [URL] = []
            for photo in photos {
                if let picked = try await photo.loadTransferable(type: PickedPhoto.self) {
                    copies.append(picked.file)
                }
            }
            server.share(copies)
        } catch {
            problem = "The photos couldn't be read. Choose them again."
        }
    }

    private func stop() {
        server.stop()
        TemporaryFiles.removeAll()
    }
}

// One of the places to choose from.
struct SourceRow: View {
    let icon: String
    let title: String
    let detail: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon).foregroundStyle(.tint).frame(width: 24)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).foregroundStyle(Color.primary)
                Text(detail).font(.footnote).foregroundStyle(Color.secondary)
            }
            Spacer()
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Color(.tertiaryLabel))
        }
    }
}

// Files from other apps must be unlocked before they can be read.
private func copyFromOtherApp(_ file: URL) throws -> URL {
    let isUnlocked = file.startAccessingSecurityScopedResource()
    defer { if isUnlocked { file.stopAccessingSecurityScopedResource() } }
    return try TemporaryFiles.copy(file)
}

// A photo or video from the photo library, saved as a file.
struct PickedPhoto: Transferable {
    let file: URL

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(importedContentType: .movie) { received in
            PickedPhoto(file: try TemporaryFiles.copy(received.file))
        }
        FileRepresentation(importedContentType: .image) { received in
            PickedPhoto(file: try TemporaryFiles.copy(received.file))
        }
    }
}
