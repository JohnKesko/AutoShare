import Foundation
import Network

// Shares files on the local network.
// The other computer opens the address in its browser and enters the code.
// Nothing here is specific to the Mac, so it can be reused on iPhone.
final class FileServer: ObservableObject {
    @Published var items: [SharedItem] = []
    @Published var code = ""
    @Published var addresses: [String] = []
    @Published var message = ""
    @Published var progress = 0.0
    @Published var isDownloading = false
    @Published var stopTime: Date?

    private let maxRequestSize = 8192
    private let maxWrongCodes = 5
    private let lastPort: UInt16 = 8090

    private var listener: NWListener?
    private var port: UInt16 = 8080
    private var connections: [NWConnection] = []
    private var wrongCodes = 0
    private var stopTimer: Timer?
    private var addressTimer: Timer?

    private let waitingText = "Waiting for a download"
    private let noNetworkText = "No network. Connect to Wi-Fi or turn on Personal Hotspot."

    // Sharing stops by itself after this many seconds, in case the user forgets.
    private let sharingTime: TimeInterval

    init(sharingTime: TimeInterval = 60 * 60) {
        self.sharingTime = sharingTime
    }

    private var isTimeUp: Bool {
        guard let stopTime else { return false }
        return Date() >= stopTime
    }

    func share(_ newFiles: [URL]) {
        stop()
        guard !newFiles.isEmpty else { return }
        items = newFiles.map { SharedItem(url: $0) }
        measureFolders()
        code = String(format: "%06d", Int.random(in: 0...999_999))
        wrongCodes = 0
        progress = 0
        message = waitingText
        stopTime = Date().addingTimeInterval(sharingTime)
        stopTimer = Timer.scheduledTimer(withTimeInterval: sharingTime, repeats: false) { [weak self] _ in
            self?.stopIfTimeIsUp()
        }
        // The address can change while sharing, for example when someone joins the hotspot.
        addressTimer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
            self?.updateAddresses()
        }

        if listener == nil {
            startListening()
        } else {
            updateAddresses()
        }
    }

    private func measureFolders() {
        for item in items where item.isFolder {
            DispatchQueue.global().async {
                let result = SharedItem.measureFolder(item.url)
                DispatchQueue.main.async {
                    guard let index = self.items.firstIndex(where: { $0.id == item.id }) else { return }
                    self.items[index].size = result.size
                    self.items[index].fileCount = result.fileCount
                }
            }
        }
    }

    // A download that has already started is allowed to finish.
    private func stopIfTimeIsUp() {
        if isTimeUp && !isDownloading {
            stop()
            message = "Sharing stopped automatically because the time was up."
        }
    }

    // iPhone closes network connections when the app is in the background.
    // The files and the code are kept, so sharing can continue afterwards.
    func pause() {
        closeAllConnections()
        listener?.cancel()
        listener = nil
        if isDownloading {
            isDownloading = false
            message = "The download was interrupted. The same code still works."
        }
    }

    func resume() {
        stopIfTimeIsUp()
        if !items.isEmpty && listener == nil {
            startListening()
        }
    }

    func stop() {
        closeAllConnections()
        items = []
        stopTimer?.invalidate()
        stopTimer = nil
        addressTimer?.invalidate()
        addressTimer = nil
        stopTime = nil
        code = ""
        addresses = []
        isDownloading = false
        message = ""
    }

    // MARK: Receive visits

    private func startListening() {
        guard let newListener = try? NWListener(using: .tcp, on: NWEndpoint.Port(rawValue: port)!) else {
            stop()
            message = "Sharing couldn't start."
            return
        }
        newListener.newConnectionHandler = { [weak self] connection in
            self?.connections.append(connection)
            connection.start(queue: .main)
            self?.readRequest(from: connection, received: Data())
        }
        newListener.stateUpdateHandler = { [weak self] state in
            self?.listenerChanged(to: state)
        }
        listener = newListener
        newListener.start(queue: .main)
    }

    private func listenerChanged(to state: NWListener.State) {
        switch state {
        case .ready:
            updateAddresses()
        case .failed:
            listener?.cancel()
            listener = nil
            // Another program may be using this port. Try the next one.
            if port < lastPort {
                port += 1
                startListening()
            } else {
                stop()
                message = "Sharing couldn't start."
            }
        default:
            break
        }
    }

    private func updateAddresses() {
        guard !items.isEmpty else { return }
        let newAddresses = LocalNetwork.addresses().map { "http://\($0):\(port)" }
        if newAddresses != addresses {
            addresses = newAddresses
        }
        if addresses.isEmpty && message == waitingText {
            message = noNetworkText
        } else if !addresses.isEmpty && message == noNetworkText {
            message = waitingText
        }
    }

    private func readRequest(from connection: NWConnection, received: Data) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: maxRequestSize) { [weak self] data, _, isComplete, error in
            guard let self else { return }
            let allData = received + (data ?? Data())

            if let request = WebRequest(data: allData) {
                self.answer(request, on: connection)
            } else if isComplete || error != nil || allData.count > self.maxRequestSize {
                self.close(connection)
            } else {
                self.readRequest(from: connection, received: allData)
            }
        }
    }

    private func answer(_ request: WebRequest, on connection: NWConnection) {
        guard request.path == "/" else {
            sendPage(WebPage.message(title: "Page not found", text: "Check the address shown in AutoShare."), status: "404 Not Found", on: connection)
            return
        }
        guard !items.isEmpty && !isTimeUp else {
            sendPage(WebPage.message(title: "Nothing is being shared", text: "Start a new share in AutoShare, then reload this page."), status: "200 OK", on: connection)
            return
        }
        guard request.method == "POST" else {
            sendPage(WebPage.codeForm(), status: "200 OK", on: connection)
            return
        }

        // The code is shown as "123 456", so allow a space when it is typed.
        let body = request.body.replacingOccurrences(of: "+", with: "")

        if body == "code=\(code)" {
            sendPage(WebPage.itemList(items, code: code, stopTime: stopTime), status: "200 OK", on: connection)
            return
        }
        if body == "code=\(code)&file=all" {
            let urls = items.map { $0.url }
            send(on: connection) { try ZipDownload(name: "AutoShare", items: urls) }
            return
        }
        for (number, item) in items.enumerated() where body == "code=\(code)&file=\(number)" {
            sendItem(item, on: connection)
            return
        }

        wrongCodes += 1
        if wrongCodes < maxWrongCodes {
            sendPage(WebPage.codeForm(error: "That code isn't right. Check it and try again."), status: "403 Forbidden", on: connection)
        } else {
            connections.removeAll { $0 === connection }
            stop()
            message = "Sharing stopped because the wrong code was entered five times. Share again to get a new code."
            sendPage(WebPage.message(title: "Sharing has stopped", text: "The wrong code was entered five times. Start a new share in AutoShare to get a new code."), status: "403 Forbidden", on: connection)
        }
    }

    // MARK: Send answers

    private func sendPage(_ html: String, status: String, on connection: NWConnection) {
        let body = Data(html.utf8)
        let headers = makeHeaders(status: status, type: "text/html; charset=utf-8", size: UInt64(body.count))
        connection.send(content: headers + body, contentContext: .finalMessage, isComplete: true,
                        completion: .contentProcessed { [weak self] _ in self?.close(connection) })
    }

    private func sendItem(_ item: SharedItem, on connection: NWConnection) {
        if item.isFolder {
            send(on: connection) { try ZipDownload(name: item.url.lastPathComponent, items: [item.url]) }
        } else {
            send(on: connection) { try FileDownload(file: item.url) }
        }
    }

    // Reading files can take time, so it happens in the background.
    // Everything else happens on the main thread.
    private func send(on connection: NWConnection, prepare: @escaping () throws -> Download) {
        isDownloading = true
        progress = 0
        message = "Preparing download"

        DispatchQueue.global().async {
            let result = Result { try prepare() }
            DispatchQueue.main.async {
                guard self.isOpen(connection) else { return }
                switch result {
                case .success(let download):
                    self.sendHeaders(for: download, on: connection)
                case .failure:
                    self.isDownloading = false
                    self.message = "A file or folder couldn't be read."
                    self.sendPage(WebPage.message(title: "Download failed", text: "A file or folder couldn't be read on the sharing device."),
                                  status: "500 Internal Server Error", on: connection)
                }
            }
        }
    }

    private func sendHeaders(for download: Download, on connection: NWConnection) {
        // Store letters like å and é as single characters, so Windows shows them correctly.
        let name = download.name.precomposedStringWithCanonicalMapping
        let safeName = name.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? "file"
        let headers = makeHeaders(status: "200 OK", type: "application/octet-stream", size: download.size,
                                  extra: "Content-Disposition: attachment; filename*=UTF-8''\(safeName)\r\n")
        message = "Sending \(name)"
        connection.send(content: headers, completion: .contentProcessed { [weak self] error in
            self?.sendNextPart(of: download, sent: 0, on: connection, error: error)
        })
    }

    // Sends the download in small parts, so large files don't fill the memory.
    private func sendNextPart(of download: Download, sent: UInt64, on connection: NWConnection, error: NWError?) {
        guard isOpen(connection) else { return }
        guard error == nil else {
            finishDownload("The download was interrupted. The same code still works.", on: connection)
            return
        }
        progress = download.size == 0 ? 1 : Double(sent) / Double(download.size)

        DispatchQueue.global().async {
            let result = Result { try download.nextPart() }
            DispatchQueue.main.async {
                guard self.isOpen(connection) else { return }
                switch result {
                case .success(let part?):
                    connection.send(content: part, completion: .contentProcessed { error in
                        self.sendNextPart(of: download, sent: sent + UInt64(part.count), on: connection, error: error)
                    })
                case .success(nil):
                    connection.send(content: nil, contentContext: .finalMessage, isComplete: true,
                                    completion: .contentProcessed { _ in
                        self.finishDownload("\(download.name) was downloaded", on: connection)
                    })
                case .failure:
                    self.finishDownload("A file changed during the download. Download it again.", on: connection)
                }
            }
        }
    }

    private func isOpen(_ connection: NWConnection) -> Bool {
        return connections.contains { $0 === connection }
    }

    private func finishDownload(_ text: String, on connection: NWConnection) {
        if isOpen(connection) {
            isDownloading = false
            message = text
            stopIfTimeIsUp()
        }
        close(connection)
    }

    private func closeAllConnections() {
        let oldConnections = connections
        connections = []
        oldConnections.forEach { $0.cancel() }
    }

    private func close(_ connection: NWConnection) {
        connection.cancel()
        connections.removeAll { $0 === connection }
    }

    private func makeHeaders(status: String, type: String, size: UInt64, extra: String = "") -> Data {
        let text = "HTTP/1.1 \(status)\r\n"
            + "Content-Type: \(type)\r\n"
            + "Content-Length: \(size)\r\n"
            + extra
            + "Cache-Control: no-store\r\n"
            + "X-Content-Type-Options: nosniff\r\n"
            + "Content-Security-Policy: default-src 'none'; style-src 'unsafe-inline'; form-action 'self'; frame-ancestors 'none'\r\n"
            + "Connection: close\r\n\r\n"
        return Data(text.utf8)
    }
}
