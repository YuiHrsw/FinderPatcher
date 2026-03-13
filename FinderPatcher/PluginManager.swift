import Foundation
import Combine

class FinderPluginManager: ObservableObject {
    let bundleID = "com.yuiapps.FinderPatcher.MenuProvider"
    @Published var isEnabled: Bool = false
    @Published var isBusy: Bool = false
    @Published var lastError: String?
    private let queue = DispatchQueue(label: "com.yuiapps.FinderPatcher.plugin", qos: .userInitiated)
    
    /// 检查插件当前状态
    func checkStatus() {
        queue.async { [bundleID] in
            let result = Self.runPluginkit(arguments: ["-m", "-i", bundleID])
            let parsedState = Self.parseEnabledState(from: result.output, bundleID: bundleID)

            DispatchQueue.main.async {
                if let enabled = parsedState {
                    self.isEnabled = enabled
                    self.lastError = nil
                } else if result.exitCode != 0 {
                    self.lastError = "读取扩展状态失败: \(result.output)"
                }
            }
        }
    }
    
    /// 按目标状态设置插件
    func setPluginEnabled(_ enabled: Bool) {
        guard enabled != isEnabled else { return }
        guard !isBusy else { return }

        DispatchQueue.main.async {
            self.isBusy = true
            self.lastError = nil
        }

        queue.async { [bundleID] in
            let action = enabled ? "use" : "ignore"
            let applyResult = Self.runPluginkit(arguments: ["-e", action, "-i", bundleID])
            let statusResult = Self.runPluginkit(arguments: ["-m", "-i", bundleID])
            let parsedState = Self.parseEnabledState(from: statusResult.output, bundleID: bundleID)

            DispatchQueue.main.async {
                defer { self.isBusy = false }

                if let state = parsedState {
                    self.isEnabled = state
                    self.lastError = nil
                } else if applyResult.exitCode != 0 || statusResult.exitCode != 0 {
                    self.lastError = "切换扩展失败: \(applyResult.output)"
                } else {
                    self.lastError = "切换扩展后无法确认状态"
                }
            }
        }
    }

    private static func runPluginkit(arguments: [String]) -> (exitCode: Int32, output: String) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/pluginkit")
        process.arguments = arguments

        let stdout = Pipe()
        let stderr = Pipe()
        process.standardOutput = stdout
        process.standardError = stderr

        do {
            try process.run()
            process.waitUntilExit()
        } catch {
            return (1, error.localizedDescription)
        }

        let outData = stdout.fileHandleForReading.readDataToEndOfFile()
        let errData = stderr.fileHandleForReading.readDataToEndOfFile()
        let outText = String(data: outData, encoding: .utf8) ?? ""
        let errText = String(data: errData, encoding: .utf8) ?? ""
        let combined = [outText, errText]
            .filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            .joined(separator: "\n")
        return (process.terminationStatus, combined)
    }

    private static func parseEnabledState(from output: String, bundleID: String) -> Bool? {
        let lines = output.split(separator: "\n")
        guard let line = lines.first(where: { $0.contains(bundleID) }) else { return nil }
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        guard let first = trimmed.first else { return nil }
        if first == "+" { return true }
        if first == "-" { return false }
        return nil
    }
}
