import AppKit
import WebKit

final class TingQiao: NSObject, NSApplicationDelegate, WKUIDelegate, WKNavigationDelegate, WKDownloadDelegate {
    private let url = URL(string: "http://127.0.0.1:19331/")!
    private var window: NSWindow!
    private var webView: WKWebView!
    private let importDirectory = FileManager.default.temporaryDirectory
        .appendingPathComponent("TingQiao-" + UUID().uuidString, isDirectory: true)

    func applicationWillTerminate(_ notification: Notification) {
        try? FileManager.default.removeItem(at: importDirectory)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        installMainMenu()
        webView = WKWebView()
        webView.uiDelegate = self
        webView.navigationDelegate = self
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1280, height: 850),
                          styleMask: [.titled, .closable, .miniaturizable, .resizable],
                          backing: .buffered, defer: false)
        window.title = "听桥"
        window.contentView = webView
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)

        let launcher = Process()
        // The bundle lives in <project>/dist alongside the existing Python installation.
        let root = Bundle.main.bundleURL.deletingLastPathComponent().deletingLastPathComponent()
        launcher.executableURL = root.appendingPathComponent(".venv/bin/python")
        launcher.arguments = [root.appendingPathComponent("app/launch.pyw").path, "--server-only"]
        launcher.terminationHandler = { process in
            DispatchQueue.main.async {
                if process.terminationStatus == 0 {
                    self.webView.load(URLRequest(url: self.url))
                } else {
                    self.showError("无法启动听桥服务。请查看安装目录下的 logs/server-error.log。")
                }
            }
        }
        do {
            try launcher.run()
        } catch {
            showError(error.localizedDescription)
        }
    }

    private func showError(_ message: String) {
        let alert = NSAlert()
        alert.messageText = "听桥"
        alert.informativeText = message
        alert.beginSheetModal(for: window)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    func webView(_ webView: WKWebView, runOpenPanelWith parameters: WKOpenPanelParameters,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping ([URL]?) -> Void) {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = parameters.allowsMultipleSelection
        panel.canChooseDirectories = parameters.allowsDirectories
        panel.beginSheetModal(for: window) { response in
            guard response == .OK else {
                completionHandler(nil)
                return
            }
            do {
                let folder = self.importDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                let copies = try panel.urls.enumerated().map { index, source in
                    let fileFolder = folder.appendingPathComponent(String(index), isDirectory: true)
                    try FileManager.default.createDirectory(at: fileFolder, withIntermediateDirectories: false)
                    let destination = fileFolder.appendingPathComponent(source.lastPathComponent)
                    let accessed = source.startAccessingSecurityScopedResource()
                    defer { if accessed { source.stopAccessingSecurityScopedResource() } }
                    try FileManager.default.copyItem(at: source, to: destination)
                    return destination
                }
                completionHandler(copies)
            } catch {
                completionHandler(nil)
                self.showError("无法读取选中的录音。\n" + error.localizedDescription)
            }
        }
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        if navigationAction.shouldPerformDownload {
            decisionHandler(.download)
        } else {
            decisionHandler(.allow)
        }
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationResponse: WKNavigationResponse,
                 decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
        let response = navigationResponse.response as? HTTPURLResponse
        let disposition = response?.value(forHTTPHeaderField: "Content-Disposition") ?? ""
        decisionHandler(disposition.lowercased().hasPrefix("attachment") || !navigationResponse.canShowMIMEType ? .download : .allow)
    }

    func webView(_ webView: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) {
        download.delegate = self
    }

    func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) {
        download.delegate = self
    }

    func download(_ download: WKDownload, decideDestinationUsing response: URLResponse,
                  suggestedFilename: String, completionHandler: @escaping (URL?) -> Void) {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = suggestedFilename
        panel.beginSheetModal(for: window) { result in
            completionHandler(result == .OK ? panel.url : nil)
        }
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        showError(error.localizedDescription)
    }
}

let app = NSApplication.shared
let delegate = TingQiao()
app.delegate = delegate
app.setActivationPolicy(.regular)
app.run()
