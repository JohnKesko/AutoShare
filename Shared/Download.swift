import Foundation

// Something the browser can download, read one small part at a time.
protocol Download: AnyObject {
    var name: String { get }
    var size: UInt64 { get }

    // Returns nil when everything has been read.
    func nextPart() throws -> Data?
}

enum DownloadError: Error {
    case fileChanged
    case cannotRead
}

final class FileDownload: Download {
    static let partSize = 256 * 1024

    let name: String
    let size: UInt64
    private let handle: FileHandle
    private var bytesLeft: UInt64

    init(file: URL) throws {
        name = file.lastPathComponent
        handle = try FileHandle(forReadingFrom: file)
        size = try handle.seekToEnd()
        try handle.seek(toOffset: 0)
        bytesLeft = size
    }

    func nextPart() throws -> Data? {
        if bytesLeft == 0 { return nil }
        let nextSize = Int(min(UInt64(FileDownload.partSize), bytesLeft))
        guard let part = try handle.read(upToCount: nextSize), !part.isEmpty else {
            throw DownloadError.fileChanged
        }
        bytesLeft -= UInt64(part.count)
        return part
    }
}
