import SwiftUI

private enum SidebarItem: String, CaseIterable, Identifiable {
    case home
    case newFileExtensions
    case openWith

    var id: String { rawValue }

    var title: String {
        switch self {
        case .home:
            return "主页"
        case .newFileExtensions:
            return "新建文件"
        case .openWith:
            return "快捷打开"
        }
    }

    var icon: String {
        switch self {
        case .home:
            return "house"
        case .newFileExtensions:
            return "doc.badge.plus"
        case .openWith:
            return "square.and.arrow.up.on.square"
        }
    }
}

struct ContentView: View {
    @StateObject private var pluginManager = FinderPluginManager()
    @StateObject private var settingsStore = FinderSettingsStore()

    @State private var selectedSidebarItem: SidebarItem? = .home
    @State private var selectedExtensionIndex: Int?
    @State private var selectedOpenWithID: UUID?

    var body: some View {
        NavigationSplitView {
            List(SidebarItem.allCases, selection: $selectedSidebarItem) { item in
                NavigationLink(value: item) {
                    Label(item.title, systemImage: item.icon)
                }
            }
            .listStyle(.sidebar)
            .controlSize(.small)
            .environment(\.defaultMinListRowHeight, 26)
        } detail: {
            Group {
                switch selectedSidebarItem ?? .home {
                case .home:
                    settingsPanel
                case .newFileExtensions:
                    extensionsPanel
                case .openWith:
                    openWithPanel
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .padding(24)
            .navigationTitle(navigationTitle)
        }
        .frame(minWidth: 760, minHeight: 500)
        .task {
            pluginManager.checkStatus()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            pluginManager.checkStatus()
        }
    }

    private var settingsPanel: some View {
        VStack(alignment: .leading, spacing: 20) {
            GroupBox {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("右键菜单插件状态")
                        Spacer()
                        Text(pluginManager.isEnabled ? "已启用" : "已禁用")
                            .foregroundColor(pluginManager.isEnabled ? .green : .red)
                            .bold()
                    }

                    Toggle(isOn: Binding(
                        get: { pluginManager.isEnabled },
                        set: { pluginManager.setPluginEnabled($0) }
                    )) {
                        Text("激活扩展")
                    }
                    .toggleStyle(.switch)
                    .disabled(pluginManager.isBusy)

                    if let error = pluginManager.lastError, !error.isEmpty {
                        Text(error)
                            .font(.footnote)
                            .foregroundColor(.red)
                    }
                }
                .padding(.vertical, 4)
            }

            GroupBox("菜单模块") {
                VStack(alignment: .leading, spacing: 10) {
                    alignedSwitchRow(
                        title: "新建文件",
                        isOn: menuToggleBinding(
                            get: { settingsStore.settings.newFileMenuEnabled },
                            set: { settingsStore.setNewFileMenuEnabled($0) }
                        )
                    )
                    alignedSwitchRow(
                        title: "快捷打开",
                        isOn: menuToggleBinding(
                            get: { settingsStore.settings.openWithMenuEnabled },
                            set: { settingsStore.setOpenWithMenuEnabled($0) }
                        )
                    )
                    alignedSwitchRow(
                        title: "拷贝路径名称",
                        isOn: menuToggleBinding(
                            get: { settingsStore.settings.copyPathEnabled },
                            set: { settingsStore.setCopyPathEnabled($0) }
                        )
                    )
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 4)
            }

            Spacer()
        }
    }

    private var extensionsPanel: some View {
        VStack(alignment: .leading, spacing: 16) {
            ExtensionSettingsTable(
                items: settingsStore.settings.newFileExtensions,
                selectedIndex: $selectedExtensionIndex,
                onAdd: {
                    settingsStore.addDefaultExtension()
                    if let last = settingsStore.settings.newFileExtensions.indices.last {
                        selectedExtensionIndex = last
                    }
                },
                onRemove: { index in
                    settingsStore.removeExtension(at: index)
                    if settingsStore.settings.newFileExtensions.isEmpty {
                        selectedExtensionIndex = nil
                    } else if index >= settingsStore.settings.newFileExtensions.count {
                        selectedExtensionIndex = settingsStore.settings.newFileExtensions.count - 1
                    }
                },
                onUpdate: { index, value in
                    settingsStore.updateExtension(at: index, to: value)
                }
            )
            .frame(minHeight: 280)

            Text("可自定义新建文件菜单中的拓展名列表（支持原位编辑）")
                .font(.footnote)
                .foregroundColor(.secondary)
        }
    }

    private var openWithPanel: some View {
        VStack(alignment: .leading, spacing: 16) {
            OpenWithSettingsTable(
                items: settingsStore.settings.openWithItems,
                selectedID: $selectedOpenWithID,
                onAdd: {
                    settingsStore.addDefaultOpenWithItem()
                    selectedOpenWithID = settingsStore.settings.openWithItems.last?.id
                },
                onRemove: { id in
                    settingsStore.removeOpenWithItem(id: id)
                    selectedOpenWithID = settingsStore.settings.openWithItems.last?.id
                },
                onUpdateTitle: { id, value in
                    settingsStore.updateOpenWithTitle(id: id, value: value)
                },
                onUpdateApplication: { id, value in
                    settingsStore.updateOpenWithApplication(id: id, value: value)
                },
                onPickApp: { id, path in
                    settingsStore.updateOpenWithApplication(id: id, value: path)
                }
            )
            .frame(minHeight: 300)

            Text("可增删查改自定义应用程序打开菜单列表（支持原位编辑）")
                .font(.footnote)
                .foregroundColor(.secondary)
        }
    }

    private func menuToggleBinding(get: @escaping () -> Bool, set: @escaping (Bool) -> Void) -> Binding<Bool> {
        Binding(get: get, set: set)
    }

    private var navigationTitle: String {
        (selectedSidebarItem ?? .home) == .home ? "FinderPatcher" : (selectedSidebarItem ?? .home).title
    }

    @ViewBuilder
    private func alignedSwitchRow(title: String, isOn: Binding<Bool>) -> some View {
        HStack {
            Text(title)
            Spacer(minLength: 12)
            Toggle("", isOn: isOn)
                .labelsHidden()
                .toggleStyle(.switch)
        }
    }
}
