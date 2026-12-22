import AppKit
import Security

// Looks for a new version on GitHub, and replaces this app with it when the user asks for it.
@MainActor
final class Updater: ObservableObject {
    @Published var newVersion: String?
    @Published var isInstalling = false
    @Published var wasJustUpdated = false

    private nonisolated static let latestRelease = URL(string: "https://api.github.com/repos/JohnKesko/AutoShare/releases/latest")!

    // A new version must be AutoShare, signed by us and approved by Apple.
    // The app changes its id from the first to the second one after version 1.2.
    nonisolated static let ourSignature = """
        (identifier "app.autoshare.mac" or identifier "com.keskolabs.autoshare") and anchor apple generic \
        and certificate leaf[subject.OU] = "G7HV694Z5R" and notarized
        """

    private let address: URL
    private let requiredSignature: String
    private var downloadAddress: URL?
    private var timer: Timer?

    // The tests use another address and signature.
    init(address: URL = Updater.latestRelease, requiredSignature: String = Updater.ourSignature) {
        self.address = address
        self.requiredSignature = requiredSignature
    }

    // Looks now, and then once a day. Being offline is fine, so errors are not shown.
    func checkEveryDay() {
        Task { try? await check() }
        timer = Timer.scheduledTimer(withTimeInterval: 24 * 60 * 60, repeats: true) { [weak self] _ in
            Task { try? await self?.check() }
        }
    }

    func check() async throws {
        let request = URLRequest(url: address, cachePolicy: .reloadIgnoringLocalCacheData)
        let (data, _) = try await URLSession.shared.data(for: request)
        guard let release = try? JSONDecoder().decode(Release.self, from: data),
              let file = release.assets.first(where: { $0.name == "AutoShare.zip" }) else {
            throw UpdateError.noRelease
        }

        let version = release.tag_name.replacingOccurrences(of: "v", with: "")
        if Updater.isNewer(version) {
            newVersion = version
            downloadAddress = file.browser_download_url
        } else {
            newVersion = nil
            downloadAddress = nil
        }
    }

    // Downloads and checks the new version, and puts it where this app is.
    func install() async throws {
        guard let downloadAddress, !isInstalling else { return }
        isInstalling = true
        defer { isInstalling = false }

        let thisApp = Bundle.main.bundleURL
        let files = FileManager.default
        guard files.isWritableFile(atPath: thisApp.deletingLastPathComponent().path) else {
            throw UpdateError.cannotReplace
        }

        // A temporary folder on the same disk as the app.
        let folder = try files.url(for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: thisApp, create: true)
        defer { try? files.removeItem(at: folder) }

        let (zipFile, _) = try await URLSession.shared.download(from: downloadAddress)
        defer { try? files.removeItem(at: zipFile) }
        try await Updater.unpack(zipFile, into: folder)

        let newApp = folder.appendingPathComponent("AutoShare.app")
        guard hasRequiredSignature(newApp) else { throw UpdateError.wrongSignature }

        // Stops someone from offering an old version, with old faults, as a new one.
        guard Updater.isNewer(AppLocation.version(of: newApp)) else { throw UpdateError.notNewer }

        _ = try files.replaceItemAt(thisApp, withItemAt: newApp)
    }

    // Waits until this app has closed, and then opens the new one.
    func restart(opening app: URL = Bundle.main.bundleURL) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.arguments = [
            "-c", "while kill -0 $0 2>/dev/null; do sleep 0.2; done; open \"$1\"",
            String(ProcessInfo.processInfo.processIdentifier), app.path
        ]
        try? process.run()
        NSApp.terminate(nil)
    }

    // MARK: Checks

    // "1.10" is newer than "1.9".
    private static func isNewer(_ version: String) -> Bool {
        return version.compare(AppVersion.number, options: .numeric) == .orderedDescending
    }

    private func hasRequiredSignature(_ app: URL) -> Bool {
        var code: SecStaticCode?
        var requirement: SecRequirement?
        SecStaticCodeCreateWithPath(app as CFURL, [], &code)
        SecRequirementCreateWithString(requiredSignature as CFString, [], &requirement)
        guard let code, let requirement else { return false }

        let everything = SecCSFlags(rawValue: kSecCSCheckAllArchitectures | kSecCSCheckNestedCode | kSecCSStrictValidate)
        return SecStaticCodeCheckValidity(code, everything, requirement) == errSecSuccess
    }

    private nonisolated static func unpack(_ zipFile: URL, into folder: URL) async throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
        process.arguments = ["-x", "-k", zipFile.path, folder.path]
        try process.run()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { throw UpdateError.damaged }
    }
}

// The parts we need of GitHub's answer. The names are decided by GitHub.
private struct Release: Decodable {
    struct File: Decodable {
        let name: String
        let browser_download_url: URL
    }
    let tag_name: String
    let assets: [File]
}

enum UpdateError: LocalizedError {
    case noRelease, damaged, wrongSignature, notNewer, cannotReplace

    var errorDescription: String? {
        switch self {
        case .noRelease: return "No version was found on GitHub."
        case .damaged: return "The download was damaged. Try again."
        case .wrongSignature: return "The download isn't signed by the developer of AutoShare, so it wasn't installed."
        case .notNewer: return "The download isn't newer than this version, so it wasn't installed."
        case .cannotReplace: return "You opened a copy outside the Applications folder. Quit AutoShare, then open the one in Applications."
        }
    }
}
