import Foundation

// Shares files without a window, so downloads can be tested. Prints address and code.
let server = FileServer(sharingTime: Double(ProcessInfo.processInfo.environment["SECONDS_TO_SHARE"] ?? "") ?? 3600)
server.share(CommandLine.arguments.dropFirst().map { URL(fileURLWithPath: $0) })
DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
    print("\(server.addresses.first ?? "-") \(server.code) \(server.addresses.count)")
    fflush(stdout)
}
DispatchQueue.main.asyncAfter(deadline: .now() + 280) {
    exit(0)
}
RunLoop.main.run()
