import Foundation

// One file, folder or link inside a zip file.
// The order and size of every number is decided by the zip format.
struct ZipEntry {
    static let max16: UInt64 = 0xFFFF
    static let max32: UInt64 = 0xFFFF_FFFF

    var path: String
    let kind: Kind
    let file: URL?          // only for files and programs
    let linkTarget: Data?   // only for links: the path the link points to
    let size: UInt64
    let date: Date
    var start: UInt64 = 0
    var checksum: UInt32 = 0

    // Mac and Linux read these numbers to know what the entry is and if it can be started.
    // Windows ignores them.
    enum Kind: UInt64 {
        case file = 0o100644
        case program = 0o100755
        case folder = 0o040755
        case link = 0o120755
    }

    // Placed right before the file.
    func header() -> Data {
        let isLarge = size >= ZipEntry.max32
        let name = Data(path.utf8)
        var data = Data()
        data.add32(0x04034b50)
        addCommonPart(to: &data, isLarge: isLarge)
        data.add16(UInt64(name.count))
        data.add16(isLarge ? 20 : 0)
        data.append(name)
        if isLarge {
            data.add16(1); data.add16(16)
            data.add64(size); data.add64(size)
        }
        return data
    }

    // Placed in the list at the end of the zip file.
    func listItem() -> Data {
        let isLarge = size >= ZipEntry.max32 || start >= ZipEntry.max32
        let name = Data(path.utf8)
        var data = Data()
        data.add32(0x02014b50)
        data.add16(3 * 256 + 45)        // 3 means that "kind" below is filled in
        addCommonPart(to: &data, isLarge: isLarge)
        data.add16(UInt64(name.count))
        data.add16(isLarge ? 28 : 0)
        data.add16(0); data.add16(0); data.add16(0)
        data.add32(kind.rawValue * 65536 + (kind == .folder ? 0x10 : 0))   // 0x10 means folder on Windows
        data.add32(isLarge ? ZipEntry.max32 : start)
        data.append(name)
        if isLarge {
            data.add16(1); data.add16(24)
            data.add64(size); data.add64(size); data.add64(start)
        }
        return data
    }

    private func addCommonPart(to data: inout Data, isLarge: Bool) {
        let shownSize = isLarge ? ZipEntry.max32 : size
        data.add16(isLarge ? 45 : 20)   // zip version needed
        data.add16(0x0800)              // names can contain letters like å and é
        data.add16(0)                   // stored as it is, not made smaller
        addDate(to: &data)
        data.add32(UInt64(checksum))
        data.add32(shownSize)
        data.add32(shownSize)
    }

    private func addDate(to data: inout Data) {
        let parts = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        // The zip format can only store the years 1980 to 2107.
        let year = min(max(parts.year!, 1980), 2107) - 1980
        data.add16(UInt64(parts.hour! * 2048 + parts.minute! * 32 + parts.second! / 2))
        data.add16(UInt64(year * 512 + parts.month! * 32 + parts.day!))
    }
}

// Adds numbers with the smallest byte first.
extension Data {
    mutating func add16(_ number: UInt64) { addBytes(of: number, count: 2) }
    mutating func add32(_ number: UInt64) { addBytes(of: number, count: 4) }
    mutating func add64(_ number: UInt64) { addBytes(of: number, count: 8) }

    private mutating func addBytes(of number: UInt64, count: Int) {
        var rest = number
        for _ in 0..<count {
            append(UInt8(rest % 256))
            rest /= 256
        }
    }
}
