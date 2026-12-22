import SwiftUI

extension Color {
    // The same blue as on the web page.
    static let brand = Color(red: 0.04, green: 0.36, blue: 0.77)
}

// Shown while something is being shared, on both Mac and iPhone.
struct SharingDetails: View {
    @ObservedObject var server: FileServer

    // A very long list would make the window slow.
    private let maxShownItems = 50

    // "123456" is easier to read as "123 456".
    private var readableCode: String {
        return "\(server.code.prefix(3)) \(server.code.suffix(3))"
    }

    var body: some View {
        Form {
            Section {
                if let address = server.addresses.first {
                    QRCode(address: address).frame(maxWidth: .infinity)
                }
                ForEach(server.addresses, id: \.self) { address in
                    LabeledContent("Address") {
                        Text(address).foregroundStyle(.primary).textSelection(.enabled)
                    }
                }
                LabeledContent("Access code") {
                    Text(readableCode)
                        .font(.system(.title2, design: .monospaced).weight(.semibold))
                        .foregroundStyle(.primary)
                }
            } header: {
                Text("Access")
            } footer: {
                Text("Scan the QR code, or open the address in a browser on the other device. Then enter the access code.")
            }

            Section("Status") {
                Text(server.message)
                if server.isDownloading {
                    ProgressView(value: server.progress)
                }
                if let stopTime = server.stopTime {
                    LabeledContent("Stops automatically", value: WebPage.clockText(stopTime))
                }
            }

            Section("Items (\(server.items.count))") {
                ForEach(server.items.prefix(maxShownItems)) { item in
                    ItemRow(item: item)
                }
                if server.items.count > maxShownItems {
                    Text("\(server.items.count - maxShownItems) more").foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
    }
}

struct ItemRow: View {
    let item: SharedItem

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: item.isFolder ? "folder" : "doc")
                .foregroundStyle(.secondary)
                .frame(width: 20)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.url.lastPathComponent).lineLimit(1).truncationMode(.middle)
                Text(item.summary).font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}
