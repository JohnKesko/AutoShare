import Foundation

enum LocalNetwork {
    // This device's addresses on Wi-Fi, network cable and Personal Hotspot.
    static func addresses() -> [String] {
        var firstInterface: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&firstInterface) == 0 else { return [] }
        defer { freeifaddrs(firstInterface) }

        var found: [String] = []
        var current = firstInterface
        while let interface = current?.pointee {
            current = interface.ifa_next
            let name = String(cString: interface.ifa_name)
            guard isWiFiOrCable(name) || isHotspot(name), let address = interface.ifa_addr,
                  address.pointee.sa_family == UInt8(AF_INET) else { continue }

            var text = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            getnameinfo(address, socklen_t(address.pointee.sa_len), &text, socklen_t(text.count), nil, 0, NI_NUMERICHOST)
            let addressText = String(cString: text)

            // 169.254 means the network isn't working.
            if addressText.hasPrefix("169.254.") { continue }

            // The hotspot comes first, because the QR code shows the first address.
            if isHotspot(name) {
                found.insert(addressText, at: 0)
            } else {
                found.append(addressText)
            }
        }
        return found
    }

    private static func isWiFiOrCable(_ name: String) -> Bool {
        return name.hasPrefix("en")
    }

    // iPhone calls its own network "bridge" when Personal Hotspot is on.
    // On a Mac that name is used by other things, such as virtual machines.
    private static func isHotspot(_ name: String) -> Bool {
        #if os(iOS)
        return name.hasPrefix("bridge")
        #else
        return false
        #endif
    }
}
