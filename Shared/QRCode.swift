import CoreImage.CIFilterBuiltins
import SwiftUI

// A picture of the address. Another phone or tablet can scan it instead of typing.
struct QRCode: View {
    let address: String

    var body: some View {
        if let picture = QRCode.picture(of: address) {
            Image(decorative: picture, scale: 1)
                .interpolation(.none)    // Keeps the squares sharp.
                .resizable()
                .frame(width: 150, height: 150)
                .padding(10)
                .background(.white)    // Cameras need a light edge, also in dark mode.
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .accessibilityElement()
                .accessibilityLabel("QR code for \(address)")
        }
    }

    static func picture(of text: String) -> CGImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        guard let image = filter.outputImage else { return nil }
        return CIContext().createCGImage(image, from: image.extent)
    }
}
