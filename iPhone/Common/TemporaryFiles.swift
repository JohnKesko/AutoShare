import Foundation

// iPhone only lends files to the app for a moment, so we keep our own copies while sharing.
enum TemporaryFiles {
    private static let folder = FileManager.default.temporaryDirectory.appendingPathComponent("SharedFiles")

    static func copy(_ file: URL) throws -> URL {
        // Each file gets its own folder, so two files can have the same name.
        let ownFolder = folder.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: ownFolder, withIntermediateDirectories: true)
        let copy = ownFolder.appendingPathComponent(file.lastPathComponent)
        try FileManager.default.copyItem(at: file, to: copy)
        return copy
    }

    static func removeAll() {
        try? FileManager.default.removeItem(at: folder)
    }
}
