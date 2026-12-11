import AppKit

public protocol StatusBarDelegate: AnyObject {
    func previewModeChanged(to mode: PreviewMode)
}

public final class StatusBarView: ThemeBackgroundView {
    static let height: CGFloat = 32
    public override var themeBackgroundColor: NSColor { Theme.statusBackground }
    public weak var delegate: StatusBarDelegate?

    private var cursorLabel: NSTextField!
    private var statsLabel: NSTextField!
    private var encodingLabel: NSTextField!
    private var lineEndingLabel: NSTextField!
    private var languageLabel: NSTextField!
    private var previewSegment: NSSegmentedControl!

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

        cursorLabel = telemetryLabel("Ln 1, Col 1")
        statsLabel = telemetryLabel("")
        let leftStack = NSStackView(views: [cursorLabel, statsLabel])
        leftStack.spacing = 16
        leftStack.setVisibilityPriority(.detachOnlyIfNecessary, for: statsLabel)
        leftStack.alignment = .centerY
        leftStack.translatesAutoresizingMaskIntoConstraints = false
        statsLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        addSubview(leftStack)

        languageLabel = telemetryLabel("Plain Text")
        encodingLabel = telemetryLabel("UTF-8")
        lineEndingLabel = telemetryLabel("LF")

        previewSegment = NSSegmentedControl(labels: ["Source", "Split", "Preview"], trackingMode: .selectOne, target: self, action: #selector(segmentChanged))
        previewSegment.selectedSegment = 0
        previewSegment.controlSize = .small
        previewSegment.setAccessibilityLabel("Editor View Mode")

        let rightStack = NSStackView(views: [languageLabel, encodingLabel, lineEndingLabel, previewSegment])
        rightStack.spacing = 12
        rightStack.setCustomSpacing(16, after: lineEndingLabel)
        rightStack.alignment = .centerY
        rightStack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(rightStack)

        NSLayoutConstraint.activate([
            leftStack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            leftStack.centerYAnchor.constraint(equalTo: centerYAnchor),
            leftStack.trailingAnchor.constraint(lessThanOrEqualTo: rightStack.leadingAnchor, constant: -12),
            rightStack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
            rightStack.centerYAnchor.constraint(equalTo: centerYAnchor)
        ])
    }

    private func telemetryLabel(_ value: String) -> NSTextField {
        let label = NSTextField(labelWithString: value)
        label.font = Theme.gutterFont
        label.textColor = Theme.textMuted
        label.lineBreakMode = .byTruncatingTail
        return label
    }

    public func update(document: Document, line: Int, col: Int, selectionLength: Int) {
        if selectionLength > 0 {
            cursorLabel.stringValue = "Ln \(line), Col \(col) (\(selectionLength) sel)"
        } else {
            cursorLabel.stringValue = "Ln \(line), Col \(col)"
        }

        let totalLines = document.content.reduce(1) { $1 == "\n" ? $0 + 1 : $0 }
        let charCount = document.content.count
        statsLabel.stringValue = "\(totalLines) lines, \(charCount) chars"

        languageLabel.stringValue = document.language.rawValue
        encodingLabel.stringValue = document.encodingName
        lineEndingLabel.stringValue = document.lineEnding.displayName

        let supportsPreview = document.language.hasPreview && !document.isBinary
        previewSegment.setEnabled(supportsPreview, forSegment: 1)
        previewSegment.setEnabled(supportsPreview, forSegment: 2)
        if supportsPreview {
            switch document.previewMode {
            case .source: previewSegment.selectedSegment = 0
            case .split: previewSegment.selectedSegment = 1
            case .preview: previewSegment.selectedSegment = 2
            }
        } else {
            previewSegment.selectedSegment = 0
        }
    }

    @objc private func segmentChanged() {
        let mode: PreviewMode
        switch previewSegment.selectedSegment {
        case 0: mode = .source
        case 1: mode = .split
        case 2: mode = .preview
        default: mode = .source
        }
        delegate?.previewModeChanged(to: mode)
    }

    public override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        // Top border
        Theme.border.setStroke()
        let path = NSBezierPath()
        path.move(to: NSPoint(x: 0, y: bounds.height - 0.5))
        path.line(to: NSPoint(x: bounds.width, y: bounds.height - 0.5))
        path.lineWidth = 1.0
        path.stroke()
    }
}
