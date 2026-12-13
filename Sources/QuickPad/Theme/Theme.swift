import AppKit

public enum Theme {
    private static func color(_ rgb: UInt32) -> NSColor {
        NSColor(srgbRed: Double((rgb >> 16) & 0xFF) / 255,
                green: Double((rgb >> 8) & 0xFF) / 255,
                blue: Double(rgb & 0xFF) / 255, alpha: 1)
    }

    private static func adaptive(light: UInt32, dark: UInt32) -> NSColor {
        NSColor(name: nil) { appearance in
            color(isDark(appearance) ? dark : light)
        }
    }

    static let railBackground = adaptive(light: 0xF1F2F3, dark: 0x262728)
    static let railBezel = adaptive(light: 0xFAFAFA, dark: 0x1E1F20)
    static let railBorder = adaptive(light: 0xCACCCE, dark: 0x3A3B3D)
    static let railSelected = adaptive(light: 0xFFFFFF, dark: 0x4A4B4D)
    static let railHairline = adaptive(light: 0xD6D6D6, dark: 0x333333)

    static let editorInk = adaptive(light: 0x000000, dark: 0xFFFFFF)
    static let activeIndicator = adaptive(light: 0x082F35, dark: 0x8EB1B8)
    static let activeTab = adaptive(light: 0xFFFFFF, dark: 0x282C31)
    static let tabHover = adaptive(light: 0xDDE1E6, dark: 0x282C31)
    static let statusBackground = adaptive(light: 0xF4F6F8, dark: 0x202327)

    public static func isDark(_ appearance: NSAppearance? = nil) -> Bool {
        if let appearance = appearance {
            return appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        }
        if let app = NSApp, app.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua {
            return true
        }
        return false
    }

    public static let background = adaptive(light: 0xFFFFFF, dark: 0x17191C)
    public static let surface = adaptive(light: 0xFFFFFF, dark: 0x202327)
    public static let foreground = adaptive(light: 0x17191C, dark: 0xE8EBEF)
    public static let textMuted = adaptive(light: 0x4A5058, dark: 0xA5ACB4)
    public static let border = adaptive(light: 0xD1D6DC, dark: 0x2E3339)
    public static let gutterBackground = adaptive(light: 0xF4F6F8, dark: 0x1B1E22)
    public static let gutterText = textMuted
    public static let selection = adaptive(light: 0xD8ECEF, dark: 0x28484F)

    // Syntax Highlighting Palette
    public static let syntaxKeyword: NSColor = NSColor(name: nil) { appearance in
        Theme.isDark(appearance)
            ? NSColor(srgbRed: 0xC0/255.0, green: 0x84/255.0, blue: 0xFC/255.0, alpha: 1.0) // violet-400
            : NSColor(srgbRed: 0x7E/255.0, green: 0x22/255.0, blue: 0xCE/255.0, alpha: 1.0) // violet-700
    }

    public static let syntaxString: NSColor = NSColor(name: nil) { appearance in
        Theme.isDark(appearance)
            ? NSColor(srgbRed: 0x34/255.0, green: 0xD3/255.0, blue: 0x99/255.0, alpha: 1.0) // emerald-400
            : NSColor(srgbRed: 0x05/255.0, green: 0x96/255.0, blue: 0x69/255.0, alpha: 1.0) // emerald-600
    }

    public static let syntaxComment: NSColor = NSColor(name: nil) { appearance in
        Theme.isDark(appearance)
            ? NSColor(srgbRed: 0x76/255.0, green: 0x6E/255.0, blue: 0x82/255.0, alpha: 1.0)
            : NSColor(srgbRed: 0x8E/255.0, green: 0x85/255.0, blue: 0x96/255.0, alpha: 1.0)
    }

    public static let syntaxNumber: NSColor = NSColor(name: nil) { appearance in
        Theme.isDark(appearance)
            ? NSColor(srgbRed: 0xFB/255.0, green: 0x92/255.0, blue: 0x3C/255.0, alpha: 1.0) // orange-400
            : NSColor(srgbRed: 0xEA/255.0, green: 0x58/255.0, blue: 0x0C/255.0, alpha: 1.0) // orange-600
    }

    public static let syntaxType: NSColor = NSColor(name: nil) { appearance in
        Theme.isDark(appearance)
            ? NSColor(srgbRed: 0x60/255.0, green: 0xA5/255.0, blue: 0xFA/255.0, alpha: 1.0) // blue-400
            : NSColor(srgbRed: 0x25/255.0, green: 0x63/255.0, blue: 0xEB/255.0, alpha: 1.0) // blue-600
    }

    public static let syntaxFunction: NSColor = NSColor(name: nil) { appearance in
        Theme.isDark(appearance)
            ? NSColor(srgbRed: 0xF4/255.0, green: 0x72/255.0, blue: 0xB6/255.0, alpha: 1.0) // pink-400
            : NSColor(srgbRed: 0xDB/255.0, green: 0x27/255.0, blue: 0x77/255.0, alpha: 1.0) // pink-600
    }

    public static let syntaxTag: NSColor = NSColor(name: nil) { appearance in
        Theme.isDark(appearance)
            ? NSColor(srgbRed: 0x2D/255.0, green: 0xD4/255.0, blue: 0xBF/255.0, alpha: 1.0) // teal-400
            : NSColor(srgbRed: 0x0D/255.0, green: 0x94/255.0, blue: 0x88/255.0, alpha: 1.0) // teal-600
    }

    public static let syntaxAttribute: NSColor = NSColor(name: nil) { appearance in
        Theme.isDark(appearance)
            ? NSColor(srgbRed: 0xFA/255.0, green: 0xCC/255.0, blue: 0x15/255.0, alpha: 1.0) // yellow-400
            : NSColor(srgbRed: 0xCA/255.0, green: 0x8A/255.0, blue: 0x04/255.0, alpha: 1.0) // yellow-600
    }

    // Typography
    public static var editorFont: NSFont {
        if #available(macOS 10.15, *) {
            return NSFont.monospacedSystemFont(ofSize: 13.0, weight: .regular)
        } else {
            return NSFont(name: "Menlo", size: 13.0) ?? NSFont.userFixedPitchFont(ofSize: 13.0)!
        }
    }

    public static var gutterFont: NSFont {
        if #available(macOS 10.15, *) {
            return NSFont.monospacedSystemFont(ofSize: 12.0, weight: .regular)
        } else {
            return NSFont(name: "Menlo", size: 12.0) ?? NSFont.userFixedPitchFont(ofSize: 12.0)!
        }
    }

    public static var uiFont: NSFont {
        return NSFont.systemFont(ofSize: 12.0, weight: .regular)
    }

    public static var uiBoldFont: NSFont {
        return NSFont.systemFont(ofSize: 12.0, weight: .semibold)
    }

    public static var uiSmallFont: NSFont {
        return NSFont.systemFont(ofSize: 11.0, weight: .regular)
    }
}

/// Resolve layer colors again when the effective appearance changes. Keep draw(_:) enabled.
public class ThemeBackgroundView: NSView {
    public var themeBackgroundColor: NSColor { Theme.background }
    public override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        refreshThemeBackground()
    }
    public override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        refreshThemeBackground()
    }
    private func refreshThemeBackground() {
        effectiveAppearance.performAsCurrentDrawingAppearance {
            layer?.backgroundColor = themeBackgroundColor.cgColor
        }
        needsDisplay = true
    }
}
