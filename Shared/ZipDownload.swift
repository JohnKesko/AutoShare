import Foundation
import zlib

// Packs folders and files into one zip file while it is being downloaded.
// Nothing is saved on disk, so the size of the folder doesn't matter.
// The files are not made smaller. That keeps it fast, and the total size is known from the start.
//
// A zip file looks like this:
//   for each file: a short header, then the file itself
//   last: a list of all the files
final class ZipDownload: Download {
    let name: String
    let size: UInt64

    private var entries: [ZipEntry]
    private var nextEntry = 0
    private var currentFile: FileDownload?
    private var currentLink: Data?
    private var isListSent = false
    private let listStart: UInt64

    init(name: String, items: [URL]) throws {
        self.name = name + ".zip"

        var found: [ZipEntry] = []
        for item in items {
            try ZipDownload.addEntries(for: item, to: &found)
        }
        ZipDownload.makeNamesUnique(&found)

        // Work out where in the zip file each file will begin.
        var position: UInt64 = 0
        for index in found.indices {
            found[index].start = position
            position += UInt64(found[index].header().count) + found[index].size
        }
        entries = found
        listStart = position
        size = position + UInt64(ZipDownload.makeList(entries: found, start: position).count)
    }

    func nextPart() throws -> Data? {
        if let part = try currentFile?.nextPart() {
            return part
        }
        currentFile = nil
        if let link = currentLink {
            currentLink = nil
            return link
        }

        if nextEntry < entries.count {
            let index = nextEntry
            nextEntry += 1
            if let file = entries[index].file {
                entries[index].checksum = try ZipDownload.checksum(of: file)
                let download = try FileDownload(file: file)
                guard download.size == entries[index].size else { throw DownloadError.fileChanged }
                currentFile = download
            }
            if let link = entries[index].linkTarget {
                entries[index].checksum = ZipDownload.checksum(of: link, startingWith: 0)
                currentLink = link
            }
            return entries[index].header()
        }

        if !isListSent {
            isListSent = true
            return ZipDownload.makeList(entries: entries, start: listStart)
        }
        return nil
    }

    // MARK: Find the files

    private static let wantedValues: Set<URLResourceKey> = [
        .isDirectoryKey, .isRegularFileKey, .isSymbolicLinkKey, .isExecutableKey, .fileSizeKey, .contentModificationDateKey
    ]

    private static func addEntries(for item: URL, to entries: inout [ZipEntry]) throws {
        let topName = item.lastPathComponent
        guard let topEntry = try makeEntry(for: item, path: topName) else { return }
        entries.append(topEntry)
        guard topEntry.kind == .folder else { return }

        // Stop if a folder can't be opened, so no files are left out without anyone noticing.
        var problem: Error?
        let search = FileManager.default.enumerator(at: item, includingPropertiesForKeys: Array(wantedValues)) { _, error in
            problem = error
            return false
        }
        guard let search else { throw DownloadError.cannotRead }

        // The names of the folders we are inside right now.
        var folders: [String] = [topName]
        for case let url as URL in search {
            folders = Array(folders.prefix(search.level))
            let path = (folders + [url.lastPathComponent]).joined(separator: "/")
            if url.lastPathComponent != ".DS_Store", let entry = try makeEntry(for: url, path: path) {
                entries.append(entry)
            }
            folders.append(url.lastPathComponent)
        }
        if let problem { throw problem }
    }

    // Returns nil for things that should be left out.
    private static func makeEntry(for url: URL, path: String) throws -> ZipEntry? {
        let values = try url.resourceValues(forKeys: wantedValues)
        let date = values.contentModificationDate ?? Date()
        let safePath = windowsSafe(path)

        if values.isDirectory == true {
            return ZipEntry(path: safePath + "/", kind: .folder, file: nil, linkTarget: nil, size: 0, date: date)
        }
        if values.isRegularFile == true {
            let kind: ZipEntry.Kind = values.isExecutable == true ? .program : .file
            return ZipEntry(path: safePath, kind: kind, file: url, linkTarget: nil, size: UInt64(values.fileSize ?? 0), date: date)
        }
        // Mac apps need the links inside them. Other links are left out, since Windows can't use them.
        if values.isSymbolicLink == true && path.contains(".app/") {
            let target = Data(try FileManager.default.destinationOfSymbolicLink(atPath: url.path).utf8)
            return ZipEntry(path: safePath, kind: .link, file: nil, linkTarget: target, size: UInt64(target.count), date: date)
        }
        return nil
    }

    // Windows doesn't allow these characters in file names.
    private static func windowsSafe(_ path: String) -> String {
        let allowed = path.map { "\\:*?\"<>|".contains($0) ? "_" : $0 }
        return String(allowed).precomposedStringWithCanonicalMapping
    }

    // Two chosen items can have the same name. Then the second one becomes "name (2)".
    private static func makeNamesUnique(_ entries: inout [ZipEntry]) {
        var usedPaths: Set<String> = []
        for index in entries.indices where entries[index].file != nil {
            let original = entries[index].path as NSString
            var number = 2
            while usedPaths.contains(entries[index].path.lowercased()) {
                let ending = original.pathExtension.isEmpty ? "" : "." + original.pathExtension
                entries[index].path = "\(original.deletingPathExtension) (\(number))\(ending)"
                number += 1
            }
            usedPaths.insert(entries[index].path.lowercased())
        }
    }

    // The computer that unpacks the file uses this number to check that nothing was damaged.
    private static func checksum(of file: URL) throws -> UInt32 {
        let download = try FileDownload(file: file)
        var result: UInt32 = 0
        var isDone = false
        while !isDone {
            try autoreleasepool {
                if let part = try download.nextPart() {
                    result = checksum(of: part, startingWith: result)
                } else {
                    isDone = true
                }
            }
        }
        return result
    }

    private static func checksum(of data: Data, startingWith start: UInt32) -> UInt32 {
        let result = data.withUnsafeBytes {
            crc32(uLong(start), $0.bindMemory(to: UInt8.self).baseAddress, UInt32(data.count))
        }
        return UInt32(result)
    }

    // MARK: The list at the end

    private static func makeList(entries: [ZipEntry], start: UInt64) -> Data {
        var list = Data()
        for entry in entries {
            list.append(entry.listItem())
        }
        let listSize = UInt64(list.count)
        let count = UInt64(entries.count)

        // Very many files, or a very large zip, needs an extra block with larger numbers.
        if count >= ZipEntry.max16 || start + listSize >= ZipEntry.max32 {
            let blockStart = start + listSize
            list.add32(0x06064b50)
            list.add64(44)              // size of the rest of this block
            list.add16(45); list.add16(45)
            list.add32(0); list.add32(0)
            list.add64(count); list.add64(count)
            list.add64(listSize)
            list.add64(start)

            list.add32(0x07064b50)
            list.add32(0)
            list.add64(blockStart)
            list.add32(1)
        }

        list.add32(0x06054b50)
        list.add16(0); list.add16(0)
        list.add16(min(count, ZipEntry.max16)); list.add16(min(count, ZipEntry.max16))
        list.add32(min(listSize, ZipEntry.max32))
        list.add32(min(start, ZipEntry.max32))
        list.add16(0)
        return list
    }
}
