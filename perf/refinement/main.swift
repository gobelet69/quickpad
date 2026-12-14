import AppKit
import Darwin

final class Weak<T: AnyObject> {
    weak var value: T?
    init(_ value: T?) { self.value = value }
}

func elapsed<T>(_ label: String, _ operation: () throws -> T) rethrows -> T {
    let start = ContinuousClock.now
    let value = try operation()
    measure(label, start.duration(to: .now))
    return value
}

func checkRecovered(_ store: SessionStore, source: URL, modified: Bool) throws {
    let recovered = try store.load()!
    precondition(recovered.documents.count == 1)
    let doc = recovered.documents[0]
    precondition(doc.fileURL == source)
    precondition(doc.isModified == modified)
    let original = try String(contentsOf: source, encoding: .utf8)
    precondition(doc.savedContent == original)
    precondition(doc.content == (modified ? original + " recovery-check" : original))
}

@MainActor
func run() throws -> [Weak<AnyObject>] {
    let args = CommandLine.arguments
    let fixtures = URL(fileURLWithPath: args[1])
    let output = URL(fileURLWithPath: args[2], isDirectory: true)
    let mode = args[3]
    let source = fixtures.appendingPathComponent("text.txt")
    if mode == "recover" {
        try checkRecovered(.standard, source: source, modified: true)
        print("recovered_unsaved_edit_original_unchanged")
        return []
    }

    let application = NSApplication.shared
    application.setActivationPolicy(.prohibited)
    application.finishLaunching()
    UserDefaults.standard.set(true, forKey: "showsLineNumbers")
    UserDefaults.standard.set(true, forKey: "wrapsLines")
    let started = ContinuousClock.now
    let controller = MainWindowController()
    let window = controller.window!
    window.setContentSize(NSSize(width: 1080, height: 640))
    let editor = controller.splitVC.editorView!
    let textView = editor.textView!
    measure("window_construction", started.duration(to: .now))

    let viewReferences: [Weak<AnyObject>] = [controller, window, controller.splitVC!, editor, textView].map {
        Weak<AnyObject>($0)
    }
    if mode == "visual" {
        for width: CGFloat in [620, 900, 1080, 1280] {
            window.setContentSize(NSSize(width: width, height: 640))
            if controller.documents.isEmpty { controller.newDocument() }
            try capture(window, name: "blank-\(Int(width))", output: output)
        }
        controller.openURLs([source])
        try capture(window, name: "text", output: output)
        editor.showFind()
        try capture(window, name: "find", output: output)
        editor.closeFindBar()
        controller.openURLs([fixtures.appendingPathComponent("tree.json")])
        try capture(window, name: "json", output: output)
        window.close()
        return viewReferences
    }
    if mode == "retry" {
        controller.openURLs([source])
        try checkRecovered(.standard, source: source, modified: false)
        print("retry_session_ok")
        return viewReferences
    }
    if mode == "cycles" {
        var refs: [Weak<Document>] = []
        let tabs = ["cycle-a.txt", "cycle-b.txt", "cycle-c.txt"].map { fixtures.appendingPathComponent($0) }
        pump(window, 0.5)
        measure("idle")
        for i in 1...100 {
            let closed: [Weak<Document>] = autoreleasepool {
                controller.openURLs(tabs)
                precondition(controller.documents.count == tabs.count)
                controller.switchToDocument(at: 0)
                let old = controller.documents.map { Weak($0) }
                while controller.documents.count > 1 { controller.closeTab(at: 0) }
                controller.closeTab(at: 0)
                return old
            }
            refs.append(contentsOf: closed)
            pump(window, 0.08)
            if i == 1 || i % 10 == 0 { measure("closed_\(i)") }
        }
        pump(window, 2)
        measure("settled")
        print("document_refs_alive", refs.filter { $0.value != nil }.count, "total", refs.count)
        if let ready = ProcessInfo.processInfo.environment["QUICKPAD_PROBE_READY"] {
            try Data().write(to: URL(fileURLWithPath: ready), options: .atomic)
            pump(window, 20)
        }
        window.close()
        return viewReferences
    }

    pump(window, 0.2)
    measure("idle_start")
    pump(window, 2)
    measure("idle_end")
    let size = mode == "large" ? "large.txt" : "text.txt"
    let path = fixtures.appendingPathComponent(size)
    elapsed("open_text") { controller.openURLs([path]) }
    precondition(controller.currentDocument?.fileURL == path)
    precondition(window.firstResponder === textView)
    if mode == "interruption" {
        textView.insertText(" recovery-check", replacementRange: NSRange(location: textView.string.utf16.count, length: 0))
        try checkRecovered(.standard, source: source, modified: true)
        try Data().write(to: output.appendingPathComponent("ready"), options: .atomic)
        pump(window, 30)
        return viewReferences
    }
    if mode == "large" {
        elapsed("gutter_x10") {
            for _ in 0..<10 { precondition(editor.gutterView.requiredWidth >= 48) }
        }
    }
    let position = textView.string.utf16.count
    for i in 0..<12 {
        elapsed("insertion_\(i)") {
            textView.insertText("x", replacementRange: NSRange(location: position + i, length: 0))
        }
    }
    precondition(controller.currentDocument?.isModified == true && textView.string.hasSuffix("xxxxxxxxxxxx"))
    let sessionURL = SessionStore.standard.url
    let fileSize = try FileManager.default.attributesOfItem(atPath: sessionURL.path)[.size] as! Int
    print("session_bytes", fileSize)
    pump(window, 0.5)
    measure("settled")
    if let undo = textView.undoManager, undo.canUndo {
        let before = textView.string
        undo.undo()
        precondition(before != textView.string)
        undo.redo()
        precondition(before == textView.string)
        print("undo_redo_ok")
    }
    window.close()
    return viewReferences
}

try MainActor.assumeIsolated {
    let references = try autoreleasepool { try run() }
    RunLoop.current.run(until: Date().addingTimeInterval(0.5))
    print("view_refs_after_owner_release", references.map { $0.value != nil })
    if let marker = ProcessInfo.processInfo.environment["QUICKPAD_PROBE_TEARDOWN_READY"] {
        let survivors = references.compactMap { reference -> String? in
            guard let object = reference.value else { return nil }
            let pointer = Unmanaged.passUnretained(object).toOpaque()
            return "0x" + String(UInt(bitPattern: pointer), radix: 16)
        }
        try Data(survivors.joined(separator: "\n").utf8).write(to: URL(fileURLWithPath: marker), options: .atomic)
        RunLoop.current.run(until: Date().addingTimeInterval(20))
        print("view_refs_after_teardown_sample", references.map { $0.value != nil })
    }
}
