import Foundation

// The pages shown in the browser on the other computer.
enum WebPage {
    static func codeForm(error: String = "") -> String {
        let errorText = error.isEmpty ? "" : "<p class=\"error\" id=\"error\" role=\"alert\">\(error)</p>"
        return smallPage(title: "Enter access code", content: """
            <p>The six-digit code is shown in AutoShare on the device that is sharing.</p>
            <form method="post" action="/">
              <label for="code">Access code</label>
              <input id="code" name="code" class="\(error.isEmpty ? "" : "wrong")" inputmode="numeric" maxlength="7" autocomplete="off" autofocus required>
              \(errorText)
              <button class="main">Continue</button>
            </form>
            """)
    }

    static func message(title: String, text: String) -> String {
        return smallPage(title: title, content: "<p>\(text)</p>")
    }

    static func itemList(_ items: [SharedItem], code: String, stopTime: Date?) -> String {
        var rows = ""
        for (number, item) in items.enumerated() {
            rows += """
                <tr>
                  <td class="name">\(item.isFolder ? folderIcon : fileIcon)<span>\(escape(item.url.lastPathComponent))</span></td>
                  <td class="extra">\(escape(item.typeText))</td>
                  <td class="extra">\(item.modifiedText)</td>
                  <td class="number">\(item.sizeText)</td>
                  <td class="action"><button name="file" value="\(number)" aria-label="Download \(escape(item.url.lastPathComponent))">Download</button></td>
                </tr>
                """
        }

        let count = items.count == 1 ? "1 item" : "\(items.count) items"
        let untilText = stopTime.map { " until " + clockText($0) } ?? ""
        let downloadAll = items.count == 1 ? "" : "<button class=\"main\" name=\"file\" value=\"all\">Download all</button>"
        let zipNote = items.count == 1 && !items[0].isFolder ? "" : " Folders and Download all arrive as zip files."

        return page(title: "Shared items", content: """
            <main class="wide">
              <form method="post" action="/">
                <input type="hidden" name="code" value="\(code)">
                <div class="heading">
                  <div><h1>Shared items</h1><p>\(count) available\(untilText).\(zipNote)</p></div>
                  \(downloadAll)
                </div>
                <table>
                  <thead><tr><th>Name</th><th class="extra">Type</th><th class="extra">Modified</th><th class="number">Size</th><th><span class="hidden">Action</span></th></tr></thead>
                  <tbody>\(rows)</tbody>
                </table>
              </form>
            </main>
            """)
    }

    static func clockText(_ time: Date) -> String {
        return time.formatted(.dateTime.hour().minute().locale(Locale(identifier: "en_GB")))
    }

    // MARK: Parts used by every page

    private static func smallPage(title: String, content: String) -> String {
        return page(title: title, content: "<main class=\"small\"><h1>\(title)</h1>\(content)</main>")
    }

    private static func page(title: String, content: String) -> String {
        return """
            <!DOCTYPE html>
            <html lang="en">
            <head>
            <meta charset="utf-8">
            <meta name="viewport" content="width=device-width, initial-scale=1">
            <title>\(title) - AutoShare</title>
            <style>\(style)</style>
            </head>
            <body>
            <header>\(logo)<strong>AutoShare</strong></header>
            \(content)
            <footer>Files come directly from the sharing device over your local network. The connection is not encrypted.<br>AutoShare \(AppVersion.number)</footer>
            </body>
            </html>
            """
    }

    // Stops a file name from being read as part of the page's code.
    private static func escape(_ text: String) -> String {
        return text
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
    }

    private static let logo = "<svg width=\"18\" height=\"18\" viewBox=\"0 0 18 18\" aria-hidden=\"true\"><path d=\"M17 1 1 7.5l5.5 2.6zM17 1l-6.6 16-3-6.2z\"/></svg>"
    private static let fileIcon = "<svg width=\"16\" height=\"16\" viewBox=\"0 0 16 16\" aria-hidden=\"true\"><path d=\"M3.5 1.5h6l3 3v10h-9zM9.5 1.5v3h3\"/></svg>"
    private static let folderIcon = "<svg width=\"16\" height=\"16\" viewBox=\"0 0 16 16\" aria-hidden=\"true\"><path d=\"M1.5 13.5v-11h5l1.5 2h6.5v9z\"/></svg>"

    private static let style = """
        :root { color-scheme: light dark;
          --ground: light-dark(#f4f5f6, #16181b); --panel: light-dark(#fff, #1e2125);
          --text: light-dark(#1b1d21, #e8eaed); --quiet: light-dark(#5a6068, #a2a9b2);
          --line: light-dark(#d9dce0, #353a41); --field: light-dark(#80868e, #757c86);
          --blue: light-dark(#0b5cc4, #7db4ff); --blue-dark: light-dark(#094a9e, #a5cbff);
          --on-blue: light-dark(#fff, #0d1b2e); --hover: light-dark(#f4f6f9, #262a30); --red: light-dark(#b3261e, #ff9d94); }
        * { box-sizing: border-box; }
        body { margin: 0; min-height: 100vh; display: flex; flex-direction: column; background: var(--ground); color: var(--text);
          font: 14px/20px "Segoe UI Variable Text", "Segoe UI", system-ui, -apple-system, sans-serif; }
        header { display: flex; align-items: center; gap: 10px; height: 48px; padding: 0 24px; background: var(--panel); border-bottom: 1px solid var(--line); }
        header strong { font-weight: 600; }
        header path { fill: var(--blue); }
        h1 { margin: 0; font-size: 20px; line-height: 28px; font-weight: 600; }
        p { margin: 4px 0 0; color: var(--quiet); }
        main { background: var(--panel); border: 1px solid var(--line); }
        .small { width: calc(100% - 32px); max-width: 400px; margin: 12vh auto 0; padding: 28px; }
        .wide { width: calc(100% - 48px); max-width: 1080px; margin: 24px auto 0; }
        label { display: block; margin: 20px 0 4px; font-weight: 600; }
        input { display: block; width: 100%; height: 36px; padding: 0 10px; font: 16px/20px Consolas, ui-monospace, monospace; letter-spacing: 2px;
          color: inherit; background: var(--panel); border: 1px solid var(--field); border-radius: 2px; }
        input.wrong { border-color: var(--red); }
        .error { color: var(--red); }
        button { height: 32px; padding: 0 14px; font: inherit; font-weight: 600; color: var(--blue); background: none; border: 1px solid transparent; border-radius: 2px; cursor: pointer; }
        button:hover { background: var(--hover); border-color: var(--line); }
        button.main { color: var(--on-blue); background: var(--blue); }
        button.main:hover { background: var(--blue-dark); border-color: transparent; }
        .small button { margin-top: 20px; }
        :focus-visible { outline: 2px solid var(--blue); outline-offset: 1px; }
        .heading { display: flex; flex-wrap: wrap; justify-content: space-between; align-items: center; gap: 12px; padding: 16px 20px; }
        table { width: 100%; border-collapse: collapse; }
        th { padding: 8px 12px; text-align: left; font-size: 12px; line-height: 16px; font-weight: 600; color: var(--quiet); background: var(--ground); border: solid var(--line); border-width: 1px 0; }
        td { padding: 6px 12px; border-bottom: 1px solid var(--line); }
        tbody tr:last-child td { border-bottom: 0; }
        tbody tr:hover { background: var(--hover); }
        th:first-child, td:first-child { padding-left: 20px; }
        td.extra { color: var(--quiet); white-space: nowrap; }
        .name { overflow-wrap: anywhere; }
        td.name:first-child { padding-left: 46px; }
        .name svg { vertical-align: -3px; margin: 0 10px 0 -26px; }
        .name path { fill: none; stroke: var(--quiet); }
        .number { text-align: right; white-space: nowrap; font-variant-numeric: tabular-nums; }
        .action { width: 1px; }
        .hidden { position: absolute; width: 1px; height: 1px; overflow: hidden; clip-path: inset(50%); }
        footer { margin-top: auto; padding: 24px; font-size: 12px; line-height: 16px; color: var(--quiet); }
        @media (max-width: 640px) { .extra { display: none; } .wide { width: 100%; margin-top: 0; border-width: 0 0 1px; } .action button { height: 40px; } }
        """
}
