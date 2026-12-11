import AppKit

final class EditorToolbar: NSObject, NSToolbarDelegate {
    private static let utilitiesItem = NSToolbarItem.Identifier("EditorUtilities")
    private static let sidebarItem = NSToolbarItem.Identifier("EditorSidebar")

    private weak var editor: MainWindowController?
    private var lineNumbersButton: NSButton?
    private var wrapButton: NSButton?

    init(editor: MainWindowController) {
        self.editor = editor
    }

    func attach(to window: NSWindow) {
        let toolbar = NSToolbar(identifier: "QuickPadEditorToolbar")
        toolbar.delegate = self
        toolbar.displayMode = .iconOnly
        window.toolbarStyle = .unifiedCompact
        window.titleVisibility = .visible
        window.toolbar = toolbar
    }

    func updateOptions() {
        guard let view = editor?.splitVC.editorView else { return }
        lineNumbersButton?.state = view.showsLineNumbers ? .on : .off
        wrapButton?.state = view.isLineWrappingEnabled ? .on : .off

        for button in [lineNumbersButton, wrapButton].compactMap({ $0 }) {
            button.contentTintColor = button.state == .on ? Theme.activeIndicator : Theme.textMuted
        }
    }

    func toolbarDefaultItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        [Self.sidebarItem, .flexibleSpace, Self.utilitiesItem]
    }

    func toolbarAllowedItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        toolbarDefaultItemIdentifiers(toolbar)
    }

    func toolbar(_ toolbar: NSToolbar, itemForItemIdentifier identifier: NSToolbarItem.Identifier,
                 willBeInsertedIntoToolbar flag: Bool) -> NSToolbarItem? {
        let item = NSToolbarItem(itemIdentifier: identifier)
        switch identifier {
        case Self.sidebarItem:
            item.label = "Toggle Sidebar"
            item.toolTip = item.label
            item.image = NSImage(systemSymbolName: "sidebar.left", accessibilityDescription: item.label)
            item.isBordered = true
            item.isNavigational = true
            item.target = self
            item.action = #selector(toggleSidebar)
        case Self.utilitiesItem:
            item.label = "Editor Controls"
            item.view = makeUtilities()
            item.visibilityPriority = .high
            let menu = NSMenu(title: item.label)
            for (title, action) in [
                ("Find…", #selector(showFind)), ("Line Numbers", #selector(toggleLineNumbers)),
                ("Word Wrap", #selector(toggleWordWrap)), ("Settings…", #selector(showSettings))
            ] {
                let command = NSMenuItem(title: title, action: action, keyEquivalent: "")
                command.target = self
                menu.addItem(command)
            }
            item.menuFormRepresentation = NSMenuItem(title: item.label, action: nil, keyEquivalent: "")
            item.menuFormRepresentation?.submenu = menu
        default:
            return nil
        }
        return item
    }

    private func makeUtilities() -> NSView {
        let find = button("Find", symbol: "magnifyingglass", action: #selector(showFind))
        find.title = "Find"
        find.font = Theme.uiFont
        find.imagePosition = .imageLeading
        find.toolTip = "Find and Replace (⌘F)"

        let lineNumbers = button("Line Numbers", symbol: "list.number", action: #selector(toggleLineNumbers))
        let wrap = button("Word Wrap", symbol: "text.word.spacing", action: #selector(toggleWordWrap))
        for button in [lineNumbers, wrap] {
            button.setButtonType(.pushOnPushOff)
        }
        lineNumbersButton = lineNumbers
        wrapButton = wrap
        updateOptions()

        let settings = button("Settings", symbol: "slider.horizontal.3", action: #selector(showSettings))
        let separator = NSBox()
        separator.boxType = .separator
        // The toolbar supplies the shared Liquid Glass background on macOS 26+.
        let controls = NSStackView(views: [find, separator, lineNumbers, wrap, settings])
        controls.alignment = .centerY
        controls.spacing = 4
        controls.edgeInsets = NSEdgeInsets(top: 0, left: 8, bottom: 0, right: 8)
        NSLayoutConstraint.activate([
            find.widthAnchor.constraint(equalToConstant: 52),
            separator.widthAnchor.constraint(equalToConstant: 1),
            separator.heightAnchor.constraint(equalToConstant: 16),
            lineNumbers.widthAnchor.constraint(equalToConstant: 24),
            wrap.widthAnchor.constraint(equalToConstant: 24),
            settings.widthAnchor.constraint(equalToConstant: 24),
            controls.heightAnchor.constraint(equalToConstant: 28)
        ])

        NSLayoutConstraint.activate([
            controls.widthAnchor.constraint(equalToConstant: 157)
        ])
        return controls
    }

    private func button(_ label: String, symbol: String, action: Selector) -> NSButton {
        let button = NSButton(title: "", target: self, action: action)
        button.bezelStyle = .accessoryBarAction
        button.isBordered = false
        button.image = NSImage(systemSymbolName: symbol, accessibilityDescription: label)?
            .withSymbolConfiguration(.init(pointSize: 13, weight: .medium))
        button.contentTintColor = Theme.textMuted
        button.toolTip = label
        button.setAccessibilityLabel(label)
        button.heightAnchor.constraint(equalToConstant: 24).isActive = true
        return button
    }

    @objc private func toggleSidebar() { editor?.toggleDocumentSidebar() }
    @objc private func showFind() { editor?.showFind() }
    @objc private func toggleLineNumbers() { editor?.toggleLineNumbers() }
    @objc private func toggleWordWrap() { editor?.toggleWordWrap() }
    @objc private func showSettings() { editor?.showEditorSettings() }
}
