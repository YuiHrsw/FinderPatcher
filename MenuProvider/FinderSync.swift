import Cocoa
import FinderSync
import Darwin

private struct OpenWithMenuItem: Codable {
    var id: UUID = UUID()
    var menuTitle: String = ""
    var application: String = ""

    private enum CodingKeys: String, CodingKey {
        case id
        case menuTitle
        case application
    }

    init(id: UUID = UUID(), menuTitle: String, application: String) {
        self.id = id
        self.menuTitle = menuTitle
        self.application = application
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = (try? container.decode(UUID.self, forKey: .id)) ?? UUID()
        menuTitle = (try? container.decode(String.self, forKey: .menuTitle)) ?? ""
        application = (try? container.decode(String.self, forKey: .application)) ?? ""
    }
}

private struct FinderMenuSettings: Codable {
    var newFileMenuEnabled: Bool = true
    var openWithMenuEnabled: Bool = true
    var openInTerminalEnabled: Bool = true
    var copyPathEnabled: Bool = true
    var newFileExtensions: [String] = ["txt", "md", "docx", "xlsx", "pptx"]
    var openWithItems: [OpenWithMenuItem] = [OpenWithMenuItem(menuTitle: "使用 VSCode 打开", application: "Visual Studio Code")]

    private enum CodingKeys: String, CodingKey {
        case newFileMenuEnabled
        case openWithMenuEnabled
        case openInTerminalEnabled
        case copyPathEnabled
        case newFileExtensions
        case openWithItems
    }

    static let `default` = FinderMenuSettings(
        newFileMenuEnabled: true,
        openWithMenuEnabled: true,
        openInTerminalEnabled: true,
        copyPathEnabled: true,
        newFileExtensions: ["txt", "md", "docx", "xlsx", "pptx"],
        openWithItems: [OpenWithMenuItem(id: UUID(), menuTitle: "在终端中打开", application: "Terminal")]
    )

    init(
        newFileMenuEnabled: Bool,
        openWithMenuEnabled: Bool,
        openInTerminalEnabled: Bool,
        copyPathEnabled: Bool,
        newFileExtensions: [String],
        openWithItems: [OpenWithMenuItem]
    ) {
        self.newFileMenuEnabled = newFileMenuEnabled
        self.openWithMenuEnabled = openWithMenuEnabled
        self.openInTerminalEnabled = openInTerminalEnabled
        self.copyPathEnabled = copyPathEnabled
        self.newFileExtensions = newFileExtensions
        self.openWithItems = openWithItems
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        newFileMenuEnabled = (try? c.decode(Bool.self, forKey: .newFileMenuEnabled)) ?? true
        openWithMenuEnabled = (try? c.decode(Bool.self, forKey: .openWithMenuEnabled)) ?? true
        openInTerminalEnabled = (try? c.decode(Bool.self, forKey: .openInTerminalEnabled)) ?? true
        copyPathEnabled = (try? c.decode(Bool.self, forKey: .copyPathEnabled)) ?? true
        newFileExtensions = (try? c.decode([String].self, forKey: .newFileExtensions)) ?? ["txt", "md", "docx", "xlsx", "pptx"]
        openWithItems = (try? c.decode([OpenWithMenuItem].self, forKey: .openWithItems)) ?? [OpenWithMenuItem(menuTitle: "在终端中打开", application: "Terminal")]
    }
}

class FinderSync: FIFinderSync {
    private let settingsFileName = "settings.json"
    private var openWithAppByTag: [Int: String] = [:]
    private var newFileExtByTag: [Int: String] = [:]

    override init() {
        super.init()
        FIFinderSyncController.default().directoryURLs = [URL(fileURLWithPath: "/")]
    }

    override func menu(for menuKind: FIMenuKind) -> NSMenu? {
        let menu = NSMenu(title: "")
        let selectedItems = FIFinderSyncController.default().selectedItemURLs() ?? []
        let selectingFiles = isSelectingFiles(items: selectedItems)
        let settings = loadSettings()
        openWithAppByTag.removeAll()
        newFileExtByTag.removeAll()

        if settings.newFileMenuEnabled, !selectingFiles, !settings.newFileExtensions.isEmpty {
            let newFileItem = NSMenuItem(title: "新建文件", action: nil, keyEquivalent: "")
            let subMenu = NSMenu()

            for (index, ext) in settings.newFileExtensions.enumerated() {
                let cleanedExt = ext
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                    .replacingOccurrences(of: ".", with: "")
                guard !cleanedExt.isEmpty else { continue }

                let item = NSMenuItem(title: "\(cleanedExt) 文件", action: #selector(handleNewFile(_:)), keyEquivalent: "")
                item.tag = 20_000 + index
                newFileExtByTag[item.tag] = cleanedExt
                item.target = self
                subMenu.addItem(item)
            }

            if !subMenu.items.isEmpty {
                newFileItem.submenu = subMenu
                menu.addItem(newFileItem)
            }
        }

        if settings.openWithMenuEnabled, !settings.openWithItems.isEmpty {
            for (index, item) in settings.openWithItems.enumerated() {
                let title = item.menuTitle.trimmingCharacters(in: .whitespacesAndNewlines)
                let app = item.application.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !title.isEmpty, !app.isEmpty else { continue }

                let menuItem = NSMenuItem(title: title, action: #selector(openInTerminal(_:)), keyEquivalent: "")
                menuItem.tag = 10_000 + index
                openWithAppByTag[menuItem.tag] = app
                menuItem.target = self
                menu.addItem(menuItem)
            }
        }

        if settings.copyPathEnabled {
            let item = NSMenuItem(title: "拷贝路径名称", action: #selector(copyPathToClipboard(_:)), keyEquivalent: "")
            item.target = self
            menu.addItem(item)
        }

        return menu
    }

    @objc func handleNewFile(_ sender: NSMenuItem) {
        guard let ext = newFileExtByTag[sender.tag] else { return }
        createNewFile(name: "untitled", ext: ext)
    }

    @objc func openWithCustomApp(_ sender: NSMenuItem) {
        let path = getTargetPaths().first ?? FIFinderSyncController.default().targetedURL()?.path ?? ""
        let appName = resolveOpenAppName(from: sender)
        guard !appName.isEmpty else { return }
        runShell(buildOpenCommand(app: appName, path: path))
    }

    @objc func openInTerminal(_ sender: NSMenuItem) {
        let path = getTargetPaths().first ?? FIFinderSyncController.default().targetedURL()?.path ?? ""
        let appName = openWithAppByTag[sender.tag]?.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolvedApp = (appName?.isEmpty == false) ? appName! : "Terminal"
        runShell("open -a '\(resolvedApp)' '\(path)'")
    }

    @objc func copyPathToClipboard(_ sender: NSMenuItem) {
        let urls = FIFinderSyncController.default().selectedItemURLs() ?? []
        let targetURLs = urls.isEmpty ? [FIFinderSyncController.default().targetedURL()].compactMap { $0 } : urls
        let pathString = targetURLs.map { $0.path }.joined(separator: "\n")
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(pathString, forType: .string)
    }

    private func createNewFile(name: String, ext: String) {
        let unixTimestamp = Int(Date().timeIntervalSince1970)
        let fullFileName = "\(name)_\(unixTimestamp).\(ext)"
        runShell("touch \"\(fullFileName)\"")
    }

    private func runShell(_ script: String) {
        guard let targetURL = FIFinderSyncController.default().targetedURL() else { return }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/zsh")
        process.currentDirectoryURL = targetURL
        process.arguments = ["-c", script]
        try? process.run()
    }

    private func buildOpenCommand(app: String, path: String) -> String {
        let appEscaped = shellSingleQuoted(app)
        let pathEscaped = shellSingleQuoted(path)
        let lower = app.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        if lower == "vscode" || lower.contains("visual studio code") {
            return "open -b com.microsoft.VSCode \(pathEscaped) || open -a \(appEscaped) \(pathEscaped)"
        }
        return "open -a \(appEscaped) \(pathEscaped)"
    }

    private func resolveOpenAppName(from item: NSMenuItem) -> String {
        if let string = item.representedObject as? String {
            let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty { return trimmed }
        }
        if let nsString = item.representedObject as? NSString {
            let trimmed = String(nsString).trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty { return trimmed }
        }
        return item.title.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func shellSingleQuoted(_ raw: String) -> String {
        "'\(raw.replacingOccurrences(of: "'", with: "'\\''"))'"
    }

    private func isSelectingFiles(items: [URL]) -> Bool {
        guard !items.isEmpty else { return false }
        for url in items {
            var isDirectory: ObjCBool = false
            if FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory), !isDirectory.boolValue {
                return true
            }
        }
        return false
    }

    private func getTargetPaths() -> [String] {
        FIFinderSyncController.default().selectedItemURLs()?.map { $0.path } ?? []
    }

    private func loadSettings() -> FinderMenuSettings {
        for fileURL in settingsFileURLs() {
            guard let data = try? Data(contentsOf: fileURL) else { continue }
            if let decoded = try? JSONDecoder().decode(FinderMenuSettings.self, from: data) {
                return decoded
            }
        }
        return .default
    }

    private func settingsFileURLs() -> [URL] {
        var urls: [URL] = []

        func appendSettingsPath(for home: URL) {
            urls.append(
                home
                    .appendingPathComponent(".config", isDirectory: true)
                    .appendingPathComponent("FinderPatcher", isDirectory: true)
                    .appendingPathComponent(settingsFileName, isDirectory: false)
            )
        }

        let fmHome = FileManager.default.homeDirectoryForCurrentUser
        appendSettingsPath(for: fmHome)

        let envHomePath = ProcessInfo.processInfo.environment["HOME"] ?? NSHomeDirectory()
        let envHome = URL(fileURLWithPath: envHomePath, isDirectory: true)
        appendSettingsPath(for: envHome)

        let userName = NSUserName()
        if !userName.isEmpty {
            let usersHome = URL(fileURLWithPath: "/Users/\(userName)", isDirectory: true)
            appendSettingsPath(for: usersHome)
        }

        if let pw = getpwuid(getuid()), let cString = pw.pointee.pw_dir {
            let pwHomePath = String(cString: cString)
            let pwHome = URL(fileURLWithPath: pwHomePath, isDirectory: true)
            appendSettingsPath(for: pwHome)
        }

        return Array(Set(urls))
    }
}
