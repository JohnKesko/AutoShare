import Foundation

// A downloaded app that is opened before it is moved runs from a place where it can't be updated.
// macOS does this for safety. The app must then be moved to the Applications folder.
enum AppLocation {
    static func needsMove(_ app: URL = Bundle.main.bundleURL) -> Bool {
        return app.path.contains("/AppTranslocation/") || app.path.contains("/Downloads/")
    }

    // Returns the app in the Applications folder, which should be opened instead of this one.
    static func moveToApplications(
        from app: URL = Bundle.main.bundleURL,
        to applications: URL = URL(fileURLWithPath: "/Applications")
    ) throws -> URL {
        let files = FileManager.default
        let target = applications.appendingPathComponent("AutoShare.app")

        if files.fileExists(atPath: target.path) {
            // Keep the app that is already there, unless this one is newer.
            let existing = version(of: target)
            guard version(of: app).compare(existing, options: .numeric) == .orderedDescending else {
                return target
            }
            try files.trashItem(at: target, resultingItemURL: nil)
        }
        try files.copyItem(at: app, to: target)

        // Removes the mark that says "downloaded". macOS has already checked this app when it was opened.
        removexattr(target.path, "com.apple.quarantine", 0)
        return target
    }

    static func version(of app: URL) -> String {
        let info = NSDictionary(contentsOf: app.appendingPathComponent("Contents/Info.plist"))
        return info?["CFBundleShortVersionString"] as? String ?? ""
    }
}
