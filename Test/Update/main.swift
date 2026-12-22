import AppKit

// A tiny app that updates itself in the same way as AutoShare. Used by test.sh.
// It writes its version to a file when it starts, so the test can see which version is running.
let folder = Bundle.main.bundleURL.deletingLastPathComponent()
try! AppVersion.number.write(to: folder.appendingPathComponent("running.txt"), atomically: true, encoding: .utf8)
if AppVersion.number != "1.9" { exit(0) }

let signature = try! String(contentsOf: folder.appendingPathComponent("signature.txt"), encoding: .utf8)
Task { @MainActor in
    let updater = Updater(address: folder.appendingPathComponent("latest.json"), requiredSignature: signature)
    do {
        try await updater.check()
        if updater.newVersion == nil { print("no update offered"); exit(0) }
        try await updater.install()
        print("installed")
        updater.restart()
    } catch {
        print("refused: \(error.localizedDescription)")
        exit(0)
    }
}
NSApplication.shared.run()
