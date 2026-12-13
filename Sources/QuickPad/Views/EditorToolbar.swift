import AppKit

@MainActor
final class EditorToolbar: NSObject {
    // The unified titlebar places the native window controls 26 pt from the top.
    static let height: CGFloat = 52
    private static let buttonSize: CGFloat = 38
    private static let cellWidth: CGFloat = 36
    private static let sidebarSymbolSize: CGFloat = 13.65

    private weak var editor: MainWindowController?
    private let titleLabel = NSTextField(labelWithString: "")
    private var sidebarButton: EditorRailButton?
    private var lineNumbersButton: EditorRailButton?
    private var wrapButton: EditorRailButton?

    init(editor: MainWindowController) {
        self.editor = editor
    }

    func attach(to window: NSWindow, above controller: NSViewController) {
        // The standard-height toolbar places the system window buttons on the rail.
        window.toolbarStyle = .unified
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.titlebarSeparatorStyle = .none
        window.toolbar = NSToolbar(identifier: "QuickPadWindowChrome")

        let frame = window.contentView?.bounds ?? NSRect(origin: .zero, size: window.frame.size)
        let root = NSViewController()
        root.view = NSView(frame: frame)
        root.addChild(controller)
        let content = controller.view
        content.translatesAutoresizingMaskIntoConstraints = true
        content.frame = NSRect(x: 0, y: 0, width: frame.width, height: max(0, frame.height - Self.height))
        content.autoresizingMask = [.width, .height]
        root.view.addSubview(content)

        let rail = makeRail()
        rail.frame = NSRect(x: 0, y: content.frame.maxY, width: frame.width, height: Self.height)
        rail.autoresizingMask = [.width, .minYMargin]
        let seam = EditorRailDivider(frame: NSRect(x: 0, y: rail.frame.minY - 1, width: frame.width, height: 1))
        seam.isHorizontal = true
        seam.autoresizingMask = [.width, .minYMargin]
        root.view.addSubview(seam)
        root.view.addSubview(rail)
        window.contentViewController = root
        updateOptions()
    }

    func updateTitle(_ title: String?) {
        titleLabel.stringValue = title ?? "QuickPad"
        titleLabel.toolTip = title
    }

    func updateSidebar(isVisible: Bool) {
        sidebarButton?.isActive = isVisible
        sidebarButton?.toolTip = isVisible ? "Hide Documents" : "Show Documents"
    }

    func updateOptions() {
        guard let view = editor?.splitVC.editorView else { return }
        lineNumbersButton?.isActive = view.showsLineNumbers
        wrapButton?.isActive = view.isLineWrappingEnabled
    }

    private func makeRail() -> NSView {
        let rail = EditorRailSurface()
        rail.setAccessibilityIdentifier("quickpad.rail")

        let sidebar = button("Show Documents", symbol: "sidebar.left", action: #selector(toggleSidebar),
                             round: true, toggle: true, pointSize: Self.sidebarSymbolSize)
        sidebar.sidebarOpenSymbol = NSImage(systemSymbolName: "rectangle.lefthalf.inset.filled", accessibilityDescription: nil)?
            .withSymbolConfiguration(.init(pointSize: Self.sidebarSymbolSize, weight: .medium))
        sidebar.setAccessibilityIdentifier("quickpad.rail.sidebar")
        sidebarButton = sidebar
        titleLabel.setAccessibilityIdentifier("quickpad.rail.title")
        titleLabel.font = .systemFont(ofSize: 13, weight: .semibold)
        titleLabel.lineBreakMode = .byTruncatingTail
        titleLabel.maximumNumberOfLines = 1
        titleLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        let leading = NSStackView(views: [sidebar, titleLabel])
        leading.spacing = 12

        let find = button("Find and Replace (⌘F)", symbol: "magnifyingglass", action: #selector(showFind), pointSize: 12.35)
        find.setAccessibilityIdentifier("quickpad.rail.find")
        let lineNumbers = button("Line Numbers", symbol: "list.number", action: #selector(toggleLineNumbers), toggle: true)
        lineNumbers.setAccessibilityIdentifier("quickpad.rail.lineNumbers")
        lineNumbersButton = lineNumbers
        let wrap = button("Word Wrap", symbol: "text.word.spacing", action: #selector(toggleWordWrap), toggle: true)
        wrap.setAccessibilityIdentifier("quickpad.rail.wrap")
        wrapButton = wrap

        let separator = EditorRailDivider()
        separator.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            separator.widthAnchor.constraint(equalToConstant: 1),
            separator.heightAnchor.constraint(equalToConstant: 16)
        ])
        let settings = button("Settings", symbol: "slider.horizontal.3", action: #selector(showSettings), round: true)
        settings.setAccessibilityIdentifier("quickpad.rail.settings")
        let trailing = NSStackView(views: [group([find]), group([lineNumbers, separator, wrap]), settings])
        trailing.spacing = 9

        for stack in [leading, trailing] {
            stack.alignment = .centerY
            stack.translatesAutoresizingMaskIntoConstraints = false
            rail.addSubview(stack)
        }
        NSLayoutConstraint.activate([
            leading.leadingAnchor.constraint(equalTo: rail.leadingAnchor, constant: 89),
            leading.centerYAnchor.constraint(equalTo: rail.centerYAnchor),
            leading.trailingAnchor.constraint(lessThanOrEqualTo: trailing.leadingAnchor, constant: -12),
            trailing.trailingAnchor.constraint(equalTo: rail.trailingAnchor, constant: -12),
            trailing.centerYAnchor.constraint(equalTo: rail.centerYAnchor)
        ])
        return rail
    }

    private func group(_ children: [NSView]) -> NSView {
        let group = EditorRailGroup(views: children)
        group.alignment = .centerY
        group.spacing = 2
        group.edgeInsets = NSEdgeInsets(top: 2, left: 3, bottom: 2, right: 3)
        group.heightAnchor.constraint(equalToConstant: Self.buttonSize).isActive = true
        return group
    }

    private func button(_ label: String, symbol: String, action: Selector,
                        round: Bool = false, toggle: Bool = false, pointSize: CGFloat = 13) -> EditorRailButton {
        let button = EditorRailButton()
        button.symbol = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?
            .withSymbolConfiguration(.init(pointSize: pointSize, weight: .medium))
        button.isRound = round
        button.target = self
        button.action = action
        button.toolTip = label
        button.setAccessibilityLabel(label)
        button.setAccessibilityRole(toggle ? .checkBox : .button)
        if toggle { button.setAccessibilityValue(NSNumber(value: false)) }
        button.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            button.widthAnchor.constraint(equalToConstant: round ? Self.buttonSize : Self.cellWidth),
            button.heightAnchor.constraint(equalToConstant: round ? Self.buttonSize : 34)
        ])
        return button
    }

    @objc private func toggleSidebar() { editor?.toggleDocumentSidebar() }
    @objc private func showFind() { editor?.showFind() }
    @objc private func toggleLineNumbers() { editor?.toggleLineNumbers() }
    @objc private func toggleWordWrap() { editor?.toggleWordWrap() }
    @objc private func showSettings() { editor?.showEditorSettings() }
}

@MainActor
private func drawRailBezel(in bounds: NSRect, pixel: CGFloat, active: Bool = false) {
    let frame = bounds.insetBy(dx: pixel / 2, dy: pixel / 2)
    let radius = frame.height / 2
    let path = NSBezierPath(roundedRect: frame, xRadius: radius, yRadius: radius)
    (active ? Theme.railSelected : Theme.railBezel).setFill()
    path.fill()
    let outline = NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast
        ? NSColor.secondaryLabelColor : Theme.railBorder
    outline.setStroke()
    path.lineWidth = pixel
    path.stroke()
}

private final class EditorRailSurface: NSView {
    override func draw(_ dirtyRect: NSRect) {
        Theme.railBackground.setFill()
        bounds.intersection(dirtyRect).fill()
    }
}

private final class EditorRailGroup: NSStackView {
    override func draw(_ dirtyRect: NSRect) {
        let pixel = 1 / (window?.backingScaleFactor ?? 1)
        drawRailBezel(in: bounds, pixel: pixel)
        let interior = bounds.insetBy(dx: pixel, dy: pixel)
        NSGraphicsContext.saveGraphicsState()
        NSBezierPath(roundedRect: interior, xRadius: interior.height / 2, yRadius: interior.height / 2).addClip()
        let children = arrangedSubviews
        for (index, child) in children.enumerated() {
            guard let button = child as? EditorRailButton, button.isActive || button.isHighlighted else { continue }
            let leading = index > 0 ? children[index - 1].frame.maxX : bounds.minX
            let trailing = index < children.count - 1 ? children[index + 1].frame.minX : bounds.maxX
            NSColor.labelColor.withAlphaComponent(button.isHighlighted ? 0.18 : 0.08).setFill()
            NSRect(x: leading, y: bounds.minY, width: max(0, trailing - leading), height: bounds.height).fill()
        }
        NSGraphicsContext.restoreGraphicsState()
        super.draw(dirtyRect)
    }
}

private final class EditorRailDivider: NSView {
    var isHorizontal = false

    override func draw(_ dirtyRect: NSRect) {
        let pixel = 1 / (window?.backingScaleFactor ?? 1)
        Theme.railHairline.setFill()
        NSRect(x: bounds.minX, y: isHorizontal ? bounds.maxY - pixel : bounds.minY,
               width: isHorizontal ? bounds.width : pixel,
               height: isHorizontal ? pixel : bounds.height).fill()
    }
}

private final class EditorRailButton: NSControl {
    var symbol: NSImage?
    var isRound = false
    var isActive = false {
        didSet {
            setAccessibilityValue(NSNumber(value: isActive))
            updatePressAppearance()
        }
    }

    var sidebarOpenSymbol: NSImage?
    var displayedSymbol: NSImage? { isActive ? sidebarOpenSymbol ?? symbol : symbol }
    private var sidebarTrackingArea: NSTrackingArea?
    private var isHoveringSidebar = false {
        didSet { if oldValue != isHoveringSidebar { needsDisplay = true } }
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let sidebarTrackingArea { removeTrackingArea(sidebarTrackingArea) }
        guard sidebarOpenSymbol != nil else {
            sidebarTrackingArea = nil
            return
        }
        let area = NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
                                  owner: self, userInfo: nil)
        addTrackingArea(area)
        sidebarTrackingArea = area
        if let window, window.isKeyWindow {
            isHoveringSidebar = bounds.contains(convert(window.mouseLocationOutsideOfEventStream, from: nil))
        } else {
            isHoveringSidebar = false
        }
    }

    override func mouseEntered(with event: NSEvent) {
        isHoveringSidebar = true
    }

    override func mouseExited(with event: NSEvent) {
        isHoveringSidebar = false
    }

    private var showsKeyboardFocus = false

    override init(frame: NSRect) {
        super.init(frame: frame)
        cell = NSActionCell()
        focusRingType = .none
        cell?.focusRingType = .none
        setAccessibilityElement(true)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override var acceptsFirstResponder: Bool { isEnabled }

    override var isHighlighted: Bool {
        didSet {
            guard isHighlighted != oldValue else { return }
            updatePressAppearance()
        }
    }

    private func updatePressAppearance() {
        needsDisplay = true
        if let group = superview as? EditorRailGroup {
            group.needsDisplay = true
            group.displayIfNeeded()
        } else {
            displayIfNeeded()
        }
    }

    override func becomeFirstResponder() -> Bool {
        let event = NSApp.currentEvent
        showsKeyboardFocus = event?.type == .keyDown && event?.modifierFlags.contains(.command) == false
        needsDisplay = true
        return super.becomeFirstResponder()
    }

    override func resignFirstResponder() -> Bool {
        showsKeyboardFocus = false
        needsDisplay = true
        return super.resignFirstResponder()
    }

    override func mouseDown(with event: NSEvent) {
        guard isEnabled, let window else { return }
        showsKeyboardFocus = false
        isHighlighted = true
        defer { isHighlighted = false }
        while let next = window.nextEvent(matching: [.leftMouseDragged, .leftMouseUp]) {
            let inside = bounds.contains(convert(next.locationInWindow, from: nil))
            if next.type == .leftMouseUp {
                isHighlighted = false
                if inside { performClick(nil) }
                return
            }
            isHighlighted = inside
        }
    }

    override func keyDown(with event: NSEvent) {
        showsKeyboardFocus = true
        needsDisplay = true
        if event.charactersIgnoringModifiers == " " || event.charactersIgnoringModifiers == "\r" {
            performClick(nil)
        } else {
            super.keyDown(with: event)
        }
    }

    override func performClick(_ sender: Any?) {
        guard isEnabled, let action else { return }
        _ = sendAction(action, to: target)
    }

    override func accessibilityPerformPress() -> Bool {
        guard isEnabled, action != nil else { return false }
        performClick(nil)
        return true
    }

    override func draw(_ dirtyRect: NSRect) {
        let pixel = 1 / (window?.backingScaleFactor ?? 1)
        if isRound && sidebarOpenSymbol == nil {
            drawRailBezel(in: bounds, pixel: pixel, active: isActive)
        }
        if (isHighlighted || isHoveringSidebar) && !(superview is EditorRailGroup) {
            NSColor.labelColor.withAlphaComponent(isHighlighted ? 0.13 : 0.07).setFill()
            NSBezierPath(ovalIn: bounds.insetBy(dx: pixel, dy: pixel)).fill()
        }
        let focused = showsKeyboardFocus && window?.isKeyWindow == true && window?.firstResponder === self
        if focused {
            let frame = bounds.insetBy(dx: 2, dy: 2)
            let path = isRound ? NSBezierPath(ovalIn: frame) : NSBezierPath(roundedRect: frame, xRadius: 6, yRadius: 6)
            NSColor.secondaryLabelColor.setStroke()
            path.lineWidth = 1
            path.stroke()
        }
        if let symbol = displayedSymbol {
            let tint: NSColor = !isEnabled ? .disabledControlTextColor
                : sidebarOpenSymbol != nil && !isActive && !isHighlighted && !isHoveringSidebar ? .secondaryLabelColor : .labelColor
            let image = symbol.withSymbolConfiguration(.init(paletteColors: [tint])) ?? symbol
            image.draw(in: NSRect(x: bounds.midX - image.size.width / 2, y: bounds.midY - image.size.height / 2,
                                 width: image.size.width, height: image.size.height))
        }
    }
}
