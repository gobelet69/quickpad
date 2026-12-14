import AppKit

public final class MainWindowController: NSWindowController, NSWindowDelegate, TabBarDelegate, StatusBarDelegate, EditorViewDelegate {
    public private(set) var tabBar: TabBarView!
    public private(set) var splitVC: EditorSplitViewController!
    public private(set) var statusBar: StatusBarView!

    private var editorToolbar: EditorToolbar!
    private let documentSidebar = DocumentSidebar()
    private var sidebarItem: NSSplitViewItem!
    private var editorTopInset: NSLayoutConstraint!
    private var settingsWindow: NSWindow?
    private var lineNumbersSetting: NSButton?
    private var wordWrapSetting: NSButton?

    private var recoveryUnavailable = false
    private var sessionReady = false
    public private(set) var documents: [Document] = []
    public private(set) var activeIndex: Int = 0

    public var currentDocument: Document? {
        guard activeIndex >= 0 && activeIndex < documents.count else { return nil }
        return documents[activeIndex]
    }

    public convenience init() {
        let window = NSWindow(
            contentRect: NSRect(x: 100, y: 100, width: 960, height: 680),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.title = "QuickPad"
        window.minSize = NSSize(width: 580, height: 380)
        window.backgroundColor = Theme.background
        window.isReleasedWhenClosed = false
        window.setFrameAutosaveName("QuickPadMainWindow")

        self.init(window: window)
        window.delegate = self
        setupLayout()
        do {
            if let session = try SessionStore.standard.load(), !session.documents.isEmpty {
                documents = session.documents
                switchToDocument(at: session.activeIndex)
            }
        } catch {
            let alert = NSAlert(error: error)
            alert.messageText = "Could Not Restore QuickPad Session"
            alert.informativeText = "Your recovery file was preserved. Resolve the problem before editing or quitting QuickPad.\n\n" + error.localizedDescription
            recoveryUnavailable = true
            alert.runModal()
        }
        sessionReady = true
    }

    private func setupLayout() {
        guard let window = window else { return }
        let contentView = ThemeBackgroundView(frame: NSRect(origin: .zero, size: window.contentLayoutRect.size))
        contentView.wantsLayer = true

        tabBar = TabBarView(frame: NSRect(x: 0, y: 0, width: contentView.bounds.width, height: TabBarView.height))
        tabBar.translatesAutoresizingMaskIntoConstraints = false
        tabBar.delegate = self
        contentView.addSubview(tabBar)

        statusBar = StatusBarView(frame: NSRect(x: 0, y: 0, width: contentView.bounds.width, height: StatusBarView.height))
        statusBar.translatesAutoresizingMaskIntoConstraints = false
        statusBar.delegate = self
        contentView.addSubview(statusBar)

        splitVC = EditorSplitViewController()
        splitVC.view.translatesAutoresizingMaskIntoConstraints = false
        splitVC.editorView.delegate = self
        let defaults = UserDefaults.standard
        splitVC.editorView.showsLineNumbers = defaults.object(forKey: "showsLineNumbers") as? Bool ?? true
        splitVC.editorView.isLineWrappingEnabled = defaults.object(forKey: "wrapsLines") as? Bool ?? true
        contentView.addSubview(splitVC.view)

        editorTopInset = splitVC.view.topAnchor.constraint(equalTo: contentView.topAnchor, constant: TabBarView.height)
        NSLayoutConstraint.activate([
            tabBar.topAnchor.constraint(equalTo: contentView.topAnchor),
            tabBar.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            tabBar.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            tabBar.heightAnchor.constraint(equalToConstant: TabBarView.height),
            statusBar.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
            statusBar.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            statusBar.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            statusBar.heightAnchor.constraint(equalToConstant: StatusBarView.height),
            editorTopInset,
            splitVC.view.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            splitVC.view.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            splitVC.view.bottomAnchor.constraint(equalTo: statusBar.topAnchor)
        ])

        let editorPane = NSViewController()
        editorPane.view = contentView
        editorPane.addChild(splitVC)

        let shell = NSSplitViewController()
        shell.splitView.isVertical = true
        shell.splitView.dividerStyle = .thin
        sidebarItem = NSSplitViewItem(sidebarWithViewController: documentSidebar)
        sidebarItem.minimumThickness = 180
        sidebarItem.maximumThickness = 280
        sidebarItem.holdingPriority = .defaultHigh
        sidebarItem.canCollapseFromWindowResize = false
        sidebarItem.preferredThicknessFraction = 0.23
        sidebarItem.isCollapsed = true
        documentSidebar.onSelect = { [weak self] index in self?.switchToDocument(at: index) }
        shell.addSplitViewItem(sidebarItem)
        shell.addSplitViewItem(NSSplitViewItem(viewController: editorPane))
        editorToolbar = EditorToolbar(editor: self)
        editorToolbar.attach(to: window, above: shell)
        window.registerForDraggedTypes([.fileURL])

        // Add initial empty untitled document if none exists
        if documents.isEmpty {
            let doc = Document()
            documents.append(doc)
            activeIndex = 0
            switchToDocument(at: 0)
        }
    }

    public func switchToDocument(at index: Int) {
        _ = activateDocument(at: index)
    }

    private func activateDocument(at index: Int) -> Bool {
        guard documents.indices.contains(index) else { return false }
        activeIndex = index
        let doc = documents[index]
        splitVC.document = doc
        tabBar.update(documents: documents, activeIndex: activeIndex)
        documentSidebar.update(documents: documents, activeIndex: activeIndex)
        updateWindowTitle()
        updateStatusBar()
        window?.makeFirstResponder(splitVC.editorView.textView)
        return persistSession(showError: false)
    }

    public func updateWindowTitle() {
        let title = currentDocument.map { "\($0.displayName) — QuickPad" } ?? "QuickPad"
        let isEdited = currentDocument?.isModified ?? false
        window?.title = title
        editorToolbar.updateTitle(currentDocument?.displayName)
        window?.isDocumentEdited = isEdited
    }

    public func updateStatusBar() {
        guard let doc = currentDocument else { return }
        statusBar.update(document: doc, line: 1, col: 1, selectionLength: 0)
    }

    @discardableResult
    public func persistSession(showError: Bool = true) -> Bool {
        guard sessionReady, !recoveryUnavailable else { return false }
        do {
            try SessionStore.standard.save(documents: documents, activeIndex: activeIndex)
            return true
        } catch {
            if showError {
                let alert = NSAlert(error: error)
                alert.messageText = "Could Not Save QuickPad Session"
                alert.informativeText = "Your unsaved tabs could not be preserved. Save your work and try again.\n\n" + error.localizedDescription
                alert.runModal()
            }
            return false
        }
    }

    // MARK: - Document Actions

    public func newDocument() {
        let doc = Document()
        documents.append(doc)
        switchToDocument(at: documents.count - 1)
    }

    public func openFile() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = true
        panel.prompt = "Open"

        panel.beginSheetModal(for: window!) { [weak self] response in
            if response == .OK {
                self?.openURLs(panel.urls)
            }
        }
    }

    public func openURLs(_ urls: [URL]) {
        for url in urls {
            // Check if already open
            if let existingIndex = documents.firstIndex(where: { $0.fileURL == url }) {
                switchToDocument(at: existingIndex)
                continue
            }

            do {
                let doc = try Document.open(url: url)
                // If only document is untitled and clean, replace it
                let index: Int
                if documents.count == 1 && documents[0].fileURL == nil && !documents[0].isModified && documents[0].content.isEmpty {
                    documents[0] = doc
                    index = 0
                } else {
                    documents.append(doc)
                    index = documents.count - 1
                }
                let sessionSaved = activateDocument(at: index)
                NSDocumentController.shared.noteNewRecentDocumentURL(url)
                if !sessionSaved { _ = persistSession() }
            } catch {
                let alert = NSAlert()
                alert.messageText = "Cannot Open File"
                alert.informativeText = error.localizedDescription
                alert.alertStyle = .critical
                alert.runModal()
            }
        }
    }

    public func saveDocument() {
        guard let doc = currentDocument else { return }
        if doc.fileURL == nil {
            saveDocumentAs()
        } else {
            if doc.recoveryDiskConflict {
                let alert = NSAlert()
                alert.messageText = "The file changed since this tab was saved."
                alert.informativeText = "Saving will replace the current file with the recovered text. Use Save As to keep both versions."
                alert.addButton(withTitle: "Cancel")
                alert.addButton(withTitle: "Replace File")
                guard alert.runModal() == .alertSecondButtonReturn else { return }
            }
            do {
                try doc.save()
                doc.recoveryDiskConflict = false
                tabBar.update(documents: documents, activeIndex: activeIndex)
                updateWindowTitle()
                _ = persistSession()
            } catch {
                let alert = NSAlert()
                alert.messageText = "Cannot Save File"
                alert.informativeText = error.localizedDescription
                alert.alertStyle = .critical
                alert.runModal()
            }
        }
    }

    public func saveDocumentAs() {
        guard let doc = currentDocument else { return }
        let panel = NSSavePanel()
        panel.nameFieldStringValue = doc.displayName == "Untitled" ? "Untitled.txt" : doc.displayName
        panel.prompt = "Save"

        panel.beginSheetModal(for: window!) { [weak self] response in
            guard let self = self, response == .OK, let url = panel.url else { return }
            do {
                try doc.save(to: url)
                doc.recoveryDiskConflict = false
                self.tabBar.update(documents: self.documents, activeIndex: self.activeIndex)
                self.documentSidebar.update(documents: self.documents, activeIndex: self.activeIndex)
                self.updateWindowTitle()
                self.updateStatusBar()
                self.splitVC.editorContentChanged()
                _ = self.persistSession()
                NSDocumentController.shared.noteNewRecentDocumentURL(url)
            } catch {
                let alert = NSAlert()
                alert.messageText = "Cannot Save File"
                alert.informativeText = error.localizedDescription
                alert.alertStyle = .critical
                alert.runModal()
            }
        }
    }

    public func closeTab(at index: Int) {
        guard index >= 0 && index < documents.count else { return }
        let doc = documents[index]

        if doc.isModified {
            let alert = NSAlert()
            alert.messageText = "Do you want to save changes to \"\(doc.displayName)\"?"
            alert.informativeText = "Your changes will be lost if you don't save them."
            alert.alertStyle = .warning
            alert.addButton(withTitle: "Save")
            alert.addButton(withTitle: "Cancel")
            alert.addButton(withTitle: "Don't Save")

            let response = alert.runModal()
            if response == .alertFirstButtonReturn { // Save
                switchToDocument(at: index)
                saveDocument()
                if doc.isModified { return } // Save cancelled or failed
            } else if response == .alertSecondButtonReturn { // Cancel
                return
            }
        }

        documents.remove(at: index)

        if documents.isEmpty {
            // Keep at least one empty document
            let newDoc = Document()
            documents.append(newDoc)
            activeIndex = 0
        } else if activeIndex >= documents.count {
            activeIndex = documents.count - 1
        }

        switchToDocument(at: activeIndex)
    }

    // MARK: - TabBarDelegate

    public func tabSelected(at index: Int) {
        switchToDocument(at: index)
    }

    public func tabClosed(at index: Int) {
        closeTab(at: index)
    }

    public func newTabRequested() {
        newDocument()
    }

    // MARK: - StatusBarDelegate

    public func previewModeChanged(to mode: PreviewMode) {
        splitVC.updateMode(mode)
    }

    // MARK: - EditorViewDelegate

    public func editorTextDidChange(_ editor: EditorView) {
        tabBar.update(documents: documents, activeIndex: activeIndex)
        updateWindowTitle()
        splitVC.editorContentChanged()
        _ = persistSession(showError: false)
    }

    public func editorCursorMoved(_ editor: EditorView, line: Int, col: Int, selectionLength: Int) {
        guard let doc = currentDocument else { return }
        statusBar.update(document: doc, line: line, col: col, selectionLength: selectionLength)
    }

    // MARK: - Menu Actions

    public func togglePreview() {
        guard let doc = currentDocument, doc.language.hasPreview else { return }
        let nextMode: PreviewMode = doc.previewMode == .source ? .preview : .source
        splitVC.updateMode(nextMode)
        updateStatusBar()
    }

    public func toggleSplitView() {
        guard let doc = currentDocument, doc.language.hasPreview else { return }
        let nextMode: PreviewMode = doc.previewMode == .split ? .source : .split
        splitVC.updateMode(nextMode)
        updateStatusBar()
    }

    public func showFind() {
        if currentDocument?.previewMode == .preview {
            previewModeChanged(to: .split)
            updateStatusBar()
        }
        splitVC.editorView.showFind()
    }

    public func showGoToLine() {
        splitVC.editorView.showGoToLine()
    }

    public func toggleWordWrap() {
        let view = splitVC.editorView!
        view.isLineWrappingEnabled.toggle()
        UserDefaults.standard.set(view.isLineWrappingEnabled, forKey: "wrapsLines")
        refreshEditorOptions()
    }

    @objc func toggleLineNumbers() {
        let view = splitVC.editorView!
        view.showsLineNumbers.toggle()
        UserDefaults.standard.set(view.showsLineNumbers, forKey: "showsLineNumbers")
        refreshEditorOptions()
    }

    func toggleDocumentSidebar() {
        let showSidebar = sidebarItem.isCollapsed
        sidebarItem.isCollapsed = !showSidebar
        editorToolbar.updateSidebar(isVisible: showSidebar)
        tabBar.isHidden = showSidebar
        editorTopInset.constant = showSidebar ? 0 : TabBarView.height
        if showSidebar {
            documentSidebar.update(documents: documents, activeIndex: activeIndex)
        }
    }

    @objc func showEditorSettings() {
        if settingsWindow == nil {
            let numbers = NSButton(checkboxWithTitle: "Show line numbers", target: self, action: #selector(toggleLineNumbers))
            let wrap = NSButton(checkboxWithTitle: "Wrap long lines", target: self, action: #selector(wrapSettingChanged))
            lineNumbersSetting = numbers
            wordWrapSetting = wrap
            let stack = NSStackView(views: [numbers, wrap])
            stack.orientation = .vertical
            stack.alignment = .leading
            stack.spacing = 12
            stack.translatesAutoresizingMaskIntoConstraints = false

            let panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 320, height: 96),
                                styleMask: [.titled, .closable], backing: .buffered, defer: false)
            panel.title = "QuickPad Settings"
            panel.isReleasedWhenClosed = false
            if let content = panel.contentView {
                content.addSubview(stack)
                NSLayoutConstraint.activate([
                    stack.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 20),
                    stack.centerYAnchor.constraint(equalTo: content.centerYAnchor)
                ])
            }
            panel.center()
            settingsWindow = panel
        }
        refreshEditorOptions()
        settingsWindow?.makeKeyAndOrderFront(nil)
    }

    @objc private func wrapSettingChanged() {
        toggleWordWrap()
    }

    private func refreshEditorOptions() {
        editorToolbar.updateOptions()
        lineNumbersSetting?.state = splitVC.editorView.showsLineNumbers ? .on : .off
        wordWrapSetting?.state = splitVC.editorView.isLineWrappingEnabled ? .on : .off
    }

    // MARK: - NSWindowDelegate

    public func windowShouldClose(_ sender: NSWindow) -> Bool {
        persistSession()
    }

    public func windowDidBecomeKey(_ notification: Notification) {
        // Check for external file modifications
        for doc in documents {
            if doc.checkExternalModification() {
                let alert = NSAlert()
                alert.messageText = "\"\(doc.displayName)\" was modified externally."
                alert.informativeText = "Would you like to reload it from disk?"
                alert.alertStyle = .informational
                alert.addButton(withTitle: "Reload")
                alert.addButton(withTitle: "Keep My Changes")

                if alert.runModal() == .alertFirstButtonReturn {
                    try? doc.reload()
                    if doc.id == currentDocument?.id {
                        splitVC.document = doc
                        tabBar.update(documents: documents, activeIndex: activeIndex)
                        updateWindowTitle()
                        updateStatusBar()
                    }
                }
            }
        }
    }
}
