import AppKit

final class DocumentSidebar: NSViewController, NSTableViewDataSource, NSTableViewDelegate {
    var onSelect: ((Int) -> Void)?
    private let table = NSTableView()
    private var documentNames: [String] = []
    private var updatingSelection = false

    override func loadView() {
        let scroll = NSScrollView()
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true

        let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("OpenDocuments"))
        column.resizingMask = .autoresizingMask
        table.addTableColumn(column)
        table.headerView = nil
        table.style = .inset
        table.backgroundColor = .clear
        table.allowsEmptySelection = false
        table.columnAutoresizingStyle = .lastColumnOnlyAutoresizingStyle
        table.setAccessibilityLabel("Open Documents")
        table.dataSource = self
        table.delegate = self
        scroll.documentView = table
        view = scroll
    }

    func update(documents: [Document], activeIndex: Int) {
        let names = documents.map(\.displayName)
        updatingSelection = true
        defer { updatingSelection = false }
        if names != documentNames {
            documentNames = names
            table.reloadData()
        }
        table.selectRowIndexes(IndexSet(integer: activeIndex), byExtendingSelection: false)
        table.scrollRowToVisible(activeIndex)
    }

    func numberOfRows(in tableView: NSTableView) -> Int { documentNames.count }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        let identifier = NSUserInterfaceItemIdentifier("DocumentName")
        let cell: NSTableCellView
        if let reused = tableView.makeView(withIdentifier: identifier, owner: self) as? NSTableCellView {
            cell = reused
        } else {
            cell = NSTableCellView()
            cell.identifier = identifier
            let label = NSTextField(labelWithString: "")
            label.lineBreakMode = .byTruncatingMiddle
            label.translatesAutoresizingMaskIntoConstraints = false
            cell.addSubview(label)
            cell.textField = label
            NSLayoutConstraint.activate([
                label.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 8),
                label.trailingAnchor.constraint(equalTo: cell.trailingAnchor, constant: -8),
                label.centerYAnchor.constraint(equalTo: cell.centerYAnchor)
            ])
        }
        cell.textField?.stringValue = documentNames[row]
        cell.toolTip = documentNames[row]
        return cell
    }

    func tableViewSelectionDidChange(_ notification: Notification) {
        guard !updatingSelection, table.selectedRow >= 0 else { return }
        onSelect?(table.selectedRow)
    }
}
