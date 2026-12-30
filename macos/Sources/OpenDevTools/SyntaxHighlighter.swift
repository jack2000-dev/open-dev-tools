import AppKit
import SwiftUI

enum SyntaxLanguage: Equatable, Hashable {
    case plain
    case masked
    case connstr(highlightBroken: Bool)
    case json
    case yaml
    case dotenv
    case scrubber
    case authHeader
    case cli
    case prisma
    case escapeOutput
}

struct HighlightSpan {
    let range: NSRange
    let color: NSColor
    let background: NSColor?
    let weight: NSFont.Weight

    init(range: NSRange, color: NSColor, background: NSColor? = nil, weight: NSFont.Weight = .regular) {
        self.range = range
        self.color = color
        self.background = background
        self.weight = weight
    }
}

@MainActor
enum SyntaxHighlighter {
    /// Hard cap on UTF-16 code units so pasting multi-megabyte logs stays instant.
    static let maxHighlightLength = 60_000

    private struct FontKey: Hashable {
        let sizeTenths: Int
        let weightRaw: CGFloat
    }

    private struct AttributedCacheKey: Hashable {
        let text: String
        let language: SyntaxLanguage
        let sizeTenths: Int
        let isPrimaryBase: Bool
    }

    private static var fontCache: [FontKey: NSFont] = [:]
    private static var attributedCache: [AttributedCacheKey: AttributedString] = [:]

    static func monoFont(size: CGFloat, weight: NSFont.Weight) -> NSFont {
        let key = FontKey(sizeTenths: Int((size * 10).rounded()), weightRaw: weight.rawValue)
        if let cached = fontCache[key] { return cached }
        let f = NSFont.monospacedSystemFont(ofSize: size, weight: weight)
        fontCache[key] = f
        return f
    }

    private static func swiftUIWeight(_ w: NSFont.Weight) -> Font.Weight {
        switch w {
        case .bold: return .bold
        case .semibold: return .semibold
        case .medium: return .medium
        default: return .regular
        }
    }

    // MARK: - AppKit NSTextStorage Application

    static func apply(
        to textStorage: NSTextStorage,
        text: String,
        language: SyntaxLanguage,
        fontSize: CGFloat,
        baseColor: NSColor
    ) {
        let nsLen = textStorage.length
        guard nsLen > 0 else { return }

        let fullRange = NSRange(location: 0, length: nsLen)
        let baseFont = monoFont(size: fontSize, weight: .regular)
        let baseAttrs: [NSAttributedString.Key: Any] = [
            .font: baseFont,
            .foregroundColor: baseColor,
        ]

        textStorage.beginEditing()
        textStorage.setAttributes(baseAttrs, range: fullRange)

        if language != .plain && nsLen <= maxHighlightLength {
            let tokenSpans = spans(for: text, language: language)
            for span in tokenSpans {
                guard span.range.location >= 0,
                      span.range.length > 0,
                      span.range.location + span.range.length <= nsLen else { continue }
                var attrs: [NSAttributedString.Key: Any] = [.foregroundColor: span.color]
                if span.weight != .regular {
                    attrs[.font] = monoFont(size: fontSize, weight: span.weight)
                }
                if let bg = span.background {
                    attrs[.backgroundColor] = bg
                }
                textStorage.addAttributes(attrs, range: span.range)
            }
        }
        textStorage.endEditing()
    }

    // MARK: - SwiftUI AttributedString Builder

    static func attributedSwiftUI(
        _ text: String,
        language: SyntaxLanguage,
        fontSize: CGFloat = 12,
        baseColor: Color = .primary
    ) -> AttributedString {
        let cacheKey = AttributedCacheKey(
            text: text,
            language: language,
            sizeTenths: Int((fontSize * 10).rounded()),
            isPrimaryBase: baseColor == .primary
        )
        if let cached = attributedCache[cacheKey] {
            return cached
        }

        var result = AttributedString(text)
        result.font = .system(size: fontSize, weight: .regular, design: .monospaced)
        result.foregroundColor = baseColor

        guard language != .plain, !text.isEmpty, text.utf16.count <= maxHighlightLength else {
            return result
        }

        let tokenSpans = spans(for: text, language: language)
        for span in tokenSpans {
            guard span.range.length > 0,
                  let swiftRange = Range(span.range, in: text),
                  let startIdx = AttributedString.Index(swiftRange.lowerBound, within: result),
                  let endIdx = AttributedString.Index(swiftRange.upperBound, within: result),
                  startIdx < endIdx else { continue }

            result[startIdx..<endIdx].foregroundColor = Color(nsColor: span.color)
            if span.weight != .regular {
                result[startIdx..<endIdx].font = .system(
                    size: fontSize,
                    weight: swiftUIWeight(span.weight),
                    design: .monospaced
                )
            }
            if let bg = span.background {
                result[startIdx..<endIdx].backgroundColor = Color(nsColor: bg)
            }
        }

        if attributedCache.count >= 64 {
            attributedCache.removeAll(keepingCapacity: true)
        }
        attributedCache[cacheKey] = result
        return result
    }

    // MARK: - Dispatcher

    static func spans(for text: String, language: SyntaxLanguage) -> [HighlightSpan] {
        let u = Array(text.utf16)
        guard !u.isEmpty, u.count <= maxHighlightLength else { return [] }

        switch language {
        case .plain:
            return []
        case .masked:
            return highlightMasked(u)
        case .connstr(let highlightBroken):
            return highlightConnStr(u, highlightBroken: highlightBroken)
        case .json:
            return highlightJSON(u)
        case .yaml:
            return highlightYAML(u)
        case .dotenv:
            return highlightDotEnv(u)
        case .scrubber:
            return highlightScrubber(u)
        case .authHeader:
            return highlightAuthHeader(u)
        case .cli:
            return highlightCLI(u)
        case .prisma:
            return highlightPrisma(u)
        case .escapeOutput:
            return highlightEscapeOutput(u)
        }
    }

    // MARK: - UTF-16 Helpers

    private static let uColon: UInt16 = 58       // :
    private static let uSlash: UInt16 = 47       // /
    private static let uBackslash: UInt16 = 92   // \
    private static let uAt: UInt16 = 64          // @
    private static let uQuestion: UInt16 = 63    // ?
    private static let uHash: UInt16 = 35        // #
    private static let uPercent: UInt16 = 37     // %
    private static let uAmp: UInt16 = 38         // &
    private static let uEq: UInt16 = 61          // =
    private static let uSemi: UInt16 = 59        // ;
    private static let uComma: UInt16 = 44       // ,
    private static let uDot: UInt16 = 46         // .
    private static let uQuote: UInt16 = 34       // "
    private static let uSQuote: UInt16 = 39      // '
    private static let uSpace: UInt16 = 32       // ' '
    private static let uTab: UInt16 = 9          // \t
    private static let uLF: UInt16 = 10          // \n
    private static let uCR: UInt16 = 13          // \r
    private static let uLAngle: UInt16 = 60      // <
    private static let uRAngle: UInt16 = 62      // >
    private static let uLBrace: UInt16 = 123     // {
    private static let uRBrace: UInt16 = 125     // }
    private static let uLBracket: UInt16 = 91    // [
    private static let uRBracket: UInt16 = 93    // ]
    private static let uDollar: UInt16 = 36      // $
    private static let uDash: UInt16 = 45        // -
    private static let uUnderscore: UInt16 = 95  // _
    private static let uPipe: UInt16 = 124       // |
    private static let uPlus: UInt16 = 43        // +
    private static let uBullet: UInt16 = 0x2022  // •

    private static func isHex(_ c: UInt16) -> Bool {
        (c >= 48 && c <= 57) || (c >= 65 && c <= 70) || (c >= 97 && c <= 102)
    }

    private static func isDigit(_ c: UInt16) -> Bool {
        c >= 48 && c <= 57
    }

    private static func isUpperOrDigitOrUnderscore(_ c: UInt16) -> Bool {
        (c >= 65 && c <= 90) || (c >= 48 && c <= 57) || c == uUnderscore
    }

    private static func isIdentChar(_ c: UInt16) -> Bool {
        (c >= 65 && c <= 90) || (c >= 97 && c <= 122) || (c >= 48 && c <= 57) || c == uUnderscore
    }

    private static func isWS(_ c: UInt16) -> Bool {
        c == uSpace || c == uTab || c == uLF || c == uCR
    }

    private static func sliceString(_ u: [UInt16], _ start: Int, _ end: Int) -> String {
        guard start < end, start >= 0, end <= u.count else { return "" }
        return String(utf16CodeUnits: Array(u[start..<end]), count: end - start)
    }

    private static func matchesASCII(_ u: [UInt16], at pos: Int, _ ascii: [UInt16]) -> Bool {
        guard pos >= 0, pos + ascii.count <= u.count else { return false }
        for i in 0..<ascii.count {
            if u[pos + i] != ascii[i] { return false }
        }
        return true
    }

    private static func matchesASCIICaseInsensitive(_ u: [UInt16], at pos: Int, lower: [UInt16]) -> Bool {
        guard pos >= 0, pos + lower.count <= u.count else { return false }
        for i in 0..<lower.count {
            var ch = u[pos + i]
            if ch >= 65 && ch <= 90 { ch += 32 }
            if ch != lower[i] { return false }
        }
        return true
    }

    private static func asciiUnits(_ s: String) -> [UInt16] {
        Array(s.utf16)
    }

    private static let uOdtSecPrefix = asciiUnits("__ODT_SEC_")
    private static let uOdtSecSuffix = asciiUnits("__")
    private static let uOdtSecBare = asciiUnits("__ODT_SEC__")
    private static let uRedactedTag = asciiUnits("<REDACTED>")
    private static let uExportSpace = asciiUnits("export ")
    private static let uTrueWord = asciiUnits("true")
    private static let uFalseWord = asciiUnits("false")
    private static let uNullWord = asciiUnits("null")
    private static let uYamlDocSep = asciiUnits("---")
    private static let uYamlDocEnd = asciiUnits("...")
    private static let uAuthHeader = asciiUnits("authorization:")
    private static let uBearerSpace = asciiUnits("bearer ")
    private static let uBasicSpace = asciiUnits("basic ")

    private static func scanPlaceholderToken(_ u: [UInt16], at pos: Int) -> Int? {
        // __ODT_SEC__ (sensitive query params)
        if matchesASCII(u, at: pos, uOdtSecBare) {
            return pos + uOdtSecBare.count
        }
        // __ODT_SEC_1__
        if matchesASCII(u, at: pos, uOdtSecPrefix) {
            var i = pos + uOdtSecPrefix.count
            let digitStart = i
            while i < u.count && isDigit(u[i]) { i += 1 }
            if i > digitStart && matchesASCII(u, at: i, uOdtSecSuffix) {
                return i + uOdtSecSuffix.count
            }
        }
        // <REDACTED> or <DB_PASS_1>, <JWT_1>, <PRIVATE_KEY_1>, etc.
        if pos < u.count && u[pos] == uLAngle {
            var i = pos + 1
            guard i < u.count && u[i] >= 65 && u[i] <= 90 else { return nil }
            var hasUnderscoreOrRedacted = false
            while i < u.count && isUpperOrDigitOrUnderscore(u[i]) {
                if u[i] == uUnderscore { hasUnderscoreOrRedacted = true }
                i += 1
            }
            if i < u.count && u[i] == uRAngle {
                let len = i - pos + 1
                if hasUnderscoreOrRedacted || matchesASCII(u, at: pos, uRedactedTag) {
                    return pos + len
                }
            }
        }
        return nil
    }

    private static func isMaskedValue(_ u: [UInt16], _ start: Int, _ end: Int) -> Bool {
        var s = start
        var e = end
        if e - s >= 2 && ((u[s] == uQuote && u[e - 1] == uQuote) || (u[s] == uSQuote && u[e - 1] == uSQuote)) {
            s += 1
            e -= 1
        }
        if s >= e { return false }
        if let endPos = scanPlaceholderToken(u, at: s), endPos == e {
            return true
        }
        var allBullets = true
        for i in s..<e {
            if u[i] != uBullet { allBullets = false; break }
        }
        return allBullets
    }

    // MARK: - 1. Masked / Scrubber Highlighters

    private static func highlightMasked(_ u: [UInt16]) -> [HighlightSpan] {
        var out: [HighlightSpan] = []
        var i = 0
        while i < u.count {
            if let end = scanPlaceholderToken(u, at: i) {
                out.append(HighlightSpan(
                    range: NSRange(location: i, length: end - i),
                    color: .systemGreen,
                    background: NSColor.systemGreen.withAlphaComponent(0.14),
                    weight: .semibold
                ))
                i = end
                continue
            }
            i += 1
        }
        return out
    }

    private static func highlightScrubber(_ u: [UInt16]) -> [HighlightSpan] {
        var out: [HighlightSpan] = []
        var i = 0
        while i < u.count {
            if let end = scanPlaceholderToken(u, at: i) {
                out.append(HighlightSpan(
                    range: NSRange(location: i, length: end - i),
                    color: .systemGreen,
                    background: NSColor.systemGreen.withAlphaComponent(0.15),
                    weight: .semibold
                ))
                i = end
                continue
            }
            i += 1
        }
        return out
    }

    // MARK: - 2. Connection String Highlighter (URI + ADO.NET + Broken Chars)

    private static func highlightConnStr(_ u: [UInt16], highlightBroken: Bool) -> [HighlightSpan] {
        var out: [HighlightSpan] = []
        let n = u.count
        var start = 0
        var end = n

        while start < end && isWS(u[start]) { start += 1 }
        while end > start && isWS(u[end - 1]) { end -= 1 }
        guard start < end else { return out }

        // Handle optional `export KEY="..."` or `DATABASE_URL=...` wrapper
        if matchesASCII(u, at: start, uExportSpace) {
            out.append(HighlightSpan(range: NSRange(location: start, length: 6), color: .systemPurple, weight: .semibold))
            start += 7
            while start < end && (u[start] == uSpace || u[start] == uTab) { start += 1 }
        }

        // Check for KEY= prefix before any ://
        if let eqPos = findEnvPrefixEq(u, start: start, end: end) {
            out.append(HighlightSpan(range: NSRange(location: start, length: eqPos - start), color: .systemBlue, weight: .medium))
            out.append(HighlightSpan(range: NSRange(location: eqPos, length: 1), color: .tertiaryLabelColor))
            start = eqPos + 1
            if start < end && (u[start] == uQuote || u[start] == uSQuote) {
                let q = u[start]
                out.append(HighlightSpan(range: NSRange(location: start, length: 1), color: .tertiaryLabelColor))
                start += 1
                if end > start && u[end - 1] == q {
                    out.append(HighlightSpan(range: NSRange(location: end - 1, length: 1), color: .tertiaryLabelColor))
                    end -= 1
                }
            }
        }

        guard start < end else { return out }

        // Check for `scheme://`
        if let schemeSep = findSchemeSep(u, start: start, end: end) {
            // Optional `jdbc:` prefix (e.g. jdbc:postgresql://)
            let schemeLen = (schemeSep + 3) - start
            out.append(HighlightSpan(range: NSRange(location: start, length: schemeLen), color: .systemBlue, weight: .semibold))

            let restStart = schemeSep + 3
            let schemeStr = sliceString(u, start, schemeSep).lowercased()

            // Prisma sqlserver://host:1433;database=db;user=u;password=p uses semicolon params
            if schemeStr == "sqlserver" {
                highlightSemicolonURI(u, start: restStart, end: end, highlightBroken: highlightBroken, into: &out)
                return out
            }

            highlightURIRest(u, start: restStart, end: end, highlightBroken: highlightBroken, into: &out)
            return out
        }

        // ADO.NET `Server=...;Database=...;User ID=...;Password=...;`
        if containsChar(u, uEq, start: start, end: end) && containsChar(u, uSemi, start: start, end: end) {
            highlightADONet(u, start: start, end: end, highlightBroken: highlightBroken, into: &out)
            return out
        }

        return out
    }

    private static func findEnvPrefixEq(_ u: [UInt16], start: Int, end: Int) -> Int? {
        var i = start
        guard i < end && ((u[i] >= 65 && u[i] <= 90) || (u[i] >= 97 && u[i] <= 122) || u[i] == uUnderscore) else {
            return nil
        }
        while i < end && isIdentChar(u[i]) { i += 1 }
        if i < end && u[i] == uEq {
            // Make sure it's not ADO.NET (`Server=...;`)
            let keyLower = sliceString(u, start, i).lowercased()
            let adoKeys: Set<String> = ["server", "data", "host", "database", "uid", "user", "password", "pwd"]
            if adoKeys.contains(keyLower) && containsChar(u, uSemi, start: i + 1, end: end) {
                return nil
            }
            return i
        }
        return nil
    }

    private static func findSchemeSep(_ u: [UInt16], start: Int, end: Int) -> Int? {
        var i = start
        while i + 2 < end {
            if u[i] == uColon && u[i + 1] == uSlash && u[i + 2] == uSlash {
                return i
            }
            let c = u[i]
            let validSchemeChar = (c >= 65 && c <= 90) || (c >= 97 && c <= 122) || (c >= 48 && c <= 57) || c == uPlus || c == uDash || c == uDot || c == uColon
            if !validSchemeChar { return nil }
            i += 1
        }
        return nil
    }

    private static func containsChar(_ u: [UInt16], _ target: UInt16, start: Int, end: Int) -> Bool {
        for i in start..<end where u[i] == target { return true }
        return false
    }

    private static func looksLikeHostSegment(_ u: [UInt16], start: Int, end: Int) -> Bool {
        guard start < end else { return false }
        var hostEnd = end
        for i in start..<end {
            let c = u[i]
            if c == uSlash || c == uQuestion || c == uHash {
                hostEnd = i
                break
            }
            if isWS(c) || c == uAt { return false }
        }
        guard hostEnd > start else { return false }
        // Check characters in host[:port](,host[:port])*
        for i in start..<hostEnd {
            let c = u[i]
            let ok = (c >= 65 && c <= 90) || (c >= 97 && c <= 122) || (c >= 48 && c <= 57)
                || c == uDot || c == uDash || c == uColon || c == uComma || c == uLBracket || c == uRBracket || c == uUnderscore
            if !ok { return false }
        }
        return true
    }

    private static func hasLaterAuthorityAfterQ(_ u: [UInt16], qPos: Int, end: Int) -> Bool {
        var i = qPos + 1
        while i < end {
            if u[i] == uAt && looksLikeHostSegment(u, start: i + 1, end: end) {
                return true
            }
            i += 1
        }
        return false
    }

    private static func findAuthorityAt(_ u: [UInt16], start: Int, end: Int) -> Int? {
        var limit = end
        var q = start
        while q < end {
            if u[q] == uQuestion && !hasLaterAuthorityAfterQ(u, qPos: q, end: end) {
                limit = q
                break
            }
            q += 1
        }

        // Pass 1: rightmost '@' whose right side is a clean host segment
        if limit > start {
            var pos = limit - 1
            while pos >= start {
                if u[pos] == uAt && looksLikeHostSegment(u, start: pos + 1, end: limit) {
                    return pos
                }
                if pos == start { break }
                pos -= 1
            }
            // Pass 2: security fallback (e.g. user:pass@host:abc/db or user:pass@:5432/db)
            pos = limit - 1
            while pos >= start {
                if u[pos] == uAt {
                    var firstSlash: Int? = nil
                    var firstColon: Int? = nil
                    for k in start..<pos {
                        if u[k] == uSlash && firstSlash == nil { firstSlash = k }
                        if u[k] == uColon && firstColon == nil { firstColon = k }
                    }
                    if firstSlash == nil || (firstColon != nil && firstColon! < firstSlash!) {
                        return pos
                    }
                }
                if pos == start { break }
                pos -= 1
            }
        }
        return nil
    }

    private static func highlightURIRest(_ u: [UInt16], start: Int, end: Int, highlightBroken: Bool, into out: inout [HighlightSpan]) {
        var authorityStart = start

        // Userinfo before '@'
        if let atPos = findAuthorityAt(u, start: start, end: end) {
            var colonPos: Int? = nil
            for i in start..<atPos {
                if u[i] == uColon { colonPos = i; break }
            }
            if let cp = colonPos {
                if cp > start {
                    out.append(HighlightSpan(range: NSRange(location: start, length: cp - start), color: .systemTeal))
                    if highlightBroken {
                        highlightBrokenChars(u, start: start, end: cp, inPassword: false, into: &out)
                    } else {
                        highlightPercentEscapes(u, start: start, end: cp, into: &out)
                    }
                }
                out.append(HighlightSpan(range: NSRange(location: cp, length: 1), color: .tertiaryLabelColor))
                let passStart = cp + 1
                if atPos > passStart {
                    if isMaskedValue(u, passStart, atPos) {
                        out.append(HighlightSpan(
                            range: NSRange(location: passStart, length: atPos - passStart),
                            color: .systemGreen,
                            background: NSColor.systemGreen.withAlphaComponent(0.14),
                            weight: .semibold
                        ))
                    } else {
                        out.append(HighlightSpan(range: NSRange(location: passStart, length: atPos - passStart), color: .systemOrange))
                        highlightPercentEscapes(u, start: passStart, end: atPos, into: &out)
                        if highlightBroken {
                            highlightBrokenChars(u, start: passStart, end: atPos, inPassword: true, into: &out)
                        }
                    }
                }
            } else if atPos > start {
                out.append(HighlightSpan(range: NSRange(location: start, length: atPos - start), color: .systemTeal))
            }
            out.append(HighlightSpan(range: NSRange(location: atPos, length: 1), color: .tertiaryLabelColor))
            authorityStart = atPos + 1
        }

        // Split host[:port] / database ? query # fragment
        var pathStart: Int? = nil
        var queryStart: Int? = nil
        var fragStart: Int? = nil

        for i in authorityStart..<end {
            let c = u[i]
            if c == uSlash && pathStart == nil && queryStart == nil && fragStart == nil {
                pathStart = i
            } else if c == uQuestion && queryStart == nil && fragStart == nil {
                queryStart = i
            } else if c == uHash && fragStart == nil {
                fragStart = i
            }
        }

        let hostEnd = pathStart ?? queryStart ?? fragStart ?? end
        highlightHostList(u, start: authorityStart, end: hostEnd, into: &out)

        if let ps = pathStart {
            let pathEnd = queryStart ?? fragStart ?? end
            out.append(HighlightSpan(range: NSRange(location: ps, length: 1), color: .tertiaryLabelColor))
            if pathEnd > ps + 1 {
                out.append(HighlightSpan(range: NSRange(location: ps + 1, length: pathEnd - (ps + 1)), color: .systemGreen))
            }
        }

        if let qs = queryStart {
            let queryEnd = fragStart ?? end
            out.append(HighlightSpan(range: NSRange(location: qs, length: 1), color: .tertiaryLabelColor))
            highlightQueryString(u, start: qs + 1, end: queryEnd, into: &out)
        }

        if let fs = fragStart, fs < end {
            out.append(HighlightSpan(range: NSRange(location: fs, length: end - fs), color: .tertiaryLabelColor))
        }
    }

    private static func highlightHostList(_ u: [UInt16], start: Int, end: Int, into out: inout [HighlightSpan]) {
        var segStart = start
        var i = start
        while i <= end {
            if i == end || u[i] == uComma {
                if i > segStart {
                    highlightSingleHostPort(u, start: segStart, end: i, into: &out)
                }
                if i < end {
                    out.append(HighlightSpan(range: NSRange(location: i, length: 1), color: .tertiaryLabelColor))
                }
                segStart = i + 1
            }
            i += 1
        }
    }

    private static func highlightSingleHostPort(_ u: [UInt16], start: Int, end: Int, into out: inout [HighlightSpan]) {
        var colonPos: Int? = nil
        if u[start] == uLBracket {
            // IPv6 [::1]:5432
            var closeBracket: Int? = nil
            for i in start..<end where u[i] == uRBracket { closeBracket = i; break }
            if let cb = closeBracket, cb + 1 < end, u[cb + 1] == uColon {
                colonPos = cb + 1
            }
        } else {
            var pos = end - 1
            while pos >= start {
                if u[pos] == uColon { colonPos = pos; break }
                if pos == start { break }
                pos -= 1
            }
        }

        if let cp = colonPos {
            if cp > start {
                out.append(HighlightSpan(range: NSRange(location: start, length: cp - start), color: .labelColor, weight: .medium))
            }
            out.append(HighlightSpan(range: NSRange(location: cp, length: 1), color: .tertiaryLabelColor))
            if end > cp + 1 {
                var allDigits = true
                for k in (cp + 1)..<end where !isDigit(u[k]) { allDigits = false; break }
                out.append(HighlightSpan(
                    range: NSRange(location: cp + 1, length: end - (cp + 1)),
                    color: allDigits ? .systemPurple : .systemRed,
                    background: allDigits ? nil : NSColor.systemRed.withAlphaComponent(0.18),
                    weight: allDigits ? .medium : .bold
                ))
            }
        } else {
            out.append(HighlightSpan(range: NSRange(location: start, length: end - start), color: .labelColor, weight: .medium))
        }
    }

    private static func highlightQueryString(_ u: [UInt16], start: Int, end: Int, into out: inout [HighlightSpan]) {
        var segStart = start
        var i = start
        while i <= end {
            if i == end || u[i] == uAmp {
                if i > segStart {
                    var eqPos: Int? = nil
                    for k in segStart..<i where u[k] == uEq { eqPos = k; break }
                    if let eq = eqPos {
                        if eq > segStart {
                            out.append(HighlightSpan(range: NSRange(location: segStart, length: eq - segStart), color: .systemIndigo))
                        }
                        out.append(HighlightSpan(range: NSRange(location: eq, length: 1), color: .tertiaryLabelColor))
                        if i > eq + 1 {
                            if isMaskedValue(u, eq + 1, i) {
                                out.append(HighlightSpan(
                                    range: NSRange(location: eq + 1, length: i - (eq + 1)),
                                    color: .systemGreen,
                                    background: NSColor.systemGreen.withAlphaComponent(0.14),
                                    weight: .semibold
                                ))
                            } else {
                                highlightPercentEscapes(u, start: eq + 1, end: i, into: &out)
                            }
                        }
                    } else {
                        out.append(HighlightSpan(range: NSRange(location: segStart, length: i - segStart), color: .systemIndigo))
                    }
                }
                if i < end {
                    out.append(HighlightSpan(range: NSRange(location: i, length: 1), color: .tertiaryLabelColor))
                }
                segStart = i + 1
            }
            i += 1
        }
    }

    private static func highlightPercentEscapes(_ u: [UInt16], start: Int, end: Int, into out: inout [HighlightSpan]) {
        var i = start
        while i + 2 < end {
            if u[i] == uPercent && isHex(u[i + 1]) && isHex(u[i + 2]) {
                out.append(HighlightSpan(range: NSRange(location: i, length: 3), color: .systemPink, weight: .medium))
                i += 3
            } else {
                i += 1
            }
        }
    }

    private static func highlightBrokenChars(_ u: [UInt16], start: Int, end: Int, inPassword: Bool, into out: inout [HighlightSpan]) {
        var i = start
        while i < end {
            let c = u[i]
            if c == uPercent {
                if i + 2 < end && isHex(u[i + 1]) && isHex(u[i + 2]) {
                    i += 3
                    continue
                }
                // Bare or invalid '%' escape
                out.append(HighlightSpan(
                    range: NSRange(location: i, length: 1),
                    color: .systemRed,
                    background: NSColor.systemRed.withAlphaComponent(0.18),
                    weight: .bold
                ))
                i += 1
                continue
            }

            let isBroken: Bool
            if inPassword {
                isBroken = (c == uAt || c == uHash || c == uQuestion || c == uSlash || c == uBackslash
                    || c == uSpace || c == uTab || c == uQuote || c == uSQuote || c == uColon)
            } else {
                isBroken = (c == uSpace || c == uTab || c == uHash || c == uQuestion || c == uSlash)
            }

            if isBroken {
                out.append(HighlightSpan(
                    range: NSRange(location: i, length: 1),
                    color: .systemRed,
                    background: NSColor.systemRed.withAlphaComponent(0.18),
                    weight: .bold
                ))
            }
            i += 1
        }
    }

    private static func highlightSemicolonURI(_ u: [UInt16], start: Int, end: Int, highlightBroken: Bool, into out: inout [HighlightSpan]) {
        var firstSemi = end
        for i in start..<end where u[i] == uSemi { firstSemi = i; break }
        highlightSingleHostPort(u, start: start, end: firstSemi, into: &out)
        if firstSemi < end {
            out.append(HighlightSpan(range: NSRange(location: firstSemi, length: 1), color: .tertiaryLabelColor))
            highlightADONet(u, start: firstSemi + 1, end: end, highlightBroken: highlightBroken, into: &out)
        }
    }

    private static func highlightADONet(_ u: [UInt16], start: Int, end: Int, highlightBroken: Bool, into out: inout [HighlightSpan]) {
        var segStart = start
        var i = start
        var inQuote: UInt16 = 0
        while i <= end {
            if i < end {
                let c = u[i]
                if inQuote != 0 {
                    if c == inQuote {
                        if i + 1 < end && u[i + 1] == inQuote { i += 2; continue }
                        inQuote = 0
                    }
                    i += 1
                    continue
                } else if c == uQuote || c == uSQuote {
                    inQuote = c
                    i += 1
                    continue
                }
            }
            if i == end || u[i] == uSemi {
                if i > segStart {
                    var eqPos: Int? = nil
                    for k in segStart..<i where u[k] == uEq { eqPos = k; break }
                    if let eq = eqPos {
                        let keyStr = sliceString(u, segStart, eq).trimmingCharacters(in: .whitespaces).lowercased()
                        let isPassKey = (keyStr == "password" || keyStr == "pwd")
                        out.append(HighlightSpan(
                            range: NSRange(location: segStart, length: eq - segStart),
                            color: isPassKey ? .systemOrange : .systemIndigo,
                            weight: isPassKey ? .semibold : .regular
                        ))
                        out.append(HighlightSpan(range: NSRange(location: eq, length: 1), color: .tertiaryLabelColor))
                        let valStart = eq + 1
                        if i > valStart {
                            if isMaskedValue(u, valStart, i) {
                                out.append(HighlightSpan(
                                    range: NSRange(location: valStart, length: i - valStart),
                                    color: .systemGreen,
                                    background: NSColor.systemGreen.withAlphaComponent(0.14),
                                    weight: .semibold
                                ))
                            } else if isPassKey {
                                out.append(HighlightSpan(range: NSRange(location: valStart, length: i - valStart), color: .systemOrange))
                                if highlightBroken {
                                    for k in valStart..<i {
                                        if u[k] == uQuote || u[k] == uSQuote {
                                            out.append(HighlightSpan(
                                                range: NSRange(location: k, length: 1),
                                                color: .systemRed,
                                                background: NSColor.systemRed.withAlphaComponent(0.18),
                                                weight: .bold
                                            ))
                                        }
                                    }
                                }
                            } else {
                                let valLower = sliceString(u, valStart, i).trimmingCharacters(in: .whitespaces).lowercased()
                                if valLower == "true" || valLower == "false" {
                                    out.append(HighlightSpan(range: NSRange(location: valStart, length: i - valStart), color: .systemPurple, weight: .semibold))
                                } else if keyStr == "database" || keyStr == "initial catalog" {
                                    out.append(HighlightSpan(range: NSRange(location: valStart, length: i - valStart), color: .systemGreen))
                                } else if keyStr == "user id" || keyStr == "user" || keyStr == "uid" {
                                    out.append(HighlightSpan(range: NSRange(location: valStart, length: i - valStart), color: .systemTeal))
                                } else if keyStr == "server" || keyStr == "data source" {
                                    out.append(HighlightSpan(range: NSRange(location: valStart, length: i - valStart), color: .labelColor, weight: .medium))
                                }
                            }
                        }
                    }
                }
                if i < end {
                    out.append(HighlightSpan(range: NSRange(location: i, length: 1), color: .tertiaryLabelColor))
                }
                segStart = i + 1
            }
            i += 1
        }
    }

    // MARK: - 3. JSON Lexer

    private static func highlightJSON(_ u: [UInt16]) -> [HighlightSpan] {
        var out: [HighlightSpan] = []
        let n = u.count
        var i = 0

        while i < n {
            let c = u[i]
            if isWS(c) { i += 1; continue }

            // String literal (key vs value)
            if c == uQuote {
                let strStart = i
                i += 1
                var escaped = false
                while i < n {
                    let ch = u[i]
                    if escaped {
                        escaped = false
                    } else if ch == uBackslash {
                        escaped = true
                    } else if ch == uQuote {
                        i += 1
                        break
                    }
                    i += 1
                }
                let strEnd = i

                // Look ahead past whitespace for ':' to classify object key
                var look = strEnd
                while look < n && isWS(u[look]) { look += 1 }
                let isKey = (look < n && u[look] == uColon)

                if isKey {
                    out.append(HighlightSpan(range: NSRange(location: strStart, length: strEnd - strStart), color: .systemBlue, weight: .medium))
                } else if strEnd - strStart == 12 && matchesASCII(u, at: strStart + 1, uRedactedTag) {
                    out.append(HighlightSpan(
                        range: NSRange(location: strStart, length: strEnd - strStart),
                        color: .systemOrange,
                        background: NSColor.systemOrange.withAlphaComponent(0.14),
                        weight: .medium
                    ))
                } else {
                    out.append(HighlightSpan(range: NSRange(location: strStart, length: strEnd - strStart), color: .systemGreen))
                }
                continue
            }

            // Punctuation
            if c == uLBrace || c == uRBrace || c == uLBracket || c == uRBracket || c == uColon || c == uComma {
                out.append(HighlightSpan(range: NSRange(location: i, length: 1), color: .secondaryLabelColor))
                i += 1
                continue
            }

            // Numbers
            if c == uDash || isDigit(c) {
                let numStart = i
                if c == uDash { i += 1 }
                while i < n && isDigit(u[i]) { i += 1 }
                if i < n && u[i] == uDot {
                    i += 1
                    while i < n && isDigit(u[i]) { i += 1 }
                }
                if i < n && (u[i] == 101 || u[i] == 69) { // e / E
                    i += 1
                    if i < n && (u[i] == uPlus || u[i] == uDash) { i += 1 }
                    while i < n && isDigit(u[i]) { i += 1 }
                }
                if i > numStart {
                    out.append(HighlightSpan(range: NSRange(location: numStart, length: i - numStart), color: .systemOrange))
                    continue
                }
            }

            // true / false / null
            if matchesASCII(u, at: i, uTrueWord) && (i + 4 >= n || !isIdentChar(u[i + 4])) {
                out.append(HighlightSpan(range: NSRange(location: i, length: 4), color: .systemPurple, weight: .semibold))
                i += 4
                continue
            }
            if matchesASCII(u, at: i, uFalseWord) && (i + 5 >= n || !isIdentChar(u[i + 5])) {
                out.append(HighlightSpan(range: NSRange(location: i, length: 5), color: .systemPurple, weight: .semibold))
                i += 5
                continue
            }
            if matchesASCII(u, at: i, uNullWord) && (i + 4 >= n || !isIdentChar(u[i + 4])) {
                out.append(HighlightSpan(range: NSRange(location: i, length: 4), color: .systemPurple, weight: .semibold))
                i += 4
                continue
            }

            i += 1
        }
        return out
    }

    // MARK: - 4. YAML Lexer (Kubernetes Secret)

    private static func highlightYAML(_ u: [UInt16]) -> [HighlightSpan] {
        var out: [HighlightSpan] = []
        let n = u.count
        var lineStart = 0

        while lineStart < n {
            var lineEnd = lineStart
            while lineEnd < n && u[lineEnd] != uLF { lineEnd += 1 }
            let contentEnd = (lineEnd > lineStart && u[lineEnd - 1] == uCR) ? lineEnd - 1 : lineEnd

            var indent = lineStart
            while indent < contentEnd && (u[indent] == uSpace || u[indent] == uTab) { indent += 1 }

            if indent < contentEnd {
                // Full-line comment
                if u[indent] == uHash {
                    out.append(HighlightSpan(range: NSRange(location: indent, length: contentEnd - indent), color: .tertiaryLabelColor))
                } else if matchesASCII(u, at: indent, uYamlDocSep) || matchesASCII(u, at: indent, uYamlDocEnd) {
                    out.append(HighlightSpan(range: NSRange(location: indent, length: contentEnd - indent), color: .tertiaryLabelColor, weight: .semibold))
                } else {
                    // Find trailing unquoted comment
                    var effectiveEnd = contentEnd
                    var inQ: UInt16 = 0
                    for k in indent..<contentEnd {
                        let ch = u[k]
                        if inQ == 0 {
                            if ch == uQuote || ch == uSQuote { inQ = ch }
                            else if ch == uHash && (k == indent || u[k - 1] == uSpace || u[k - 1] == uTab) {
                                effectiveEnd = k
                                out.append(HighlightSpan(range: NSRange(location: k, length: contentEnd - k), color: .tertiaryLabelColor))
                                break
                            }
                        } else if ch == inQ {
                            inQ = 0
                        }
                    }

                    // Find YAML key: value colon
                    var colonPos: Int? = nil
                    for k in indent..<effectiveEnd {
                        if u[k] == uColon && (k + 1 == effectiveEnd || u[k + 1] == uSpace || u[k + 1] == uTab) {
                            colonPos = k
                            break
                        }
                    }

                    if let cp = colonPos {
                        let keyName = sliceString(u, indent, cp).trimmingCharacters(in: .whitespaces)
                        let isTopLevel = (indent == lineStart)
                        let isSecretSection = (keyName == "data" || keyName == "stringData")

                        let keyColor: NSColor
                        let keyWeight: NSFont.Weight
                        if isSecretSection {
                            keyColor = .systemPurple
                            keyWeight = .semibold
                        } else if isTopLevel {
                            keyColor = .systemBlue
                            keyWeight = .semibold
                        } else {
                            keyColor = .systemTeal
                            keyWeight = .medium
                        }

                        out.append(HighlightSpan(range: NSRange(location: indent, length: cp - indent), color: keyColor, weight: keyWeight))
                        out.append(HighlightSpan(range: NSRange(location: cp, length: 1), color: .secondaryLabelColor))

                        var valStart = cp + 1
                        while valStart < effectiveEnd && (u[valStart] == uSpace || u[valStart] == uTab) { valStart += 1 }
                        var valEnd = effectiveEnd
                        while valEnd > valStart && (u[valEnd - 1] == uSpace || u[valEnd - 1] == uTab) { valEnd -= 1 }

                        if valStart < valEnd {
                            let valStr = sliceString(u, valStart, valEnd)
                            if isMaskedValue(u, valStart, valEnd) {
                                out.append(HighlightSpan(range: NSRange(location: valStart, length: valEnd - valStart), color: .tertiaryLabelColor))
                            } else if valStr == "|" || valStr == "|-" || valStr == "|+" || valStr == ">" || valStr == ">-" || valStr == ">+" {
                                out.append(HighlightSpan(range: NSRange(location: valStart, length: valEnd - valStart), color: .systemPurple, weight: .semibold))
                            } else if keyName == "kind" && (valStr == "Secret" || valStr == "ConfigMap") {
                                out.append(HighlightSpan(range: NSRange(location: valStart, length: valEnd - valStart), color: .systemOrange, weight: .semibold))
                            } else if (u[valStart] == uQuote || u[valStart] == uSQuote) {
                                out.append(HighlightSpan(range: NSRange(location: valStart, length: valEnd - valStart), color: .systemGreen))
                            } else if valStr == "true" || valStr == "false" || valStr == "null" {
                                out.append(HighlightSpan(range: NSRange(location: valStart, length: valEnd - valStart), color: .systemPurple, weight: .semibold))
                            }
                        }
                    } else if isMaskedValue(u, indent, effectiveEnd) {
                        out.append(HighlightSpan(range: NSRange(location: indent, length: effectiveEnd - indent), color: .tertiaryLabelColor))
                    }
                }
            }

            lineStart = lineEnd + 1
        }
        return out
    }

    // MARK: - 5. .env Lexer

    private static let publicEnvPrefixes: [String] = [
        "NEXT_PUBLIC_", "VITE_", "REACT_APP_", "EXPO_PUBLIC_", "NUXT_PUBLIC_", "PUBLIC_", "GATSBY_", "VUE_APP_",
    ]

    private static func highlightDotEnv(_ u: [UInt16]) -> [HighlightSpan] {
        var out: [HighlightSpan] = []
        let n = u.count
        var lineStart = 0

        while lineStart < n {
            var lineEnd = lineStart
            while lineEnd < n && u[lineEnd] != uLF { lineEnd += 1 }
            let contentEnd = (lineEnd > lineStart && u[lineEnd - 1] == uCR) ? lineEnd - 1 : lineEnd

            var pos = lineStart
            while pos < contentEnd && (u[pos] == uSpace || u[pos] == uTab) { pos += 1 }

            if pos < contentEnd {
                if u[pos] == uHash {
                    out.append(HighlightSpan(range: NSRange(location: pos, length: contentEnd - pos), color: .tertiaryLabelColor))
                } else {
                    if matchesASCII(u, at: pos, uExportSpace) {
                        out.append(HighlightSpan(range: NSRange(location: pos, length: 6), color: .systemPurple, weight: .semibold))
                        pos += 7
                        while pos < contentEnd && (u[pos] == uSpace || u[pos] == uTab) { pos += 1 }
                    }

                    var eqPos: Int? = nil
                    for k in pos..<contentEnd where u[k] == uEq { eqPos = k; break }

                    if let eq = eqPos, eq > pos {
                        let keyStr = sliceString(u, pos, eq).trimmingCharacters(in: .whitespaces)
                        let isPublic = publicEnvPrefixes.contains { keyStr.hasPrefix($0) }
                        out.append(HighlightSpan(
                            range: NSRange(location: pos, length: eq - pos),
                            color: isPublic ? .systemIndigo : .systemBlue,
                            weight: .medium
                        ))
                        out.append(HighlightSpan(range: NSRange(location: eq, length: 1), color: .secondaryLabelColor))

                        let valStart = eq + 1
                        if valStart < contentEnd {
                            if isMaskedValue(u, valStart, contentEnd) {
                                out.append(HighlightSpan(range: NSRange(location: valStart, length: contentEnd - valStart), color: .tertiaryLabelColor))
                            } else if u[valStart] == uQuote || u[valStart] == uSQuote {
                                out.append(HighlightSpan(range: NSRange(location: valStart, length: contentEnd - valStart), color: .systemGreen))
                                highlightPlaceholdersAndEscapes(u, start: valStart, end: contentEnd, into: &out)
                            } else {
                                highlightPlaceholdersAndEscapes(u, start: valStart, end: contentEnd, into: &out)
                            }
                        }
                    } else if isMaskedValue(u, pos, contentEnd) {
                        out.append(HighlightSpan(range: NSRange(location: pos, length: contentEnd - pos), color: .tertiaryLabelColor))
                    }
                }
            }

            lineStart = lineEnd + 1
        }
        return out
    }

    private static func highlightPlaceholdersAndEscapes(_ u: [UInt16], start: Int, end: Int, into out: inout [HighlightSpan]) {
        var i = start
        while i < end {
            if let phEnd = scanPlaceholderToken(u, at: i), phEnd <= end {
                out.append(HighlightSpan(
                    range: NSRange(location: i, length: phEnd - i),
                    color: .systemGreen,
                    background: NSColor.systemGreen.withAlphaComponent(0.14),
                    weight: .semibold
                ))
                i = phEnd
                continue
            }
            if u[i] == uBackslash && i + 1 < end {
                out.append(HighlightSpan(range: NSRange(location: i, length: 2), color: .systemPink, weight: .medium))
                i += 2
                continue
            }
            if u[i] == uDollar && i + 1 < end && u[i + 1] == uDollar {
                out.append(HighlightSpan(range: NSRange(location: i, length: 2), color: .systemPink, weight: .medium))
                i += 2
                continue
            }
            i += 1
        }
    }

    // MARK: - 6. JWT / Auth Header Lexer

    private static func highlightAuthHeader(_ u: [UInt16]) -> [HighlightSpan] {
        var out: [HighlightSpan] = []
        let n = u.count
        var pos = 0
        while pos < n && isWS(u[pos]) { pos += 1 }
        guard pos < n else { return out }

        // Optional `Authorization:` header label
        if matchesASCIICaseInsensitive(u, at: pos, lower: uAuthHeader) {
            out.append(HighlightSpan(range: NSRange(location: pos, length: 13), color: .systemBlue, weight: .medium))
            out.append(HighlightSpan(range: NSRange(location: pos + 13, length: 1), color: .secondaryLabelColor))
            pos += 14
            while pos < n && isWS(u[pos]) { pos += 1 }
        }

        // `Bearer` or `Basic`
        if matchesASCIICaseInsensitive(u, at: pos, lower: uBearerSpace) {
            out.append(HighlightSpan(range: NSRange(location: pos, length: 6), color: .systemPurple, weight: .semibold))
            pos += 7
            while pos < n && isWS(u[pos]) { pos += 1 }
        } else if matchesASCIICaseInsensitive(u, at: pos, lower: uBasicSpace) {
            out.append(HighlightSpan(range: NSRange(location: pos, length: 5), color: .systemPurple, weight: .semibold))
            pos += 6
            while pos < n && isWS(u[pos]) { pos += 1 }
            var tokEnd = n
            while tokEnd > pos && isWS(u[tokEnd - 1]) { tokEnd -= 1 }
            if tokEnd > pos {
                out.append(HighlightSpan(range: NSRange(location: pos, length: tokEnd - pos), color: .systemOrange))
            }
            return out
        }

        // 3-segment JWT: header.payload.signature
        var tokEnd = n
        while tokEnd > pos && isWS(u[tokEnd - 1]) { tokEnd -= 1 }
        var dots: [Int] = []
        for i in pos..<tokEnd where u[i] == uDot { dots.append(i) }
        if dots.count == 2 {
            let d1 = dots[0], d2 = dots[1]
            if d1 > pos {
                out.append(HighlightSpan(range: NSRange(location: pos, length: d1 - pos), color: .systemBlue))
            }
            out.append(HighlightSpan(range: NSRange(location: d1, length: 1), color: .tertiaryLabelColor, weight: .bold))
            if d2 > d1 + 1 {
                out.append(HighlightSpan(range: NSRange(location: d1 + 1, length: d2 - (d1 + 1)), color: .systemTeal))
            }
            out.append(HighlightSpan(range: NSRange(location: d2, length: 1), color: .tertiaryLabelColor, weight: .bold))
            if tokEnd > d2 + 1 {
                out.append(HighlightSpan(range: NSRange(location: d2 + 1, length: tokEnd - (d2 + 1)), color: .systemOrange))
            }
        }
        return out
    }

    // MARK: - 7. CLI, Prisma & Escape Output Lexers

    private static func highlightCLI(_ u: [UInt16]) -> [HighlightSpan] {
        var out: [HighlightSpan] = []
        let n = u.count
        var i = 0
        var seenCommand = false

        while i < n {
            if isWS(u[i]) { i += 1; continue }

            // Quoted argument
            if u[i] == uSQuote || u[i] == uQuote {
                let q = u[i]
                let start = i
                i += 1
                while i < n && u[i] != q {
                    if q == uQuote && u[i] == uBackslash && i + 1 < n { i += 2 } else { i += 1 }
                }
                if i < n { i += 1 }
                out.append(HighlightSpan(range: NSRange(location: start, length: i - start), color: .systemGreen))
                highlightPlaceholdersAndEscapes(u, start: start, end: i, into: &out)
                continue
            }

            let tokStart = i
            while i < n && !isWS(u[i]) && u[i] != uSQuote && u[i] != uQuote { i += 1 }
            let tokEnd = i

            if !seenCommand {
                var eqPos: Int? = nil
                for k in tokStart..<tokEnd where u[k] == uEq { eqPos = k; break }
                if let eq = eqPos {
                    out.append(HighlightSpan(range: NSRange(location: tokStart, length: eq - tokStart), color: .systemIndigo, weight: .medium))
                    out.append(HighlightSpan(range: NSRange(location: eq, length: 1), color: .tertiaryLabelColor))
                    if tokEnd > eq + 1 {
                        highlightPlaceholdersAndEscapes(u, start: eq + 1, end: tokEnd, into: &out)
                    }
                } else {
                    out.append(HighlightSpan(range: NSRange(location: tokStart, length: tokEnd - tokStart), color: .systemBlue, weight: .semibold))
                    seenCommand = true
                }
            } else if u[tokStart] == uDash {
                out.append(HighlightSpan(range: NSRange(location: tokStart, length: tokEnd - tokStart), color: .systemPurple, weight: .medium))
            } else {
                highlightPlaceholdersAndEscapes(u, start: tokStart, end: tokEnd, into: &out)
            }
        }
        return out
    }

    private static func highlightPrisma(_ u: [UInt16]) -> [HighlightSpan] {
        var out: [HighlightSpan] = []
        let n = u.count
        var i = 0
        let keywords: Set<String> = ["datasource", "provider", "url"]

        while i < n {
            let c = u[i]
            if c == uQuote {
                let start = i
                i += 1
                while i < n && u[i] != uQuote {
                    if u[i] == uBackslash && i + 1 < n { i += 2 } else { i += 1 }
                }
                if i < n { i += 1 }
                out.append(HighlightSpan(range: NSRange(location: start, length: i - start), color: .systemGreen))
                highlightPlaceholdersAndEscapes(u, start: start, end: i, into: &out)
                continue
            }
            if c == uLBrace || c == uRBrace || c == uEq {
                out.append(HighlightSpan(range: NSRange(location: i, length: 1), color: .secondaryLabelColor))
                i += 1
                continue
            }
            if isIdentChar(c) {
                let start = i
                while i < n && isIdentChar(u[i]) { i += 1 }
                let word = sliceString(u, start, i)
                if keywords.contains(word) {
                    out.append(HighlightSpan(range: NSRange(location: start, length: i - start), color: .systemPurple, weight: .semibold))
                } else if word == "env" || word == "db" {
                    out.append(HighlightSpan(range: NSRange(location: start, length: i - start), color: .systemBlue, weight: .medium))
                }
                continue
            }
            i += 1
        }
        return out
    }

    private static func highlightEscapeOutput(_ u: [UInt16]) -> [HighlightSpan] {
        var out: [HighlightSpan] = []
        let n = u.count
        var i = 0
        while i < n {
            if u[i] == uBackslash && i + 1 < n {
                out.append(HighlightSpan(range: NSRange(location: i, length: 2), color: .systemPink, weight: .medium))
                i += 2
                continue
            }
            if u[i] == uDollar && i + 1 < n && u[i + 1] == uDollar {
                out.append(HighlightSpan(range: NSRange(location: i, length: 2), color: .systemPink, weight: .medium))
                i += 2
                continue
            }
            if u[i] == uPercent && i + 2 < n && isHex(u[i + 1]) && isHex(u[i + 2]) {
                out.append(HighlightSpan(range: NSRange(location: i, length: 3), color: .systemPink, weight: .medium))
                i += 3
                continue
            }
            if (i == 0 || i == n - 1) && (u[i] == uQuote || u[i] == uSQuote) {
                out.append(HighlightSpan(range: NSRange(location: i, length: 1), color: .tertiaryLabelColor))
            }
            i += 1
        }
        return out
    }
}
