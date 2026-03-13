import Foundation
import Combine

struct OpenWithItem: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var menuTitle: String
    var application: String
}

struct FinderMenuSettings: Codable {
    var newFileMenuEnabled: Bool = true
    var openWithMenuEnabled: Bool = true
    var openInTerminalEnabled: Bool = true
    var copyPathEnabled: Bool = true
    var newFileExtensions: [String] = ["txt", "md", "docx", "xlsx", "pptx"]
    var openWithItems: [OpenWithItem] = [
        OpenWithItem(menuTitle: "在终端中打开", application: "Terminal")
    ]

    static let `default` = FinderMenuSettings()
}

final class FinderSettingsStore: ObservableObject {
    static let settingsFileName = "settings.json"

    @Published private(set) var settings: FinderMenuSettings

    private let settingsFileURL: URL

    init() {
        self.settingsFileURL = FinderSettingsStore.makeSettingsFileURL()
        self.settings = FinderSettingsStore.loadSettings(from: settingsFileURL)
    }

    func setNewFileMenuEnabled(_ enabled: Bool) {
        update(\.newFileMenuEnabled, value: enabled)
    }

    func setOpenWithMenuEnabled(_ enabled: Bool) {
        update(\.openWithMenuEnabled, value: enabled)
    }

    func setOpenInTerminalEnabled(_ enabled: Bool) {
        update(\.openInTerminalEnabled, value: enabled)
    }

    func setCopyPathEnabled(_ enabled: Bool) {
        update(\.copyPathEnabled, value: enabled)
    }

    func addExtension(_ value: String) {
        let ext = value
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ".", with: "")
            .lowercased()

        guard !ext.isEmpty else { return }
        guard !settings.newFileExtensions.contains(ext) else { return }

        var updated = settings
        updated.newFileExtensions.append(ext)
        commit(updated)
    }

    func addDefaultExtension() {
        var candidate = "newext"
        var suffix = 1
        while settings.newFileExtensions.contains(candidate) {
            candidate = "newext\(suffix)"
            suffix += 1
        }
        addExtension(candidate)
    }

    func removeExtensions(at offsets: IndexSet) {
        var updated = settings
        for offset in offsets.sorted(by: >) {
            guard updated.newFileExtensions.indices.contains(offset) else { continue }
            updated.newFileExtensions.remove(at: offset)
        }
        commit(updated)
    }

    func removeExtension(at index: Int) {
        removeExtensions(at: IndexSet(integer: index))
    }

    func updateExtension(at index: Int, to value: String) {
        guard settings.newFileExtensions.indices.contains(index) else { return }
        let ext = value
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ".", with: "")
            .lowercased()

        var updated = settings
        updated.newFileExtensions[index] = ext
        commit(updated)
    }

    func addOpenWithItem(title: String, application: String) {
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanApp = application.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !cleanTitle.isEmpty, !cleanApp.isEmpty else { return }
        var updated = settings
        updated.openWithItems.append(OpenWithItem(menuTitle: cleanTitle, application: cleanApp))
        commit(updated)
    }

    func addDefaultOpenWithItem() {
        addOpenWithItem(title: "新打开方式", application: "Terminal")
    }

    func removeOpenWithItem(id: UUID) {
        var updated = settings
        updated.openWithItems.removeAll { $0.id == id }
        commit(updated)
    }

    func updateOpenWithTitle(id: UUID, value: String) {
        guard let index = settings.openWithItems.firstIndex(where: { $0.id == id }) else { return }
        let cleanValue = value.trimmingCharacters(in: .whitespacesAndNewlines)
        var updated = settings
        updated.openWithItems[index].menuTitle = cleanValue
        commit(updated)
    }

    func updateOpenWithApplication(id: UUID, value: String) {
        guard let index = settings.openWithItems.firstIndex(where: { $0.id == id }) else { return }
        let cleanValue = value.trimmingCharacters(in: .whitespacesAndNewlines)
        var updated = settings
        updated.openWithItems[index].application = cleanValue
        commit(updated)
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(settings) else { return }
        let dirURL = settingsFileURL.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: dirURL, withIntermediateDirectories: true)
        try? data.write(to: settingsFileURL, options: .atomic)
    }

    private func update<Value>(_ keyPath: WritableKeyPath<FinderMenuSettings, Value>, value: Value) {
        var updated = settings
        updated[keyPath: keyPath] = value
        commit(updated)
    }

    private func commit(_ updated: FinderMenuSettings) {
        settings = updated
        save()
    }

    private static func makeSettingsFileURL() -> URL {
        let home = FileManager.default.homeDirectoryForCurrentUser
        return home
            .appendingPathComponent(".config", isDirectory: true)
            .appendingPathComponent("FinderPatcher", isDirectory: true)
            .appendingPathComponent(settingsFileName, isDirectory: false)
    }

    private static func loadSettings(from fileURL: URL) -> FinderMenuSettings {
        guard let data = try? Data(contentsOf: fileURL) else { return .default }
        return (try? JSONDecoder().decode(FinderMenuSettings.self, from: data)) ?? .default
    }
}
