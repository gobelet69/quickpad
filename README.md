# QuickPad

A native macOS text editor with tabs, find and replace, and file previews beside the source. It renders Markdown and HTML, shows JSON, YAML, TOML and XML as trees, and displays CSV and TSV as tables.

[Download the latest release](https://github.com/gobelet69/quickpad/releases/latest) · [Screenshots and format gallery](https://111iridescence.org/apps/quickpad)

## Install

The universal DMG requires macOS 13 or later and runs on Apple Silicon and Intel. Open it and drag QuickPad into Applications. The release page also includes SHA-256 checksums. The current build is signed ad hoc and has no Apple notarization.

QuickPad preserves the file’s encoding and line endings when you save. Open tabs and unsaved edits can be restored from a separate local recovery copy.

## Build from source

With Xcode and Swift 6 installed, run the tests and create a universal app bundle:

```sh
./test.sh
APP_BUNDLE=/tmp/QuickPad.app UNIVERSAL=1 ./build.sh release
```

[Changelog](CHANGELOG.md) · [Performance tests](perf/refinement/README.md) · [MIT license](LICENSE)
