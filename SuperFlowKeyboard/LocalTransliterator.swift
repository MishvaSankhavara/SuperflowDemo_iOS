//
//  LocalTransliterator.swift
//  SuperFlowKeyboard
//
//  Fully on-device transliteration using iOS's built-in ICU script transforms
//  (e.g. "Latin-Gujarati"). Free forever, offline, instant, no API key. The
//  spelling is mechanical (letter-by-letter), so it's the guaranteed fallback
//  under the smarter Apple on-device AI engine.
//

import Foundation

enum LocalTransliterator {

    /// Maps our language id to the ICU script name used in "Latin-<Script>".
    private static let scriptName: [String: String] = [
        "gu": "Gujarati",
        "hi": "Devanagari",
        "mr": "Devanagari",
        "bn": "Bengali",
        "ta": "Tamil",
        "te": "Telugu",
        "kn": "Kannada",
        "ml": "Malayalam",
        "pa": "Gurmukhi",
        "ar": "Arabic",
        "ru": "Cyrillic",
        "el": "Greek",
        "ja": "Katakana",
        "ko": "Hangul",
        "he": "Hebrew",
        "th": "Thai",
    ]

    static func transliterate(_ text: String, to code: String) -> String {
        guard let script = scriptName[code] else { return text }
        // "Any-<Script>" converts from ANY source script (Latin, Devanagari,
        // mixed, …) into the target, so Hindi→Gujarati and mixed input work too.
        let transform = StringTransform(rawValue: "Any-\(script)")
        return text.applyingTransform(transform, reverse: false) ?? text
    }
}
