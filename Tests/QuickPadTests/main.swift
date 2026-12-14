import Foundation
import AppKit

var testsPassed = 0
var testsFailed = 0

func assertEqual<T: Equatable>(_ a: T, _ b: T, _ message: String = "", file: String = #file, line: Int = #line) {
    if a == b {
        testsPassed += 1
    } else {
        testsFailed += 1
        print("❌ FAIL [\(URL(fileURLWithPath: file).lastPathComponent):\(line)]: expected \(b), got \(a) \(message)")
    }
}

func assertTrue(_ condition: Bool, _ message: String = "", file: String = #file, line: Int = #line) {
    if condition {
        testsPassed += 1
    } else {
        testsFailed += 1
        print("❌ FAIL [\(URL(fileURLWithPath: file).lastPathComponent):\(line)]: condition was false \(message)")
    }
}

func assertFalse(_ condition: Bool, _ message: String = "", file: String = #file, line: Int = #line) {
    assertTrue(!condition, message, file: file, line: line)
}

print("▸ Running QuickPad Test Suite...")

// 1. Encoding Tests
print("  • Testing Encoding Detection & BOM...")
let text = "Hello, 111iridescence! Prismatic Atelier 🌈"
let data = text.data(using: .utf8)!
let r1 = FileEncodingDetector.detect(data: data)
assertEqual(r1.text, text)
assertEqual(r1.encoding, .utf8)
assertFalse(r1.hasBOM)
assertFalse(r1.isBinary)
assertEqual(r1.encodingName, "UTF-8")

var bomData = Data([0xEF, 0xBB, 0xBF])
bomData.append(text.data(using: .utf8)!)
let r2 = FileEncodingDetector.detect(data: bomData)
assertEqual(r2.text, text)
assertTrue(r2.hasBOM)
assertEqual(r2.encodingName, "UTF-8 with BOM")

var utf16LE = Data([0xFF, 0xFE])
utf16LE.append(text.data(using: .utf16LittleEndian)!)
let r3 = FileEncodingDetector.detect(data: utf16LE)
assertEqual(r3.text, text)
assertEqual(r3.encoding, .utf16LittleEndian)
assertTrue(r3.hasBOM)

var utf16BE = Data([0xFE, 0xFF])
utf16BE.append(text.data(using: .utf16BigEndian)!)
let r4 = FileEncodingDetector.detect(data: utf16BE)
assertEqual(r4.text, text)
assertEqual(r4.encoding, .utf16BigEndian)
assertTrue(r4.hasBOM)

// Binary Detection
let binBytes: [UInt8] = [0x7F, 0x45, 0x4C, 0x46, 0x00, 0x00, 0x01]
let rBin = FileEncodingDetector.detect(data: Data(binBytes))
assertTrue(rBin.isBinary)
assertEqual(rBin.encodingName, "Binary")

// Line Endings
print("  • Testing Line Ending Detection & Normalization...")
let unix = "A\nB\nC"
let win = "A\r\nB\r\nC"
let mac = "A\rB\rC"
assertEqual(LineEnding.detect(in: unix), .lf)
assertEqual(LineEnding.detect(in: win), .crlf)
assertEqual(LineEnding.detect(in: mac), .cr)
assertEqual(LineEnding.crlf.normalize(text: unix), win)
assertEqual(LineEnding.lf.normalize(text: win), unix)
assertEqual(LineEnding.detect(in: "e\u{301}\r\n📄\n"), .crlf, "CRLF wins a mixed-ending tie")
assertEqual(LineEnding.detect(in: String(repeating: "text\n", count: 1001) + String(repeating: "text\r", count: 1200)),
            .lf, "Preserve the existing sampling cutoff")
assertEqual(LineEnding.detect(in: "Unicode separators: \u{2028}\u{2029}"), .lf)

// 2. CSV Parser Tests
print("  • Testing CSV / TSV Parsing...")
let csvText = "id,name,role\n1,Alice,Engineer\n2,\"Bob, Jr.\",\"\"\"Designer\"\"\""
let csvDoc = CSVDocument.parse(text: csvText)
assertEqual(csvDoc.headers, ["id", "name", "role"])
assertEqual(csvDoc.rows.count, 2)
assertEqual(csvDoc.rows[0], ["1", "Alice", "Engineer"])
assertEqual(csvDoc.rows[1], ["2", "Bob, Jr.", "\"Designer\""])

let tsvText = "a\tb\tc\n1\t2\t3"
let tsvDoc = CSVDocument.parse(text: tsvText, delimiter: "\t")
assertEqual(tsvDoc.headers, ["a", "b", "c"])
assertEqual(tsvDoc.rows.count, 1)
assertEqual(tsvDoc.rows[0], ["1", "2", "3"])

// 3. JSON Node Hierarchy Tests
print("  • Testing JSON Tree & Path Extraction...")
let jsonSample = """
{
  "product": "QuickPad",
  "version": 1.0,
  "features": ["preview", "native_speed"],
  "meta": { "studio": "111iridescence" }
}
"""
let jData = jsonSample.data(using: .utf8)!
let jObj = try! JSONSerialization.jsonObject(with: jData, options: [])
let jRoot = JSONNode(key: nil, value: jObj, jsonPath: "")
assertFalse(jRoot.isLeaf)
assertEqual(jRoot.children.count, 4)
if let featNode = jRoot.children.first(where: { $0.key == "features" }) {
    assertEqual(featNode.children.count, 2)
    assertEqual(featNode.children[0].jsonPath, "features[0]")
}

// 4. Markdown Parser Tests
print("  • Testing Markdown (GFM) Parsing...")
let mdSample = """
# QuickPad

- [x] Fast launch
- [ ] Legacy overhead

| Feature | Status |
| --- | --- |
| **Bold Feature** | *Italic Status* |
| Previews | Supported |

```swift
let editor = "ultra-fast"
```
"""
let html = MarkdownParser.toHTML(markdown: mdSample, isDark: true)
assertTrue(html.contains("<h1>QuickPad</h1>"))
assertTrue(html.contains("<li class=\"task-list-item\">"))
assertTrue(html.contains("<table>"))
assertTrue(html.contains("<td><strong>Bold Feature</strong></td>"))
assertTrue(html.contains("<td><em>Italic Status</em></td>"))
assertTrue(html.contains("<code class=\"language-swift\">let editor = &quot;ultra-fast&quot;</code>"))

// 5. Language Detection & Syntax Highlighter
print("  • Testing Language Detection & Syntax Highlighting...")
assertEqual(Language.detect(for: URL(fileURLWithPath: "main.swift")), .swift)
assertEqual(Language.detect(for: URL(fileURLWithPath: "script.py")), .python)
assertEqual(Language.detect(for: URL(fileURLWithPath: "lib.rs")), .rust)
assertEqual(Language.detect(for: URL(fileURLWithPath: "data.json")), .json)
assertEqual(Language.detect(for: URL(fileURLWithPath: "doc.md")), .markdown)
assertEqual(Language.detect(for: URL(fileURLWithPath: "config.yaml")), .yaml)
assertEqual(Language.detect(for: URL(fileURLWithPath: "app.toml")), .toml)
assertEqual(Language.detect(for: URL(fileURLWithPath: "data.csv")), .csv)
assertEqual(Language.detect(for: URL(fileURLWithPath: "index.html")), .html)

let storage = NSTextStorage(string: "import Foundation\nlet count: Int = 42\n// comment")
let hl = SyntaxHighlighter(language: .swift)
hl.highlight(storage: storage, in: NSRange(location: 0, length: storage.length))
var colorCount = 0
storage.enumerateAttributes(in: NSRange(location: 0, length: storage.length)) { attrs, _, _ in
    if attrs[.foregroundColor] != nil { colorCount += 1 }
}
assertTrue(colorCount > 0)

// 6. Document Safety & Roundtrip
print("  • Testing Document Safety & Atomic Writes...")
let tempFile = FileManager.default.temporaryDirectory.appendingPathComponent("quickpad_test_\(UUID().uuidString).txt")
let docContent = "Hello 111iridescence\nLine 2 with UTF-8: 💎\nLine 3"
let testDoc = Document(fileURL: tempFile, content: docContent, encoding: .utf8, lineEnding: .lf)
try! testDoc.save()
assertFalse(testDoc.isModified)

let openedDoc = try! Document.open(url: tempFile)
assertEqual(openedDoc.content, docContent)
assertEqual(openedDoc.encoding, .utf8)
assertEqual(openedDoc.lineEnding, .lf)

// Verify binary file write protection
let binDoc = Document(fileURL: tempFile, content: "malicious binary write", isBinary: true)
var caughtError = false
do {
    try binDoc.save()
} catch {
    caughtError = true
}
assertTrue(caughtError, "Binary document write should be safely blocked")

// A failed Save As must leave the edited document bound to its original file.
let saveAsSource = FileManager.default.temporaryDirectory.appendingPathComponent("quickpad-save-as-\(UUID().uuidString).txt")
try! docContent.write(to: saveAsSource, atomically: true, encoding: .utf8)
let saveAsDoc = try! Document.open(url: saveAsSource)
let originalModificationDate = saveAsDoc.fileModificationDate
let originalEncodingName = saveAsDoc.encodingName
let originalLanguage = saveAsDoc.language
saveAsDoc.content = "edited draft"
let unavailableDestination = saveAsSource.deletingLastPathComponent()
    .appendingPathComponent(UUID().uuidString, isDirectory: true)
    .appendingPathComponent("redirect.json")
var rejectedSaveAs = false
do {
    try saveAsDoc.save(to: unavailableDestination, encoding: .utf16LittleEndian)
} catch {
    rejectedSaveAs = true
}
assertTrue(rejectedSaveAs, "Save As should fail if the destination folder is missing")
assertEqual(saveAsDoc.fileURL, saveAsSource)
assertEqual(saveAsDoc.language, originalLanguage)
assertEqual(saveAsDoc.encoding, .utf8)
assertEqual(saveAsDoc.encodingName, originalEncodingName)
assertEqual(saveAsDoc.fileModificationDate, originalModificationDate)
assertEqual(saveAsDoc.savedContent, docContent)
assertTrue(saveAsDoc.isModified)
assertEqual(try! String(contentsOf: saveAsSource, encoding: .utf8), docContent)
do {
    try saveAsDoc.save()
    assertEqual(try String(contentsOf: saveAsSource, encoding: .utf8), "edited draft")
} catch {
    assertTrue(false, "A regular save after a failed Save As should still work")
}
let savedCopy = saveAsSource.deletingPathExtension().appendingPathExtension("json")
try! saveAsDoc.save(to: savedCopy, encoding: .utf16LittleEndian)
assertEqual(saveAsDoc.fileURL, savedCopy)
assertEqual(saveAsDoc.language, .json)
assertEqual(saveAsDoc.encoding, .utf16LittleEndian)
assertEqual(saveAsDoc.encodingName, "Custom")
assertFalse(saveAsDoc.isModified)
assertEqual(try! String(contentsOf: savedCopy, encoding: .utf16LittleEndian), "edited draft")
try? FileManager.default.removeItem(at: savedCopy)
try? FileManager.default.removeItem(at: saveAsSource)

// Verify MASTER directory safety protection (including case variations and relative paths)
let homeURL = FileManager.default.homeDirectoryForCurrentUser
let masterProtectedURL = homeURL.appendingPathComponent("Documents/MASTER/forbidden.txt")
let masterDoc = Document(fileURL: masterProtectedURL, content: "prohibited write")
var caughtMasterError = false
do {
    try masterDoc.save()
} catch {
    caughtMasterError = true
}
assertTrue(caughtMasterError, "Saving to /Documents/MASTER must be strictly prohibited")

// Case-insensitive and relative path boundary checks
assertTrue(Document.isProtectedDirectory(url: homeURL.appendingPathComponent("documents/master/secret.txt")), "Lowercase documents/master must be blocked")
assertTrue(Document.isProtectedDirectory(url: homeURL.appendingPathComponent("Documents/Master/nested/file.txt")), "Mixed-case Documents/Master must be blocked")
assertTrue(Document.isProtectedDirectory(url: homeURL.appendingPathComponent("Documents/Other/../MASTER/file.txt")), "Relative /../MASTER must be blocked")
assertTrue(Document.isProtectedDirectory(url: homeURL.appendingPathComponent("Documents/MASTER")), "Direct directory path must be blocked")
assertFalse(Document.isProtectedDirectory(url: homeURL.appendingPathComponent("Documents/Masterpiece/safe.txt")), "Non-master prefixes must be allowed")

// Verify Markdown XSS link sanitization and CSP protection
let maliciousMarkdown = "[Click me](javascript:alert(1)) and [Safe Link](https://111iridescence.org)"
let sanitizedHTML = MarkdownParser.toHTML(markdown: maliciousMarkdown, isDark: false)
assertFalse(sanitizedHTML.contains("href=\"javascript:"), "javascript: URIs must be sanitized")
assertTrue(sanitizedHTML.contains("href=\"https://111iridescence.org\""), "https URLs must be preserved")
assertTrue(sanitizedHTML.contains("Content-Security-Policy"), "Strict Content Security Policy meta tag must be present")

// Recovery keeps unsaved text separate from the original file.
let sessionDir = FileManager.default.temporaryDirectory.appendingPathComponent("quickpad-session-\(UUID().uuidString)")
let sessionStore = SessionStore(url: sessionDir.appendingPathComponent("session.json"))
let draft = Document()
draft.content = "unsaved draft"
openedDoc.content = "unsaved edit"
try! sessionStore.save(documents: [draft, openedDoc], activeIndex: 1)
let restored = try! sessionStore.load()!
assertEqual(restored.documents.count, 2)
assertEqual(restored.activeIndex, 1)
assertEqual(restored.documents[0].content, "unsaved draft")
assertTrue(restored.documents[0].isModified)
assertEqual(restored.documents[1].content, "unsaved edit")
assertTrue(restored.documents[1].isModified)
assertEqual(try! String(contentsOf: tempFile, encoding: .utf8), docContent)
try! "external change".write(to: tempFile, atomically: true, encoding: .utf8)
let conflicted = try! sessionStore.load()!
assertTrue(conflicted.documents[1].recoveryDiskConflict)
assertEqual(conflicted.documents[1].content, "unsaved edit")

// Exercise recovery failures using only the isolated test profile.
let manager = FileManager.default
let sessionURL = sessionStore.url
let goodRecovery = try! Data(contentsOf: sessionURL)
let sessionPermissions = try! manager.attributesOfItem(atPath: sessionURL.path)[.posixPermissions] as? NSNumber
assertEqual(sessionPermissions?.intValue, 0o600, "Recovery files should be private")
try! manager.setAttributes([.posixPermissions: 0o500], ofItemAtPath: sessionDir.path)
if !manager.isWritableFile(atPath: sessionDir.path) {
    var denied = false
    do {
        try sessionStore.save(documents: [Document(content: "replacement")], activeIndex: 0)
    } catch {
        denied = true
    }
    assertTrue(denied, "An unwritable recovery directory must reject an atomic replacement")
    assertEqual(try! Data(contentsOf: sessionURL), goodRecovery)
}
try! manager.setAttributes([.posixPermissions: 0o700], ofItemAtPath: sessionDir.path)
let corruptRecovery = Data("invalid session JSON".utf8)
try! corruptRecovery.write(to: sessionURL, options: .atomic)
var rejectedCorruptSession = false
do {
    _ = try sessionStore.load()
} catch {
    rejectedCorruptSession = true
}
assertTrue(rejectedCorruptSession, "A corrupt session should fail to load without being replaced")
assertEqual(try! Data(contentsOf: sessionURL), corruptRecovery)
try? FileManager.default.removeItem(at: sessionDir)

try? FileManager.default.removeItem(at: tempFile)

// Exercise actual AppKit geometry rather than duplicating layout constants.
print("  • Testing Compact Find Layout & Appearance...")
let testApplication = NSApplication.shared

let gutterTextView = NSTextView(frame: .zero)
let widthProbe = LineNumberGutterView(textView: gutterTextView)
for content in [
    "e\u{301}\n👩🏽‍💻\r\nLast\r",
    String(repeating: "α\n", count: 100_000),
    String(repeating: "\r\n", count: 100_000),
    String(repeating: "x\r\ny\n", count: 50_000),
] {
    gutterTextView.string = content
    let lines = content.reduce(1) { $1 == "\n" ? $0 + 1 : $0 }
    let glyphWidth = ("0" as NSString).size(withAttributes: [.font: Theme.gutterFont]).width
    let expected = max(LineNumberGutterView.minimumWidth, ceil(CGFloat(String(lines).count) * glyphWidth) + 16)
    assertEqual(widthProbe.requiredWidth, expected, "Gutter width must match the existing grapheme-based count")
}

for width: CGFloat in [580, 280] {
    let bar = FindBarView(frame: NSRect(x: 0, y: 0, width: width, height: 120))
    bar.layoutSubtreeIfNeeded()
    func checkControls(_ view: NSView) {
        for child in view.subviews {
            if child is NSControl {
                let rect = child.convert(child.bounds, to: bar)
                assertTrue(rect.minX >= -0.5 && rect.maxX <= width + 0.5, "Find control outside \(width)pt: \(rect)")
            }
            checkControls(child)
        }
    }
    checkControls(bar)
}
let appearanceBar = FindBarView(frame: NSRect(x: 0, y: 0, width: 580, height: 120))
for mode in [NSAppearance.Name.darkAqua, .aqua] {
    appearanceBar.appearance = NSAppearance(named: mode)
    appearanceBar.viewDidChangeEffectiveAppearance()
    var expectedColor: NSColor!
    appearanceBar.effectiveAppearance.performAsCurrentDrawingAppearance {
        expectedColor = NSColor(cgColor: Theme.surface.cgColor)?.usingColorSpace(.sRGB)
    }
    let actualColor = appearanceBar.layer?.backgroundColor.flatMap { NSColor(cgColor: $0)?.usingColorSpace(.sRGB) }
    assertTrue(actualColor != nil && abs(actualColor!.redComponent - expectedColor.redComponent) < 0.001,
               "Find background did not update for \(mode)")
}
testApplication.appearance = NSAppearance(named: .darkAqua)
assertFalse(Theme.isDark(NSAppearance(named: .aqua)), "Explicit view appearance must override app appearance")
testApplication.appearance = nil

let accessibleTabs = TabBarView(frame: NSRect(x: 0, y: 0, width: 280, height: 34))
accessibleTabs.update(documents: [Document(), Document(), Document(), Document()], activeIndex: 3)
func allControls(_ view: NSView) -> [NSView] { view.subviews.flatMap { [$0] + allControls($0) } }
let tabControls = allControls(accessibleTabs)
assertTrue(tabControls.contains { $0.accessibilityLabel() == "New Tab" }, "New tab needs an action name")
assertEqual(tabControls.filter { $0.accessibilityRole() == .radioButton }.count, 4, "Every tab must expose selection semantics")
assertTrue(tabControls.contains { $0.accessibilityLabel() == "Close Untitled" }, "Tab close must identify the document")

let tabSelectors = tabControls.filter { $0.accessibilityRole() == .radioButton }
let independentlyAccessibleCloseButtons = tabSelectors.flatMap { selector in
    (selector.superview?.subviews ?? []).filter { $0.accessibilityLabel()?.hasPrefix("Close ") == true }
}
assertEqual(independentlyAccessibleCloseButtons.count, 4, "Tab selection and close must be independent accessibility controls")
final class TabActionProbe: TabBarDelegate {
    var selected: Int?; var closed: Int?
    func tabSelected(at index: Int) { selected = index }
    func tabClosed(at index: Int) { closed = index }
    func newTabRequested() {}
}
let tabProbe = TabActionProbe()
accessibleTabs.delegate = tabProbe
(tabSelectors.first as? NSButton)?.performClick(nil)
assertEqual(tabProbe.selected, 0, "Native tab selection must dispatch the matching document")
(independentlyAccessibleCloseButtons.first as? NSButton)?.performClick(nil)
assertEqual(tabProbe.closed, 0, "Native close must dispatch independently from selection")

// Check the editor's real selection callback, including line terminators and UTF-16 offsets.
final class CursorStatsProbe: EditorViewDelegate {
    var line = 0
    var col = 0
    func editorTextDidChange(_ editor: EditorView) {}
    func editorCursorMoved(_ editor: EditorView, line: Int, col: Int, selectionLength: Int) {
        self.line = line
        self.col = col
    }
}
let cursorEditor = EditorView(frame: NSRect(x: 0, y: 0, width: 640, height: 480))
let cursorProbe = CursorStatsProbe()
cursorEditor.delegate = cursorProbe
let cursorCases: [(String, Int, Int, Int)] = [
    ("", 0, 1, 1),
    ("hello", 0, 1, 1),
    ("hello", 5, 1, 6),
    ("one\ntwo", 3, 1, 4),
    ("one\ntwo", 4, 2, 1),
    ("one\ntwo", 7, 2, 4),
    ("one\n", 4, 2, 1),
    ("one\n\n", 5, 3, 1),
    ("one\r\ntwo", 5, 2, 1),
    ("one\rtwo", 4, 2, 1),
    ("a\u{2028}b", 2, 2, 1),
    ("🌈x", 3, 1, 4),
]
for (text, offset, line, col) in cursorCases {
    cursorEditor.textView.string = text
    cursorEditor.textView.setSelectedRange(NSRange(location: offset, length: 0))
    cursorEditor.textViewDidChangeSelection(Notification(name: NSTextView.didChangeSelectionNotification, object: cursorEditor.textView))
    assertEqual(cursorProbe.line, line, "Cursor line at UTF-16 offset \(offset) in \(text.debugDescription)")
    assertEqual(cursorProbe.col, col, "Cursor column at UTF-16 offset \(offset) in \(text.debugDescription)")
}

print("--------------------------------------------------")
print("All checks finished: \(testsPassed) assertions passed, \(testsFailed) failed.")
if testsFailed > 0 {
    exit(1)
} else {
    print("✓ TEST SUITE PASSED")
}
