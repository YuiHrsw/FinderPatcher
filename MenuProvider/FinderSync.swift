import Cocoa
import FinderSync

class FinderSync: FIFinderSync {

    override init() {
        super.init()
        FIFinderSyncController.default().directoryURLs = [URL(fileURLWithPath: "/")]
    }

    // MARK: - 菜单构建
    
    override func menu(for menuKind: FIMenuKind) -> NSMenu? {
        let menu = NSMenu(title: "")

        let newFileItem = NSMenuItem(title: "新建文件", action: nil, keyEquivalent: "")
        
        let subMenu = NSMenu()
        subMenu.addItem(withTitle: "纯文本文件 (.txt)", action: #selector(createNewTxt(_:)), keyEquivalent: "")
        subMenu.addItem(withTitle: "Markdown (.md)", action: #selector(createNewMd(_:)), keyEquivalent: "")
        newFileItem.submenu = subMenu
        menu.addItem(newFileItem)

        menu.addItem(withTitle: "使用 VSCode 打开", action: #selector(openInVSCode(_:)), keyEquivalent: "")

        menu.addItem(withTitle: "在终端中打开", action: #selector(openInTerminal(_:)), keyEquivalent: "")

        return menu
    }

    // MARK: - 动作响应 (执行 ZSH)
    
    /// 生成带递增逻辑的新建文件脚本
    private func createNewFile(name: String, ext: String) {
        let script = """
        filename="\(name)"
        ext="\(ext)"
        if [[ ! -a "$filename.$ext" ]]; then
            touch "$filename.$ext"
        else
            i=2
            while [[ -a "$filename $i.$ext" ]]; do
                let i++
            done
            touch "$filename $i.$ext"
        fi
        """
        runShell(script)
    }

    @objc func createNewTxt(_ sender: NSMenuItem) {
        createNewFile(name: "untitled", ext: "txt")
    }

    @objc func createNewMd(_ sender: NSMenuItem) {
        createNewFile(name: "untitled", ext: "md")
    }

    @objc func openInVSCode(_ sender: NSMenuItem) {
        // 获取选中的路径，如果没有选中则获取当前文件夹路径
        let path = getTargetPaths().first ?? ""
        runShell("open -a 'Visual Studio Code' '\(path)'")
    }

    @objc func openInTerminal(_ sender: NSMenuItem) {
        let path = getTargetPaths().first ?? ""
        runShell("open -a Terminal '\(path)'")
    }

    // MARK: - 通用辅助方法

    /// 执行 ZSH 脚本的核心函数
    private func runShell(_ script: String) {
        // 获取当前 Finder 窗口所在的目录
        guard let targetURL = FIFinderSyncController.default().targetedURL() else { return }
        
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/zsh")
        
        // 在目标目录下执行脚本
        process.currentDirectoryURL = targetURL
        process.arguments = ["-c", script]
        
        try? process.run()
    }

    /// 获取选中的文件路径数组
    private func getTargetPaths() -> [String] {
        return FIFinderSyncController.default().selectedItemURLs()?.map { $0.path } ?? []
    }
}
