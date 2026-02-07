import Foundation
import Combine

class FinderPluginManager: ObservableObject {
    let bundleID = "com.yuiapps.FinderPatcher.MenuProvider"
    @Published var isEnabled: Bool = false
    
    init() {
        checkStatus()
    }
    
    /// 检查插件当前状态
    func checkStatus() {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/pluginkit")
        process.arguments = ["-m", "-i", bundleID]
        
        let pipe = Pipe()
        process.standardOutput = pipe
        
        try? process.run()
        process.waitUntilExit()
        
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        if let output = String(data: data, encoding: .utf8) {
            // pluginkit 输出中，'+' 表示启用，'-' 表示禁用
            self.isEnabled = output.contains("+")
        }
    }
    
    /// 切换插件状态
    func togglePlugin() {
        let action = isEnabled ? "-e ignore" : "-e use"
        let script = "pluginkit \(action) -i \(bundleID)"
        
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/zsh")
        process.arguments = ["-c", script]
        
        try? process.run()
        process.waitUntilExit()
        
        self.checkStatus()
    }
}
