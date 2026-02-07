import SwiftUI

struct ContentView: View {
    @StateObject var pluginManager = FinderPluginManager()
    
    var body: some View {
        VStack(spacing: 20) {
            HStack {
                Image(systemName: "folder.badge.gearshape")
                    .font(.largeTitle)
                    .foregroundColor(.accentColor)
                
                VStack(alignment: .leading) {
                    Text("Finder Patcher")
                        .font(.headline)
                    Text("简单的 Finder 增强工具")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            
            Divider()
            
            HStack {
                Text("右键菜单插件状态")
                Spacer()
                Text(pluginManager.isEnabled ? "已启用" : "已禁用")
                    .foregroundColor(pluginManager.isEnabled ? .green : .red)
                    .font(.subheadline)
                    .bold()
            }
            
            Toggle(isOn: Binding(
                get: { pluginManager.isEnabled },
                set: { _ in pluginManager.togglePlugin() }
            )) {
                Text("激活扩展")
            }
            .toggleStyle(.switch)
        }
        .padding()
        .frame(width: 350)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            // 每次回到 App 自动检查一下，防止用户在系统设置里手动关了
            pluginManager.checkStatus()
        }
    }
}
