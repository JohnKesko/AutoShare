import Foundation

enum AppVersion {
    // Comes from the file Version.xcconfig when the app is built.
    static let number = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "unknown"
}
