import AppKit

public protocol TabBarDelegate: AnyObject {
    func tabSelected(at index: Int)
    func tabClosed(at index: Int)
    func newTabRequested()
}

public final class TabBarView: ThemeBackgroundView {
    static let height: CGFloat = 32
    public override var themeBackgroundColor: NSColor { Theme.gutterBackground }
    public weak var delegate: TabBarDelegate?

    private var scrollView: NSScrollView!
    private var tabsContainer: NSView!
    private var newTabButton: NSButton!

    private struct Tab: Equatable {
        let id: UUID
        let title: String
        let isModified: Bool
    }

    private var tabs: [Tab] = []
    private var activeIndex: Int = 0

    public override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        setupUI()
    }

    public required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupUI()
    }

    private func setupUI() {
        wantsLayer = true
        layer?.backgroundColor = Theme.gutterBackground.cgColor

        newTabButton = NSButton(title: "", target: self, action: #selector(newTabClicked))
        newTabButton.image = NSImage(systemSymbolName: "plus", accessibilityDescription: "New Tab")
        newTabButton.setAccessibilityLabel("New Tab")
        newTabButton.toolTip = "New Tab (⌘N)"
        newTabButton.bezelStyle = .inline
        newTabButton.isBordered = false
        newTabButton.font = NSFont.systemFont(ofSize: 14, weight: .medium)
        newTabButton.frame = NSRect(x: bounds.width - 32, y: 4, width: 24, height: 24)
        newTabButton.autoresizingMask = [.minXMargin]
        addSubview(newTabButton)

        scrollView = NSScrollView(frame: NSRect(x: 0, y: 0, width: bounds.width - 36, height: bounds.height))
        scrollView.autoresizingMask = [.width, .height]
        scrollView.hasHorizontalScroller = false
        scrollView.hasVerticalScroller = false
        scrollView.borderType = .noBorder
        scrollView.drawsBackground = false

        tabsContainer = NSView(frame: NSRect(x: 0, y: 0, width: bounds.width, height: bounds.height))
        scrollView.documentView = tabsContainer
        addSubview(scrollView)
    }

    public func update(documents: [Document], activeIndex: Int) {
        let tabs = documents.map { Tab(id: $0.id, title: $0.displayName, isModified: $0.isModified) }
        guard self.tabs != tabs || self.activeIndex != activeIndex else { return }
        self.tabs = tabs
        self.activeIndex = activeIndex
        rebuildTabs()
    }

    private func rebuildTabs() {
        tabsContainer.subviews.removeAll()

        var currentX: CGFloat = 8.0
        let tabHeight: CGFloat = bounds.height - 8

        for (index, tab) in tabs.enumerated() {
            let isActive = index == activeIndex
            let titleWidth = (tab.title as NSString).size(withAttributes: [.font: Theme.uiBoldFont]).width
            let extras: CGFloat = (tab.isModified || isActive) ? 56 : 40
            let tabWidth = min(180, ceil(titleWidth) + extras)

            let tabView = TabItemView(
                frame: NSRect(x: currentX, y: 4, width: tabWidth, height: tabHeight),
                title: tab.title,
                isModified: tab.isModified,
                isActive: isActive,
                index: index
            )
            tabView.onSelect = { [weak self] idx in
                self?.delegate?.tabSelected(at: idx)
            }
            tabView.onClose = { [weak self] idx in
                self?.delegate?.tabClosed(at: idx)
            }
            tabsContainer.addSubview(tabView)
            currentX += tabWidth + 4.0
        }

        tabsContainer.frame.size.width = max(bounds.width - 36, currentX + 8.0)
        if tabsContainer.subviews.indices.contains(activeIndex) {
            let activeTab = tabsContainer.subviews[activeIndex]
            activeTab.scrollToVisible(activeTab.bounds)
        }
    }

    @objc private func newTabClicked() {
        delegate?.newTabRequested()
    }

    public override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        // Bottom border
        Theme.border.setStroke()
        let path = NSBezierPath()
        path.move(to: NSPoint(x: 0, y: 0.5))
        path.line(to: NSPoint(x: bounds.width, y: 0.5))
        path.lineWidth = 1.0
        path.stroke()
    }
}

private final class TabItemView: NSView {
    var onSelect: ((Int) -> Void)?
    var onClose: ((Int) -> Void)?

    private let index: Int
    private let isActive: Bool
    private let isModified: Bool
    private var pointerInside = false
    private var hoverTrackingArea: NSTrackingArea?

    init(frame frameRect: NSRect, title: String, isModified: Bool, isActive: Bool, index: Int) {
        self.isActive = isActive
        self.isModified = isModified
        self.index = index
        super.init(frame: frameRect)
        self.wantsLayer = true
        // Selection and close are sibling native controls. Nesting buttons hides
        // either the close action or the selector in AppKit's exported AX tree.
        setAccessibilityElement(false)
        toolTip = title
        self.layer?.cornerRadius = 6
        self.layer?.masksToBounds = true
        self.layer?.backgroundColor = isActive ? Theme.activeTab.cgColor : NSColor.clear.cgColor

        let selectButton = NSButton(title: title, target: self, action: #selector(selectClicked))
        selectButton.isBordered = false
        selectButton.setButtonType(.momentaryChange)
        selectButton.alignment = .left
        selectButton.font = isActive ? Theme.uiBoldFont : Theme.uiFont
        selectButton.attributedTitle = NSAttributedString(string: title, attributes: [
            .font: isActive ? Theme.uiBoldFont : Theme.uiFont,
            .foregroundColor: isActive ? Theme.foreground : Theme.textMuted
        ])
        selectButton.cell?.lineBreakMode = .byTruncatingTail
        let labelStart: CGFloat = (isActive || isModified) ? 24 : 12
        selectButton.frame = NSRect(x: labelStart, y: 0, width: frame.width - labelStart - 24, height: frame.height)
        selectButton.setAccessibilityRole(.radioButton)
        selectButton.setAccessibilityLabel(title)
        selectButton.setAccessibilityHelp(isModified ? "Unsaved changes" : nil)
        selectButton.setAccessibilityValue(NSNumber(value: isActive))
        addSubview(selectButton)

        let closeName = "Close " + title
        let closeBtn = NSButton(title: "", target: self, action: #selector(closeClicked))
        closeBtn.image = NSImage(systemSymbolName: "xmark", accessibilityDescription: closeName)
        closeBtn.setAccessibilityLabel(closeName)
        closeBtn.toolTip = closeName
        closeBtn.bezelStyle = .inline
        closeBtn.isBordered = false
        closeBtn.image = closeBtn.image?.withSymbolConfiguration(.init(pointSize: 9, weight: .medium))
        closeBtn.contentTintColor = Theme.textMuted
        closeBtn.frame = NSRect(x: frame.width - 24, y: 0, width: 24, height: frame.height)
        addSubview(closeBtn)
    }

    required init?(coder: NSCoder) {
        fatalError()
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        refreshBackground()
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        refreshBackground()
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let hoverTrackingArea {
            removeTrackingArea(hoverTrackingArea)
        }
        let area = NSTrackingArea(rect: .zero, options: [.inVisibleRect, .mouseEnteredAndExited, .activeInKeyWindow],
                                  owner: self, userInfo: nil)
        hoverTrackingArea = area
        addTrackingArea(area)
    }

    override func mouseEntered(with event: NSEvent) {
        pointerInside = true
        refreshBackground()
    }

    override func mouseExited(with event: NSEvent) {
        pointerInside = false
        refreshBackground()
    }

    private func refreshBackground() {
        let background = isActive ? Theme.activeTab : pointerInside ? Theme.tabHover : .clear
        effectiveAppearance.performAsCurrentDrawingAppearance {
            layer?.backgroundColor = background.cgColor
        }
        needsDisplay = true
    }

    @objc private func selectClicked() {
        onSelect?(index)
    }

    @objc private func closeClicked() {
        onClose?(index)
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        if isActive {
            Theme.border.setStroke()
            let path = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), xRadius: 6, yRadius: 6)
            path.lineWidth = 1.0
            path.stroke()
        }

        if isActive || isModified {
            (isModified ? Theme.signalOrange : Theme.activeIndicator).setFill()
            NSBezierPath(ovalIn: NSRect(x: 12, y: bounds.midY - 3, width: 6, height: 6)).fill()
        }
    }
}
