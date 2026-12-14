from pathlib import Path
import sys

source = Path(sys.argv[1])
fixtures = Path(sys.argv[2])
fixtures.mkdir(parents=True, exist_ok=True)
line = "QuickPad fixture — Unicode e\u0301 📝 and ASCII\n"
(fixtures / "text.txt").write_text(line * 640, encoding="utf-8")
(fixtures / "large.txt").write_text(line * 32000, encoding="utf-8")
(fixtures / "tree.json").write_text('{"label":"Reference","options":{"compact":true},"rows":[1,2,3]}')
for i, suffix in enumerate("abc"):
    (fixtures / f"cycle-{suffix}.txt").write_text(f"cycle {i} sample line\n" * 300)

# Instrument only the disposable source copy. Device profiles and user files are out of scope.
store = source / "Models/SessionStore.swift"
text = store.read_text()
default = "FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]"
write = "        try data.write(to: url, options: .atomic)"
assert text.count(default) == text.count(write) == 1
text = text.replace(default, 'URL(fileURLWithPath: ProcessInfo.processInfo.environment["QUICKPAD_PROBE_PROFILE"]!)')
text = text.replace("    let url: URL", '''    private static var failures = ProcessInfo.processInfo.environment["QUICKPAD_PROBE_RETRY"] == "1" ? 1 : 0

    let url: URL''')
text = text.replace(write, '''        if Self.failures > 0 {
            Self.failures -= 1
            print("simulated_recovery_write_failure")
            throw CocoaError(.fileWriteUnknown)
        }
''' + write + '''
        print("recovery_write", data.count)''')
store.write_text(text)
