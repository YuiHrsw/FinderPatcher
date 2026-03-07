import Cocoa
import FinderSync

class FinderSync: FIFinderSync {

    override init() {
        super.init()
        FIFinderSyncController.default().directoryURLs = [URL(fileURLWithPath: "/")]
    }

    // 1. 定义后缀映射表 (按顺序对应 tag)
    private let extensions = ["txt", "md", "docx", "xlsx", "pptx"]

    // MARK: - 菜单构建
    
    override func menu(for menuKind: FIMenuKind) -> NSMenu? {
        let menu = NSMenu(title: "")
        let selectedItems = FIFinderSyncController.default().selectedItemURLs() ?? []
        
        if !isSelectingFiles(items: selectedItems) {
            let newFileItem = NSMenuItem(title: "新建文件", action: nil, keyEquivalent: "")
            let subMenu = NSMenu()
            
            for (index, ext) in extensions.enumerated() {
                let item = NSMenuItem(title: "\(ext) 文件",
                                     action: #selector(handleNewFile(_:)),
                                     keyEquivalent: "")
                item.tag = index
                subMenu.addItem(item)
            }
            
            newFileItem.submenu = subMenu
            menu.addItem(newFileItem)
        }

        menu.addItem(withTitle: "使用 VSCode 打开", action: #selector(openInVSCode(_:)), keyEquivalent: "")

        if !isSelectingFiles(items: selectedItems) {
             menu.addItem(withTitle: "在终端中打开", action: #selector(openInTerminal(_:)), keyEquivalent: "")
        }
        
        menu.addItem(withTitle: "拷贝路径名称", action: #selector(copyPathToClipboard(_:)), keyEquivalent: "")

        return menu
    }

    @objc func handleNewFile(_ sender: NSMenuItem) {
        guard sender.tag >= 0 && sender.tag < extensions.count else { return }
        let ext = extensions[sender.tag]
        createNewFile(name: "untitled", ext: ext)
    }

    private func isSelectingFiles(items: [URL]) -> Bool {
        guard !items.isEmpty else { return false }
        for url in items {
            var isDirectory: ObjCBool = false
            if FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory) {
                if !isDirectory.boolValue { return true }
            }
        }
        return false
    }

    @objc func copyPathToClipboard(_ sender: NSMenuItem) {
        let urls = FIFinderSyncController.default().selectedItemURLs() ?? []
        let targetURLs = urls.isEmpty ? [FIFinderSyncController.default().targetedURL()].compactMap { $0 } : urls
        let pathString = targetURLs.map { $0.path }.joined(separator: "\n")
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(pathString, forType: .string)
    }

    @objc func openInVSCode(_ sender: NSMenuItem) {
        let path = getTargetPaths().first ?? FIFinderSyncController.default().targetedURL()?.path ?? ""
        runShell("open -a 'Visual Studio Code' '\(path)'")
    }

    @objc func openInTerminal(_ sender: NSMenuItem) {
        let path = getTargetPaths().first ?? FIFinderSyncController.default().targetedURL()?.path ?? ""
        runShell("open -a Terminal '\(path)'")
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

    private func getTargetPaths() -> [String] {
        return FIFinderSyncController.default().selectedItemURLs()?.map { $0.path } ?? []
    }
}
