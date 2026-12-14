import Foundation

public enum LineEnding: String, CaseIterable, Sendable {
    case lf = "\n"
    case crlf = "\r\n"
    case cr = "\r"

    public var displayName: String {
        switch self {
        case .lf: return "LF"
        case .crlf: return "CRLF"
        case .cr: return "CR"
        }
    }

    public static func detect(in string: String) -> LineEnding {
        var crlfCount = 0
        var lfCount = 0
        var crCount = 0

        var bytes = string.utf8.makeIterator()
        var next = bytes.next()
        while let byte = next {
            next = bytes.next()
            switch byte {
            case 0x0D:
                if next == 0x0A {
                    crlfCount += 1
                    next = bytes.next()
                } else {
                    crCount += 1
                }
            case 0x0A:
                lfCount += 1
            default:
                break
            }
            if crlfCount + lfCount + crCount > 1000 { break }
        }

        if crlfCount >= lfCount && crlfCount >= crCount && crlfCount > 0 {
            return .crlf
        } else if crCount > lfCount && crCount > crlfCount {
            return .cr
        } else {
            return .lf
        }
    }

    public func normalize(text: String) -> String {
        let normalized = text.replacingOccurrences(of: "\r\n", with: "\n")
                             .replacingOccurrences(of: "\r", with: "\n")
        if self == .lf {
            return normalized
        }
        return normalized.replacingOccurrences(of: "\n", with: self.rawValue)
    }
}
