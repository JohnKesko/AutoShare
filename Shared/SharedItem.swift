import Foundation

// One file or folder that is being shared, with the details shown to the user.
struct SharedItem: Identifiable {
    let id = UUID()
    let url: URL
    let isFolder: Bool
    let modified: Date?

    // Folders are measured in the background, so these are nil at first.
    var size: UInt64?
    var fileCount: Int?

    init(url: URL) {
        let values = try? url.resourceValues(forKeys: [.isDirectoryKey, .fileSizeKey, .contentModificationDateKey])
        self.url = url
        isFolder = values?.isDirectory == true
        modified = values?.contentModificationDate
        if !isFolder {
            size = UInt64(values?.fileSize ?? 0)
        }
    }

    // Folders are downloaded as zip files.
    var downloadName: String {
        return isFolder ? url.lastPathComponent + ".zip" : url.lastPathComponent
    }

    var typeText: String {
        if isFolder { return "Folder" }
        let ending = url.pathExtension.uppercased()
        return ending.isEmpty ? "File" : "\(ending) file"
    }

    var sizeText: String {
        guard let size else { return "Calculating" }
        return size.formatted(.byteCount(style: .file).locale(Locale(identifier: "en_US")))
    }

    var modifiedText: String {
        guard let modified else { return "" }
        return modified.formatted(.dateTime.day().month(.abbreviated).year().hour().minute().locale(Locale(identifier: "en_GB")))
    }

    // For example "Folder, 1,204 files, 2.3 GB".
    var summary: String {
        var parts = [typeText]
        if let fileCount {
            let number = fileCount.formatted(.number.locale(Locale(identifier: "en_US")))
            parts.append(fileCount == 1 ? "1 file" : "\(number) files")
        }
        parts.append(sizeText)
        return parts.joined(separator: ", ")
    }

    // Can take a while for large folders.
    static func measureFolder(_ folder: URL) -> (size: UInt64, fileCount: Int) {
        let search = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: [.isRegularFileKey, .fileSizeKey])
        var size: UInt64 = 0
        var fileCount = 0
        while let url = search?.nextObject() as? URL {
            let values = try? url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey])
            if values?.isRegularFile == true && url.lastPathComponent != ".DS_Store" {
                size += UInt64(values?.fileSize ?? 0)
                fileCount += 1
            }
        }
        return (size, fileCount)
    }
}
