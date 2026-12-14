import AppKit

public enum PreviewMode: String, CaseIterable, Sendable {
    case source = "Source"
    case split = "Split"
    case preview = "Preview"
}

public final class Document {
    public let id: UUID = UUID()
    public var fileURL: URL?
    public var content: String {
        didSet {
            markModified()
        }
    }
    public private(set) var savedContent: String
    public private(set) var isModified: Bool = false

    public var encoding: String.Encoding
    public var encodingName: String
    public var hasBOM: Bool
    public var lineEnding: LineEnding
    public var language: Language
    public var isBinary: Bool
    public var previewMode: PreviewMode = .source

    public var recoveryDiskConflict = false
    public var cursorPosition: Int = 0
    public var scrollOffset: NSPoint = .zero
    public var cachedTextStorage: NSTextStorage?
    public private(set) var fileModificationDate: Date?

    public init(
        fileURL: URL? = nil,
        content: String = "",
        encoding: String.Encoding = .utf8,
        encodingName: String = "UTF-8",
        hasBOM: Bool = false,
        lineEnding: LineEnding = .lf,
        language: Language = .plainText,
        isBinary: Bool = false
    ) {
        self.fileURL = fileURL
        self.content = content
        self.savedContent = content
        self.encoding = encoding
        self.encodingName = encodingName
        self.hasBOM = hasBOM
        self.lineEnding = lineEnding
        self.language = language
        self.isBinary = isBinary

        if let fileURL = fileURL {
            self.fileModificationDate = Self.modificationDate(for: fileURL)
        }
    }

    public var displayName: String {
        fileURL?.lastPathComponent ?? "Untitled"
    }

    public var title: String {
        isModified ? "\(displayName) •" : displayName
    }

    public func markModified() {
        isModified = content != savedContent
    }

    public func markSaved() {
        savedContent = content
        isModified = false
        if let fileURL = fileURL {
            fileModificationDate = Self.modificationDate(for: fileURL)
        }
    }

    public static func open(url: URL) throws -> Document {
        let data = try Data(contentsOf: url)
        let result = FileEncodingDetector.detect(data: data)
        let lineEnding = LineEnding.detect(in: result.text)
        let language = Language.detect(for: url)

        let doc = Document(
            fileURL: url,
            content: result.text,
            encoding: result.encoding,
            encodingName: result.encodingName,
            hasBOM: result.hasBOM,
            lineEnding: lineEnding,
            language: language,
            isBinary: result.isBinary
        )
        // Automatically enable split preview for formats that support it (Markdown, JSON, CSV, etc.)
        if language.previewKind != nil {
            doc.previewMode = .split
        }
        return doc
    }

    public func reload() throws {
        guard let url = fileURL else { return }
        let data = try Data(contentsOf: url)
        let result = FileEncodingDetector.detect(data: data)
        self.content = result.text
        self.encoding = result.encoding
        self.encodingName = result.encodingName
        self.hasBOM = result.hasBOM
        self.lineEnding = LineEnding.detect(in: result.text)
        self.isBinary = result.isBinary
        self.savedContent = result.text
        self.isModified = false
        self.fileModificationDate = Self.modificationDate(for: url)
    }

    public func checkExternalModification() -> Bool {
        guard let url = fileURL, let lastKnown = fileModificationDate else { return false }
        guard let currentMod = Self.modificationDate(for: url) else { return false }
        return currentMod > lastKnown
    }

    public func save() throws {
        guard let url = fileURL else {
            throw NSError(domain: "QuickPad", code: 400, userInfo: [NSLocalizedDescriptionKey: "No file URL specified for save"])
        }
        try write(to: url, encoding: encoding, encodingName: encodingName)
        markSaved()
    }

    public func save(to url: URL, encoding: String.Encoding? = nil) throws {
        let destinationEncodingName: String
        if let encoding {
            destinationEncodingName = encoding == .utf8 ? (hasBOM ? "UTF-8 with BOM" : "UTF-8") : "Custom"
        } else {
            destinationEncodingName = encodingName
        }
        let destinationEncoding = encoding ?? self.encoding
        try write(to: url, encoding: destinationEncoding, encodingName: destinationEncodingName)

        fileURL = url
        language = Language.detect(for: url)
        self.encoding = destinationEncoding
        encodingName = destinationEncodingName
        markSaved()
    }

    private func write(to url: URL, encoding: String.Encoding, encodingName: String) throws {
        guard !Self.isProtectedDirectory(url: url) else {
            throw NSError(domain: "QuickPad", code: 403, userInfo: [NSLocalizedDescriptionKey: "Protected Directory: Saving directly into /Documents/MASTER is strictly forbidden."])
        }
        guard !isBinary else {
            throw NSError(domain: "QuickPad", code: 403, userInfo: [NSLocalizedDescriptionKey: "Saving binary files is prevented to avoid file corruption"])
        }

        // Apply line ending normalization if needed
        let textToWrite = lineEnding.normalize(text: content)

        guard let data = FileEncodingDetector.data(for: textToWrite, encoding: encoding, hasBOM: hasBOM) else {
            throw NSError(domain: "QuickPad", code: 422, userInfo: [NSLocalizedDescriptionKey: "Failed to encode document in \(encodingName)"])
        }

        // Safe atomic write
        try data.write(to: url, options: .atomic)
    }

    public static func isProtectedDirectory(url: URL) -> Bool {
        let raw = url.path.lowercased()
        let standardized = url.standardizedFileURL.path.lowercased()
        let canonical = url.resolvingSymlinksInPath().path.lowercased()
        for p in [raw, standardized, canonical] {
            if p.contains("/documents/master/") || p.hasSuffix("/documents/master") {
                return true
            }
        }
        return false
    }

    private static func modificationDate(for url: URL) -> Date? {
        (try? FileManager.default.attributesOfItem(atPath: url.path)[.modificationDate]) as? Date
    }
}
