import Foundation

enum TextCleaner {
    /// Deterministic Cycle 2 transcript cleanup:
    /// - Protects URLs and inline backtick code spans
    /// - Applies spoken single-token self-repairs ("scratch that", "no wait", "actually wait", "sorry i meant")
    /// - Normalizes spoken CLI double-dash flags ("dash dash dry-run" -> "--dry-run")
    /// - Strips English and multilingual hesitation fillers (um, uh, erm, hm, euh, ähm, ehm)
    /// - Collapses accidental word stutters while preserving "had had" and "that that"
    /// - Capitalizes standalone lowercase pronoun "i" / contractions and sentence starts
    static func clean(_ raw: String) -> String {
        var text = raw.replacingOccurrences(of: "\r\n", with: "\n")

        // Stash inline code spans and URLs before normalization.
        var protectedTokens: [String] = []
        text = stashMatches(in: text, pattern: #"`[^`]+`|https?://[^\s)]+"#, tokens: &protectedTokens)

        // Spoken single-token self-corrections.
        text = text.replacingOccurrences(
            of: #"(?i)(^|\s)([A-Za-z0-9$€£%#@_.':/-]+),?\s+\b(?:scratch that|actually wait|sorry i meant)\b,?\s+"#,
            with: "$1",
            options: .regularExpression
        )
        text = text.replacingOccurrences(
            of: #"(?i)(^|\s)([A-Za-z0-9$€£%#@_.':/-]+),\s*\bno wait\b,?\s+"#,
            with: "$1",
            options: .regularExpression
        )

        // Spoken CLI flags outside protected backtick spans.
        text = normalizeSpokenFlags(text)

        // Multilingual + English hesitation fillers (case-insensitive, careful with Unicode "ähm").
        text = text.replacingOccurrences(
            of: #"(?i)(?:(?<=^)|(?<=[\s,;("']))(?:um+|uh+|erm+|ah+|hm+|mm+-?hm+|euh+|[äÄ]hm+|ehm+)(?=$|[\s,;:.!?)"'])(?:[,.])?\s*"#,
            with: "",
            options: .regularExpression
        )

        // Accidental consecutive word repeats while preserving "had had" and "that that".
        text = collapseStutters(text)

        // Standalone lowercase pronoun "i" and common contractions.
        text = text.replacingOccurrences(
            of: #"(?<![.\w-])i(?=(?:'(?:m|ll|ve|d)\b|\s|$|[,!?;.]))(?!\.(?:e|g)\b)"#,
            with: "I",
            options: .regularExpression
        )

        // Collapse spaces and tidy punctuation spacing.
        text = text.replacingOccurrences(of: #"\s{2,}"#, with: " ", options: .regularExpression)
        text = text.replacingOccurrences(of: #"\s+([,.!?;:])"#, with: "$1", options: .regularExpression)
        text = text.replacingOccurrences(of: #",\s*,+"#, with: ",", options: .regularExpression)
        text = text.trimmingCharacters(in: .whitespacesAndNewlines)

        // Restore stashed code spans and URLs.
        for (idx, token) in protectedTokens.enumerated() {
            text = text.replacingOccurrences(of: "\u{E000}TOK_\(idx)\u{E001}", with: token)
        }

        // Re-capitalize first letter.
        if let first = text.first, first.isLowercase {
            text = first.uppercased() + text.dropFirst()
        }
        return text
    }

    private static func stashMatches(in input: String, pattern: String, tokens: inout [String]) -> String {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
            return input
        }
        let ns = input as NSString
        let matches = regex.matches(in: input, range: NSRange(location: 0, length: ns.length))
        guard !matches.isEmpty else { return input }
        var out = input
        for match in matches.reversed() {
            let value = ns.substring(with: match.range)
            let tokenIdx = tokens.count
            tokens.append(value)
            guard let swiftRange = Range(match.range, in: out) else { continue }
            out.replaceSubrange(swiftRange, with: "\u{E000}TOK_\(tokenIdx)\u{E001}")
        }
        return out
    }

    private static func normalizeSpokenFlags(_ input: String) -> String {
        guard let regex = try? NSRegularExpression(
            pattern: #"(?i)(^|\s)\bdash dash ([A-Za-z0-9]+(?:-[A-Za-z0-9]+)*)\b"#
        ) else {
            return input
        }
        let ns = input as NSString
        let matches = regex.matches(in: input, range: NSRange(location: 0, length: ns.length))
        guard !matches.isEmpty else { return input }
        var out = input
        for match in matches.reversed() {
            let lead = ns.substring(with: match.range(at: 1))
            let flag = ns.substring(with: match.range(at: 2)).lowercased()
            guard let swiftRange = Range(match.range, in: out) else { continue }
            out.replaceSubrange(swiftRange, with: "\(lead)--\(flag)")
        }
        return out
    }

    private static func collapseStutters(_ input: String) -> String {
        guard let regex = try? NSRegularExpression(pattern: #"(?i)\b([A-Za-z]+)(?:\s+\1\b)+"#) else {
            return input
        }
        let ns = input as NSString
        let matches = regex.matches(in: input, range: NSRange(location: 0, length: ns.length))
        guard !matches.isEmpty else { return input }
        var out = input
        for match in matches.reversed() {
            let word = ns.substring(with: match.range(at: 1))
            let lower = word.lowercased()
            let replacement = (lower == "had" || lower == "that") ? "\(word) \(word)" : word
            guard let swiftRange = Range(match.range, in: out) else { continue }
            out.replaceSubrange(swiftRange, with: replacement)
        }
        return out
    }
}
