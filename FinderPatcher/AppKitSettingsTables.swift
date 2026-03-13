import SwiftUI
import AppKit

struct ExtensionSettingsTable: NSViewRepresentable {
    var items: [String]
    @Binding var selectedIndex: Int?
    var onAdd: () -> Void
    var onRemove: (Int) -> Void
    var onUpdate: (Int, String) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeNSView(context: Context) -> NSView {
        context.coordinator.makeContainerView()
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        context.coordinator.parent = self
        context.coordinator.updateView()
    }

    final class Coordinator: NSObject, NSTableViewDataSource, NSTableViewDelegate {
        var parent: ExtensionSettingsTable
        private var tableView: NSTableView?
        private var segmentedControl: NSSegmentedControl?

        init(parent: ExtensionSettingsTable) {
            self.parent = parent
        }

        func makeContainerView() -> NSView {
            let container = NSView()
            container.translatesAutoresizingMaskIntoConstraints = false

            let scrollView = NSScrollView()
            scrollView.translatesAutoresizingMaskIntoConstraints = false
            scrollView.borderType = .bezelBorder
            scrollView.hasVerticalScroller = true
            scrollView.drawsBackground = true

            let table = NSTableView()
            table.usesAlternatingRowBackgroundColors = false
            table.headerView = nil
            table.rowHeight = 24
            table.intercellSpacing = NSSize(width: 6, height: 2)
            table.allowsEmptySelection = true
            table.allowsColumnSelection = false
            table.allowsMultipleSelection = false
            table.dataSource = self
            table.delegate = self
            table.focusRingType = .none

            let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("extension"))
            column.title = "拓展名"
            column.isEditable = true
            table.addTableColumn(column)

            scrollView.documentView = table
            container.addSubview(scrollView)

            let bottomBar = NSView()
            bottomBar.translatesAutoresizingMaskIntoConstraints = false
            container.addSubview(bottomBar)

            let separator = NSBox()
            separator.boxType = .separator
            separator.translatesAutoresizingMaskIntoConstraints = false
            bottomBar.addSubview(separator)

            let segmented = NSSegmentedControl(labels: ["+", "-"], trackingMode: .momentary, target: self, action: #selector(handleSegment(_:)))
            segmented.translatesAutoresizingMaskIntoConstraints = false
            segmented.controlSize = .small
            segmented.segmentStyle = .rounded
            bottomBar.addSubview(segmented)

            NSLayoutConstraint.activate([
                scrollView.leadingAnchor.constraint(equalTo: container.leadingAnchor),
                scrollView.trailingAnchor.constraint(equalTo: container.trailingAnchor),
                scrollView.topAnchor.constraint(equalTo: container.topAnchor),
                scrollView.bottomAnchor.constraint(equalTo: bottomBar.topAnchor),

                bottomBar.leadingAnchor.constraint(equalTo: container.leadingAnchor),
                bottomBar.trailingAnchor.constraint(equalTo: container.trailingAnchor),
                bottomBar.bottomAnchor.constraint(equalTo: container.bottomAnchor),
                bottomBar.heightAnchor.constraint(equalToConstant: 30),

                separator.leadingAnchor.constraint(equalTo: bottomBar.leadingAnchor),
                separator.trailingAnchor.constraint(equalTo: bottomBar.trailingAnchor),
                separator.topAnchor.constraint(equalTo: bottomBar.topAnchor),

                segmented.leadingAnchor.constraint(equalTo: bottomBar.leadingAnchor, constant: 8),
                segmented.centerYAnchor.constraint(equalTo: bottomBar.centerYAnchor),
                segmented.widthAnchor.constraint(equalToConstant: 56)
            ])

            self.tableView = table
            self.segmentedControl = segmented
            updateView()
            return container
        }

        func updateView() {
            guard let tableView else { return }
            tableView.reloadData()

            if let selected = parent.selectedIndex,
               selected >= 0, selected < parent.items.count {
                tableView.selectRowIndexes(IndexSet(integer: selected), byExtendingSelection: false)
            } else {
                tableView.deselectAll(nil)
            }

            segmentedControl?.setEnabled(parent.selectedIndex != nil, forSegment: 1)
        }

        @objc private func handleSegment(_ sender: NSSegmentedControl) {
            switch sender.selectedSegment {
            case 0:
                parent.onAdd()
            case 1:
                if let selected = parent.selectedIndex {
                    parent.onRemove(selected)
                }
            default:
                break
            }
        }

        func numberOfRows(in tableView: NSTableView) -> Int {
            parent.items.count
        }

        func tableView(_ tableView: NSTableView, objectValueFor tableColumn: NSTableColumn?, row: Int) -> Any? {
            guard parent.items.indices.contains(row) else { return nil }
            return parent.items[row]
        }

        func tableView(_ tableView: NSTableView, setObjectValue object: Any?, for tableColumn: NSTableColumn?, row: Int) {
            guard let value = object as? String else { return }
            parent.onUpdate(row, value)
        }

        func tableViewSelectionDidChange(_ notification: Notification) {
            guard let tableView else { return }
            let row = tableView.selectedRow
            parent.selectedIndex = row >= 0 ? row : nil
        }
    }
}

struct OpenWithSettingsTable: NSViewRepresentable {
    var items: [OpenWithItem]
    @Binding var selectedID: UUID?
    var onAdd: () -> Void
    var onRemove: (UUID) -> Void
    var onUpdateTitle: (UUID, String) -> Void
    var onUpdateApplication: (UUID, String) -> Void
    var onPickApp: (UUID, String) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeNSView(context: Context) -> NSView {
        context.coordinator.makeContainerView()
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        context.coordinator.parent = self
        context.coordinator.updateView()
    }

    final class Coordinator: NSObject, NSTableViewDataSource, NSTableViewDelegate {
        var parent: OpenWithSettingsTable
        private var tableView: NSTableView?
        private var segmentedControl: NSSegmentedControl?
        private var pickAppButton: NSButton?

        init(parent: OpenWithSettingsTable) {
            self.parent = parent
        }

        func makeContainerView() -> NSView {
            let container = NSView()
            container.translatesAutoresizingMaskIntoConstraints = false

            let scrollView = NSScrollView()
            scrollView.translatesAutoresizingMaskIntoConstraints = false
            scrollView.borderType = .bezelBorder
            scrollView.hasVerticalScroller = true
            scrollView.drawsBackground = true

            let table = NSTableView()
            table.usesAlternatingRowBackgroundColors = false
            table.rowHeight = 24
            table.intercellSpacing = NSSize(width: 6, height: 2)
            table.allowsEmptySelection = true
            table.allowsColumnSelection = false
            table.allowsMultipleSelection = false
            table.dataSource = self
            table.delegate = self
            table.focusRingType = .none

            let titleColumn = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("menuTitle"))
            titleColumn.title = "菜单名称"
            titleColumn.isEditable = true
            titleColumn.width = 220
            table.addTableColumn(titleColumn)

            let appColumn = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("application"))
            appColumn.title = "应用名称或路径"
            appColumn.isEditable = true
            appColumn.width = 360
            table.addTableColumn(appColumn)

            scrollView.documentView = table
            container.addSubview(scrollView)

            let bottomBar = NSView()
            bottomBar.translatesAutoresizingMaskIntoConstraints = false
            container.addSubview(bottomBar)

            let separator = NSBox()
            separator.boxType = .separator
            separator.translatesAutoresizingMaskIntoConstraints = false
            bottomBar.addSubview(separator)

            let segmented = NSSegmentedControl(labels: ["+", "-"], trackingMode: .momentary, target: self, action: #selector(handleSegment(_:)))
            segmented.translatesAutoresizingMaskIntoConstraints = false
            segmented.controlSize = .small
            segmented.segmentStyle = .rounded
            bottomBar.addSubview(segmented)

            let pickButton = NSButton(title: "选择 .app…", target: self, action: #selector(handlePickApp))
            pickButton.translatesAutoresizingMaskIntoConstraints = false
            pickButton.controlSize = .small
            bottomBar.addSubview(pickButton)

            NSLayoutConstraint.activate([
                scrollView.leadingAnchor.constraint(equalTo: container.leadingAnchor),
                scrollView.trailingAnchor.constraint(equalTo: container.trailingAnchor),
                scrollView.topAnchor.constraint(equalTo: container.topAnchor),
                scrollView.bottomAnchor.constraint(equalTo: bottomBar.topAnchor),

                bottomBar.leadingAnchor.constraint(equalTo: container.leadingAnchor),
                bottomBar.trailingAnchor.constraint(equalTo: container.trailingAnchor),
                bottomBar.bottomAnchor.constraint(equalTo: container.bottomAnchor),
                bottomBar.heightAnchor.constraint(equalToConstant: 30),

                separator.leadingAnchor.constraint(equalTo: bottomBar.leadingAnchor),
                separator.trailingAnchor.constraint(equalTo: bottomBar.trailingAnchor),
                separator.topAnchor.constraint(equalTo: bottomBar.topAnchor),

                segmented.leadingAnchor.constraint(equalTo: bottomBar.leadingAnchor, constant: 8),
                segmented.centerYAnchor.constraint(equalTo: bottomBar.centerYAnchor),
                segmented.widthAnchor.constraint(equalToConstant: 56),

                pickButton.trailingAnchor.constraint(equalTo: bottomBar.trailingAnchor, constant: -8),
                pickButton.centerYAnchor.constraint(equalTo: bottomBar.centerYAnchor)
            ])

            self.tableView = table
            self.segmentedControl = segmented
            self.pickAppButton = pickButton
            updateView()
            return container
        }

        func updateView() {
            guard let tableView else { return }
            tableView.reloadData()

            if let selectedID = parent.selectedID,
               let row = parent.items.firstIndex(where: { $0.id == selectedID }) {
                tableView.selectRowIndexes(IndexSet(integer: row), byExtendingSelection: false)
            } else {
                tableView.deselectAll(nil)
            }

            segmentedControl?.setEnabled(parent.selectedID != nil, forSegment: 1)
            pickAppButton?.isEnabled = parent.selectedID != nil
        }

        @objc private func handleSegment(_ sender: NSSegmentedControl) {
            switch sender.selectedSegment {
            case 0:
                parent.onAdd()
            case 1:
                if let id = parent.selectedID {
                    parent.onRemove(id)
                }
            default:
                break
            }
        }

        @objc private func handlePickApp() {
            guard let id = parent.selectedID else { return }

            let panel = NSOpenPanel()
            panel.canChooseDirectories = false
            panel.canChooseFiles = true
            panel.allowsMultipleSelection = false
            panel.allowedFileTypes = ["app"]
            panel.prompt = "选择"

            if panel.runModal() == .OK, let url = panel.url {
                parent.onPickApp(id, url.path)
            }
        }

        func numberOfRows(in tableView: NSTableView) -> Int {
            parent.items.count
        }

        func tableView(_ tableView: NSTableView, objectValueFor tableColumn: NSTableColumn?, row: Int) -> Any? {
            guard parent.items.indices.contains(row), let tableColumn else { return nil }
            let item = parent.items[row]

            switch tableColumn.identifier.rawValue {
            case "menuTitle":
                return item.menuTitle
            case "application":
                return item.application
            default:
                return nil
            }
        }

        func tableView(_ tableView: NSTableView, setObjectValue object: Any?, for tableColumn: NSTableColumn?, row: Int) {
            guard parent.items.indices.contains(row),
                  let tableColumn,
                  let value = object as? String else { return }

            let id = parent.items[row].id
            switch tableColumn.identifier.rawValue {
            case "menuTitle":
                parent.onUpdateTitle(id, value)
            case "application":
                parent.onUpdateApplication(id, value)
            default:
                break
            }
        }

        func tableViewSelectionDidChange(_ notification: Notification) {
            guard let tableView else { return }
            let row = tableView.selectedRow
            parent.selectedID = parent.items.indices.contains(row) ? parent.items[row].id : nil
        }
    }
}
