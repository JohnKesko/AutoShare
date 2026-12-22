import Foundation

// What the browser asks for. It is nil until the whole request has arrived.
struct WebRequest {
    let method: String
    let path: String
    let body: String

    init?(data: Data) {
        guard let headerEnd = data.range(of: Data("\r\n\r\n".utf8)) else { return nil }
        let headerText = String(decoding: data[..<headerEnd.lowerBound], as: UTF8.self)
        let lines = headerText.components(separatedBy: "\r\n")
        let firstLine = lines[0].components(separatedBy: " ")
        guard firstLine.count == 3 else { return nil }

        var bodySize = 0
        for line in lines where line.lowercased().hasPrefix("content-length:") {
            let value = line.dropFirst("content-length:".count).trimmingCharacters(in: .whitespaces)
            bodySize = Int(value) ?? 0
        }

        let bodyData = data[headerEnd.upperBound...]
        guard bodyData.count >= bodySize else { return nil }

        method = firstLine[0]
        path = firstLine[1]
        body = String(decoding: bodyData, as: UTF8.self)
    }
}
