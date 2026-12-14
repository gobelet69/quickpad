# Changelog

## 1.2.2 — 2026-12-14

- Reduce repeated line-number work when opening and editing large text files.
- Write recovery data once on a successful open and retry if that write fails.
- Keep the current file, encoding, and unsaved draft if Save As fails.

## 1.2.1 — 2026-12-13

- Centred the compact toolbar and its native window buttons in both appearances.
- Refined the sidebar, Find and editor controls, with a matching pressed shape for each group.
- Made modified tabs and the editor caret monochrome.

## 1.2.0 — 2026-12-12

- Redesigned the editor, tab bar, and previews around native macOS controls.
- The active tab is indicated by its background. A neutral dot marks unsaved edits and clears after saving.
- The cursor adapts to light and dark mode.
- Added the new macOS app icon with light and dark variants.

## 1.1.1 — 2026-11-18

- Keep Find and Replace controls usable in narrow editor panes.
- Report the correct cursor line while typing within a line or moving across line endings.
- Update editor chrome and line numbers when switching between light and dark appearances.
- Expose tab selection and close actions as separate accessible controls, and keep the selected tab visible.
- Add Control-Tab and Control-Shift-Tab shortcuts for moving between tabs.
- Isolate build and DMG staging directories and preserve other distribution files during packaging.

The download is a Universal 2 build for macOS 13 or later on Apple Silicon and Intel. It is ad-hoc signed and is not notarised by Apple; macOS may require manual first-launch approval.

## 1.1.0 — 2026-11-17

- Restore open tabs and unsaved text between sessions, with checks before overwriting files changed elsewhere.
- Open files from macOS in the existing QuickPad window.
- Offer QuickPad as the default application for plain text files.
