//
//  ScriptUtil.swift
//  SuperFlowKeyboard
//
//  Helpers for reasoning about which script text is written in, so we can:
//   • decide whether text still needs converting (any non-target letters), and
//   • reject engine output that came back in the wrong/partial alphabet.
//

import Foundation

enum ScriptUtil {

    /// Unicode block(s) for each supported output language's script.
    private static let ranges: [String: [ClosedRange<UInt32>]] = [
        "gu": [0x0A80...0x0AFF],                 // Gujarati
        "hi": [0x0900...0x097F],                 // Devanagari
        "mr": [0x0900...0x097F],                 // Devanagari
        "bn": [0x0980...0x09FF],                 // Bengali
        "ta": [0x0B80...0x0BFF],                 // Tamil
        "te": [0x0C00...0x0C7F],                 // Telugu
        "kn": [0x0C80...0x0CFF],                 // Kannada
        "ml": [0x0D00...0x0D7F],                 // Malayalam
        "pa": [0x0A00...0x0A7F],                 // Gurmukhi
        "ar": [0x0600...0x06FF],                 // Arabic
        "ru": [0x0400...0x04FF],                 // Cyrillic
        "el": [0x0370...0x03FF, 0x1F00...0x1FFF],// Greek + Greek Extended
        "ja": [0x30A0...0x30FF],                 // Katakana
        "ko": [0xAC00...0xD7A3, 0x1100...0x11FF],// Hangul syllables + Jamo
        "he": [0x0590...0x05FF],                 // Hebrew
        "th": [0x0E00...0x0E7F],                 // Thai
    ]

    private static func inTarget(_ value: UInt32, _ rs: [ClosedRange<UInt32>]) -> Bool {
        rs.contains { $0.contains(value) }
    }

    /// True if `text` has any alphabetic character that is NOT in the target
    /// script (Latin, IPA, or e.g. Devanagari when the target is Gujarati) —
    /// i.e. there's still something to transliterate.
    static func needsConversion(_ text: String, scriptFor code: String) -> Bool {
        guard let rs = ranges[code] else { return false }
        for scalar in text.unicodeScalars where scalar.properties.isAlphabetic {
            if !inTarget(scalar.value, rs) { return true }
        }
        return false
    }

    /// The trailing run of `text` that hasn't been converted yet: everything
    /// after the LAST character already in the target script. For a buffer like
    /// "હેલ્લો\nkem chho" this returns "\nkem chho", so we convert only the new
    /// line and leave earlier, already-converted text untouched.
    static func pendingTail(_ text: String, scriptFor code: String) -> String {
        guard let rs = ranges[code] else { return text }
        var cut = text.startIndex                 // start of the un-converted tail
        var i = text.startIndex
        while i < text.endIndex {
            let isTarget = text[i].unicodeScalars.contains { inTarget($0.value, rs) }
            i = text.index(after: i)
            if isTarget { cut = i }               // tail begins just after this char
        }
        return String(text[cut...])
    }

    /// True only if every alphabetic character is in the target script and there
    /// is at least one such character. Used to reject half/garbled engine output.
    static func isClean(_ text: String, scriptFor code: String) -> Bool {
        guard let rs = ranges[code] else { return true }
        var hasTarget = false
        for scalar in text.unicodeScalars where scalar.properties.isAlphabetic {
            if inTarget(scalar.value, rs) { hasTarget = true }
            else { return false }
        }
        return hasTarget
    }
}
