import SwiftUI

// Our blue on buttons and icons. It is lighter in dark mode, so it stays easy to see.
struct BrandTint: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        content.tint(colorScheme == .dark ? Color(red: 0.49, green: 0.71, blue: 1) : .brand)
    }
}
