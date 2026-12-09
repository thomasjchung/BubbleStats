import Foundation

/// Extracts the plain text from a message's `attributedBody` blob
/// (an NSArchiver "typedstream" containing an NSAttributedString).
enum AttributedBodyDecoder {
    static func decode(_ data: Data) -> String? {
        let bytes = [UInt8](data)
        if let text = decodeTypedStream(bytes) { return text }
        return legacyScan(bytes)
    }

    /// Layout after the class name is roughly: `NSString` 01 94 84 01 `+` <len> <utf8...>
    /// where <len> is one byte, or 0x81 + UInt16 LE, or 0x82 + UInt32 LE.
    private static func decodeTypedStream(_ bytes: [UInt8]) -> String? {
        for marker in ["NSString", "NSMutableString"] {
            guard let start = find(Array(marker.utf8), in: bytes) else { continue }
            var pos = start + marker.utf8.count
            let limit = min(pos + 16, bytes.count)
            while pos < limit, bytes[pos] != 0x2B { pos += 1 }   // '+'
            guard pos < limit else { continue }
            pos += 1
            guard pos < bytes.count else { continue }

            var length = 0
            switch bytes[pos] {
            case 0x81:
                guard pos + 2 < bytes.count else { continue }
                length = Int(bytes[pos + 1]) | Int(bytes[pos + 2]) << 8
                pos += 3
            case 0x82:
                guard pos + 4 < bytes.count else { continue }
                length = Int(bytes[pos + 1]) | Int(bytes[pos + 2]) << 8
                    | Int(bytes[pos + 3]) << 16 | Int(bytes[pos + 4]) << 24
                pos += 5
            default:
                length = Int(bytes[pos])
                pos += 1
            }
            guard length > 0, pos + length <= bytes.count,
                  let text = String(bytes: bytes[pos..<pos + length], encoding: .utf8) else { continue }
            return text
        }
        return nil
    }

    private static func find(_ needle: [UInt8], in haystack: [UInt8]) -> Int? {
        guard needle.count <= haystack.count else { return nil }
        outer: for i in 0...(haystack.count - needle.count) {
            for j in 0..<needle.count where haystack[i + j] != needle[j] { continue outer }
            return i
        }
        return nil
    }

    /// Fallback heuristic for blobs that don't match the expected layout.
    private static func legacyScan(_ bytes: [UInt8]) -> String? {
        guard let start = find(Array("NSString".utf8), in: bytes) else { return nil }
        let offset = start + 8
        var pos = offset
        while pos < bytes.count && pos < offset + 20 {
            let length = Int(bytes[pos])
            let s = pos + 1, e = s + length
            if length > 0, e <= bytes.count,
               let str = String(bytes: bytes[s..<e], encoding: .utf8),
               !str.isEmpty,
               str.allSatisfy({ !$0.isASCII || ($0.asciiValue ?? 0) >= 32 || $0 == "\n" }) {
                return str
            }
            pos += 1
        }
        return nil
    }
}
