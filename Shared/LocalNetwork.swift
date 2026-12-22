import Foundation

enum LocalNetwork {
    // This computer's addresses on Wi-Fi and network cable.
    static func addresses() -> [String] {
        var firstInterface: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&firstInterface) == 0 else { return [] }
        defer { freeifaddrs(firstInterface) }

        var found: [String] = []
        var current = firstInterface
        while let interface = current?.pointee {
            current = interface.ifa_next
            let name = String(cString: interface.ifa_name)
            guard name.hasPrefix("en"), let address = interface.ifa_addr,
                  address.pointee.sa_family == UInt8(AF_INET) else { continue }

            var text = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            getnameinfo(address, socklen_t(address.pointee.sa_len), &text, socklen_t(text.count), nil, 0, NI_NUMERICHOST)
            let addressText = String(cString: text)

            // 169.254 means the network isn't working.
            if !addressText.hasPrefix("169.254.") {
                found.append(addressText)
            }
        }
        return found
    }
}
