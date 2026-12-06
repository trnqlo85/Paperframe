import Cocoa
import WebKit
import UniformTypeIdentifiers

final class PaperPrintView: NSView {
    private let images: [NSImage]
    private let pageSizePt: NSSize

    init(images: [NSImage], pageSizePt: NSSize) {
        self.images = images
        self.pageSizePt = pageSizePt
        let totalHeight = pageSizePt.height * CGFloat(max(1, images.count))
        super.init(frame: NSRect(x: 0, y: 0, width: pageSizePt.width, height: totalHeight))
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var isFlipped: Bool { true }

    override func knowsPageRange(_ range: NSRangePointer) -> Bool {
        range.pointee = NSRange(location: 1, length: max(1, images.count))
        return true
    }

    override func rectForPage(_ page: Int) -> NSRect {
        let index = max(0, page - 1)
        return NSRect(
            x: 0,
            y: CGFloat(index) * pageSizePt.height,
            width: pageSizePt.width,
            height: pageSizePt.height
        )
    }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.white.setFill()
        dirtyRect.fill()

        for (index, image) in images.enumerated() {
            let pageRect = rectForPage(index + 1)
            guard pageRect.intersects(dirtyRect) else { continue }
            image.draw(
                in: pageRect,
                from: .zero,
                operation: .sourceOver,
                fraction: 1.0,
                respectFlipped: true,
                hints: [.interpolation: NSImageInterpolation.high]
            )
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate, WKScriptMessageHandler, WKNavigationDelegate {
    private var window: NSWindow!
    private var webView: WKWebView!
    private var pendingURLs: [URL] = []
    private var isWebViewReady = false

    private let updateChecker = UpdateChecker()
    private let geminiEnhancer = GeminiEnhancer()
    private var autoCheckMenuItem: NSMenuItem?
    private var showRulersMenuItem: NSMenuItem?

    func applicationDidFinishLaunching(_ notification: Notification) {
        updateChecker.onUpdateAvailable = { [weak self] payload in
            self?.pushUpdateBanner(payload)
        }

        buildMenuBar()
        buildWindow()

        for arg in CommandLine.arguments.dropFirst() {
            let url = URL(fileURLWithPath: arg)
            if FileManager.default.fileExists(atPath: url.path) {
                pendingURLs.append(url)
            }
        }

        if let htmlURL = Bundle.main.url(forResource: "index", withExtension: "html") {
            webView.loadFileURL(htmlURL, allowingReadAccessTo: htmlURL.deletingLastPathComponent())
        } else {
            let alert = NSAlert()
            alert.messageText = "Missing Resource"
            alert.informativeText = "Could not find index.html inside Paperframe.app."
            alert.runModal()
        }

        showMainWindow()
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        pendingURLs.append(contentsOf: urls)
        if window != nil {
            showMainWindow()
        }
        if isWebViewReady {
            flushPendingURLs()
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            showMainWindow()
        }
        return true
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return false
    }

    private func showMainWindow() {
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func buildWindow() {
        let contentRect = NSRect(x: 0, y: 0, width: 1280, height: 860)
        window = NSWindow(
            contentRect: contentRect,
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "Paperframe"
        window.minSize = NSSize(width: 960, height: 660)
        window.appearance = NSAppearance(named: .darkAqua)
        window.backgroundColor = NSColor(calibratedRed: 0.047, green: 0.078, blue: 0.106, alpha: 1.0)
        window.titlebarAppearsTransparent = true
        window.isReleasedWhenClosed = false
        window.center()

        let config = WKWebViewConfiguration()
        config.userContentController.add(self, name: "paperframe")
        config.preferences.setValue(true, forKey: "allowFileAccessFromFileURLs")

        webView = WKWebView(frame: contentRect, configuration: config)
        webView.navigationDelegate = self
        webView.setValue(false, forKey: "drawsBackground")
        window.contentView = webView
    }

    private func buildMenuBar() {
        let mainMenu = NSMenu()
        NSApp.mainMenu = mainMenu

        // App menu
        let appMenuItem = NSMenuItem()
        mainMenu.addItem(appMenuItem)
        let appMenu = NSMenu()
        appMenuItem.submenu = appMenu
        appMenu.addItem(withTitle: "About Paperframe", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        appMenu.addItem(NSMenuItem.separator())
        appMenu.addItem(withTitle: "Check for Updates…", action: #selector(menuCheckForUpdates(_:)), keyEquivalent: "")
        let autoItem = NSMenuItem(
            title: "Check for Updates Automatically",
            action: #selector(menuToggleAutoUpdates(_:)),
            keyEquivalent: ""
        )
        autoItem.state = updateChecker.isAutoCheckEnabled ? .on : .off
        appMenu.addItem(autoItem)
        autoCheckMenuItem = autoItem
        appMenu.addItem(withTitle: "Gemini API Key…", action: #selector(menuOpenApiKeyModal(_:)), keyEquivalent: "")
        appMenu.addItem(NSMenuItem.separator())
        appMenu.addItem(withTitle: "Hide Paperframe", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        let hideOthersItem = appMenu.addItem(withTitle: "Hide Others", action: #selector(NSApplication.hideOtherApplications(_:)), keyEquivalent: "h")
        hideOthersItem.keyEquivalentModifierMask = [.command, .option]
        appMenu.addItem(withTitle: "Show All", action: #selector(NSApplication.unhideAllApplications(_:)), keyEquivalent: "")
        appMenu.addItem(NSMenuItem.separator())
        appMenu.addItem(withTitle: "Quit Paperframe", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")

        // File menu
        let fileMenuItem = NSMenuItem()
        mainMenu.addItem(fileMenuItem)
        let fileMenu = NSMenu(title: "File")
        fileMenuItem.submenu = fileMenu
        fileMenu.addItem(withTitle: "Open Images…", action: #selector(menuOpenFiles(_:)), keyEquivalent: "o")
        fileMenu.addItem(NSMenuItem.separator())
        let previewItem = fileMenu.addItem(withTitle: "Open in Preview", action: #selector(menuOpenInPreview(_:)), keyEquivalent: "P")
        previewItem.keyEquivalentModifierMask = [.command, .shift]
        fileMenu.addItem(withTitle: "Print…", action: #selector(menuPrint(_:)), keyEquivalent: "p")
        fileMenu.addItem(withTitle: "Save 300 DPI PNG…", action: #selector(menuSavePng(_:)), keyEquivalent: "s")
        fileMenu.addItem(NSMenuItem.separator())
        let resetItem = fileMenu.addItem(withTitle: "Reset All", action: #selector(menuResetAll(_:)), keyEquivalent: "R")
        resetItem.keyEquivalentModifierMask = [.command, .shift]
        fileMenu.addItem(NSMenuItem.separator())
        fileMenu.addItem(withTitle: "Close Window", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")

        // Edit menu (required for clipboard and editing inside WKWebView inputs)
        let editMenuItem = NSMenuItem()
        mainMenu.addItem(editMenuItem)
        let editMenu = NSMenu(title: "Edit")
        editMenuItem.submenu = editMenu
        editMenu.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        editMenu.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "Z")
        editMenu.addItem(NSMenuItem.separator())
        editMenu.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")

        // View menu
        let viewMenuItem = NSMenuItem()
        mainMenu.addItem(viewMenuItem)
        let viewMenu = NSMenu(title: "View")
        viewMenuItem.submenu = viewMenu
        let rulersItem = NSMenuItem(
            title: "Show Rulers",
            action: #selector(menuToggleRulers(_:)),
            keyEquivalent: "r"
        )
        rulersItem.state = .on
        viewMenu.addItem(rulersItem)
        showRulersMenuItem = rulersItem

        // Window menu
        let windowMenuItem = NSMenuItem()
        mainMenu.addItem(windowMenuItem)
        let windowMenu = NSMenu(title: "Window")
        windowMenuItem.submenu = windowMenu
        windowMenu.addItem(withTitle: "Minimize", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        windowMenu.addItem(withTitle: "Zoom", action: #selector(NSWindow.performZoom(_:)), keyEquivalent: "")
        NSApp.windowsMenu = windowMenu
    }

    @objc private func menuOpenFiles(_ sender: Any?) {
        openFilesPanel()
    }

    @objc private func menuSavePng(_ sender: Any?) {
        webView.evaluateJavaScript("window.paperframeRequestSavePng && window.paperframeRequestSavePng();", completionHandler: nil)
    }

    @objc private func menuOpenInPreview(_ sender: Any?) {
        webView.evaluateJavaScript("window.paperframeRequestOpenPreview && window.paperframeRequestOpenPreview();", completionHandler: nil)
    }

    @objc private func menuPrint(_ sender: Any?) {
        webView.evaluateJavaScript("window.paperframeRequestPrint && window.paperframeRequestPrint();", completionHandler: nil)
    }

    @objc private func menuResetAll(_ sender: Any?) {
        webView.evaluateJavaScript("window.paperframeRequestResetAll && window.paperframeRequestResetAll();", completionHandler: nil)
    }

    @objc private func menuCheckForUpdates(_ sender: Any?) {
        updateChecker.checkNow(manual: true)
    }

    @objc private func menuToggleAutoUpdates(_ sender: Any?) {
        let next = !updateChecker.isAutoCheckEnabled
        updateChecker.isAutoCheckEnabled = next
        autoCheckMenuItem?.state = next ? .on : .off
    }

    @objc private func menuOpenApiKeyModal(_ sender: Any?) {
        showMainWindow()
        webView.evaluateJavaScript("window.paperframeOpenApiKeyModal && window.paperframeOpenApiKeyModal();", completionHandler: nil)
    }

    @objc private func menuToggleRulers(_ sender: NSMenuItem?) {
        webView.evaluateJavaScript("window.paperframeToggleRulers && window.paperframeToggleRulers();", completionHandler: nil)
    }

    private func openFilesPanel() {
        showMainWindow()
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.allowedContentTypes = [.image]
        panel.beginSheetModal(for: window) { [weak self] response in
            guard let self else { return }
            if response == .OK {
                self.injectImageURLs(panel.urls)
            } else {
                self.webView.evaluateJavaScript("window.paperframeOpenCancelled && window.paperframeOpenCancelled();", completionHandler: nil)
            }
        }
    }

    private func flushPendingURLs() {
        guard !pendingURLs.isEmpty else { return }
        let urls = pendingURLs
        pendingURLs.removeAll()
        injectImageURLs(urls)
    }

    private func pushNativeState() {
        let payload: [String: Any] = [
            "hasApiKey": geminiEnhancer.hasApiKey(),
            "maskedKey": geminiEnhancer.maskedKey(),
            "appVersion": updateChecker.currentVersion,
            "arch": updateChecker.architectureTag
        ]
        webView.callAsyncJavaScript(
            "window.paperframeInitNative && window.paperframeInitNative(payload);",
            arguments: ["payload": payload],
            in: nil,
            in: .page,
            completionHandler: nil
        )
    }

    private func pushUpdateBanner(_ payload: [String: Any]) {
        guard isWebViewReady else { return }
        webView.callAsyncJavaScript(
            "window.paperframeUpdateAvailable && window.paperframeUpdateAvailable(payload);",
            arguments: ["payload": payload],
            in: nil,
            in: .page,
            completionHandler: nil
        )
    }

    private func injectImageURLs(_ urls: [URL]) {
        for url in urls {
            guard url.isFileURL,
                  let data = try? Data(contentsOf: url) else { continue }
            let mime = mimeType(for: url)
            let b64 = data.base64EncodedString()
            let payload: [String: Any] = [
                "name": url.lastPathComponent,
                "src": "data:\(mime);base64,\(b64)"
            ]
            webView.callAsyncJavaScript(
                "window.paperframeAddImage(payload);",
                arguments: ["payload": payload],
                in: nil,
                in: .page,
                completionHandler: nil
            )
        }
    }

    private func mimeType(for url: URL) -> String {
        if let utType = UTType(filenameExtension: url.pathExtension),
           let mime = utType.preferredMIMEType {
            return mime
        }
        return "image/png"
    }

    private func decodeDataURL(_ dataURL: String) -> Data? {
        guard let comma = dataURL.firstIndex(of: ",") else { return nil }
        let b64 = String(dataURL[dataURL.index(after: comma)...])
        return Data(base64Encoded: b64, options: .ignoreUnknownCharacters)
    }

    private func sendEnhanceResult(requestId: String, ok: Bool, imageDataUrl: String? = nil, error: String? = nil) {
        var payload: [String: Any] = [
            "requestId": requestId,
            "ok": ok
        ]
        if let imageDataUrl {
            payload["imageDataUrl"] = imageDataUrl
        }
        if let error {
            payload["error"] = error
        }
        webView.callAsyncJavaScript(
            "window.paperframeEnhanceResult && window.paperframeEnhanceResult(payload);",
            arguments: ["payload": payload],
            in: nil,
            in: .page,
            completionHandler: nil
        )
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard let body = message.body as? [String: Any],
              let action = body["action"] as? String else { return }

        switch action {
        case "ready":
            isWebViewReady = true
            pushNativeState()
            flushPendingURLs()
            updateChecker.checkIfDue()

        case "openFiles":
            openFilesPanel()

        case "print":
            guard let pageURLs = body["pages"] as? [String],
                  let widthMm = (body["widthMm"] as? NSNumber)?.doubleValue,
                  let heightMm = (body["heightMm"] as? NSNumber)?.doubleValue else { return }
            let isLandscape = (body["landscape"] as? Bool) ?? false

            let images: [NSImage] = pageURLs.compactMap { urlStr in
                guard let data = decodeDataURL(urlStr) else { return nil }
                return NSImage(data: data)
            }
            guard !images.isEmpty else { return }
            runNativePrint(images: images, widthMm: widthMm, heightMm: heightMm, isLandscape: isLandscape)

        case "savePng":
            guard let dataURL = body["image"] as? String,
                  let data = decodeDataURL(dataURL) else { return }
            let suggestedName = (body["suggestedName"] as? String) ?? "paperframe.png"
            savePngWithPanel(data: data, suggestedName: suggestedName)

        case "openInPreview":
            guard let dataURL = body["image"] as? String,
                  let data = decodeDataURL(dataURL) else { return }
            let suggestedName = (body["suggestedName"] as? String) ?? "paperframe.png"
            openPngInPreview(data: data, suggestedName: suggestedName)

        case "saveApiKey":
            if let key = body["apiKey"] as? String {
                try? geminiEnhancer.saveApiKey(key)
            }
            pushNativeState()

        case "clearApiKey":
            geminiEnhancer.clearApiKey()
            pushNativeState()

        case "localEnhanceImage":
            guard let requestId = body["requestId"] as? String,
                  let dataUrl = body["dataUrl"] as? String else { return }
            LocalEnhancer.enhance(dataUrl: dataUrl) { [weak self] result in
                switch result {
                case .success(let enhancedUrl):
                    self?.sendEnhanceResult(requestId: requestId, ok: true, imageDataUrl: enhancedUrl)
                case .failure(let err):
                    self?.sendEnhanceResult(requestId: requestId, ok: false, error: err.localizedDescription)
                }
            }

        case "enhanceImage":
            guard let requestId = body["requestId"] as? String,
                  let dataUrl = body["dataUrl"] as? String else { return }
            let resolution = (body["resolution"] as? String) ?? "2K"
            geminiEnhancer.enhance(dataUrl: dataUrl, resolution: resolution) { [weak self] result in
                switch result {
                case .success(let enhancedUrl):
                    self?.sendEnhanceResult(requestId: requestId, ok: true, imageDataUrl: enhancedUrl)
                case .failure(let err):
                    self?.sendEnhanceResult(requestId: requestId, ok: false, error: err.localizedDescription)
                }
            }

        case "openExternalUrl":
            guard let urlStr = body["url"] as? String,
                  let url = URL(string: urlStr),
                  url.scheme?.lowercased() == "https" else { return }
            NSWorkspace.shared.open(url)

        case "checkForUpdates":
            updateChecker.checkNow(manual: true)

        case "syncRulerMenu":
            if let visible = body["visible"] as? Bool {
                showRulersMenuItem?.state = visible ? .on : .off
            }

        default:
            break
        }
    }

    private func runNativePrint(images: [NSImage], widthMm: Double, heightMm: Double, isLandscape: Bool) {
        let ptPerMm = 72.0 / 25.4
        let pageSizePt = NSSize(width: widthMm * ptPerMm, height: heightMm * ptPerMm)

        let printView = PaperPrintView(images: images, pageSizePt: pageSizePt)
        let printInfo = NSPrintInfo.shared.copy() as! NSPrintInfo
        // Set orientation before paperSize because NSPrintInfo swaps paperSize dimensions when orientation changes
        printInfo.orientation = isLandscape ? .landscape : .portrait
        printInfo.paperSize = pageSizePt
        printInfo.leftMargin = 0
        printInfo.rightMargin = 0
        printInfo.topMargin = 0
        printInfo.bottomMargin = 0
        printInfo.scalingFactor = 1.0
        printInfo.horizontalPagination = .clip
        printInfo.verticalPagination = .automatic
        printInfo.isHorizontallyCentered = true
        printInfo.isVerticallyCentered = true

        let op = NSPrintOperation(view: printView, printInfo: printInfo)
        op.showsPrintPanel = true
        op.showsProgressPanel = true
        op.runModal(for: window, delegate: nil, didRun: nil, contextInfo: nil)
    }

    private func savePngWithPanel(data: Data, suggestedName: String) {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        panel.nameFieldStringValue = suggestedName
        panel.beginSheetModal(for: window) { response in
            guard response == .OK, let url = panel.url else { return }
            try? data.write(to: url, options: .atomic)
        }
    }

    private func openPngInPreview(data: Data, suggestedName: String) {
        let cacheDir = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Caches/Paperframe", isDirectory: true)
        try? FileManager.default.createDirectory(at: cacheDir, withIntermediateDirectories: true)
        let safeName = URL(fileURLWithPath: suggestedName).lastPathComponent
        let fileURL = cacheDir.appendingPathComponent(safeName)
        do {
            try data.write(to: fileURL, options: .atomic)
            if let previewURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.Preview") {
                let cfg = NSWorkspace.OpenConfiguration()
                NSWorkspace.shared.open([fileURL], withApplicationAt: previewURL, configuration: cfg, completionHandler: nil)
            } else {
                NSWorkspace.shared.open(fileURL)
            }
        } catch {
            // Ignore write errors
        }
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.regular)
let delegate = AppDelegate()
app.delegate = delegate
app.run()
