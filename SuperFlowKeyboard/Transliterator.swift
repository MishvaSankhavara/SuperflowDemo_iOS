//
//  Transliterator.swift
//  SuperFlowKeyboard
//
//  Phonetic transliteration dispatcher. Prefers on-device engines (Apple AI,
//  then iOS's built-in ICU transform) so it works offline and for free, and
//  only uses Gemini if an API key is explicitly set. Converts by sound, e.g.
//  "hey how are you" -> Gujarati script (not by meaning).
//

import Foundation

enum Transliterator {

    /// Transliterates `text` into `scriptCode` using the chosen `engine`, and
    /// always falls back to the offline ICU transform when that engine is
    /// unavailable or returns nothing:
    ///   • .apple  — Apple on-device AI (smart, offline, free) when supported.
    ///   • .gemini — Google Gemini, only if an API key has been set.
    ///   • ICU built-in transform (offline) — always-available fallback.
    static func transliterate(_ text: String, from sourceCode: String, to scriptCode: String,
                              engine: KeyboardModel.Engine) async -> (text: String, used: String) {
        switch engine {
        case .apple:
            if AppleAITransliterator.isAvailable,
               let result = try? await AppleAITransliterator.transliterate(text, from: sourceCode, to: scriptCode),
               !result.isEmpty {
                NSLog("[SuperFlow] engine used: Apple on-device AI")
                return (result, "Apple")
            }
            NSLog("[SuperFlow] Apple on-device AI unavailable/empty → ICU fallback")
        case .gemini:
            if GeminiTransliterator.isConfigured,
               let result = try? await GeminiTransliterator.transliterate(text, from: sourceCode, to: scriptCode),
               !result.isEmpty {
                NSLog("[SuperFlow] engine used: Gemini")
                return (result, "Gemini")
            }
            NSLog("[SuperFlow] Gemini not configured/failed → ICU fallback")
        }
        // Chosen engine unavailable or empty → mechanical ICU transliteration.
        NSLog("[SuperFlow] engine used: ICU (offline fallback)")
        return (LocalTransliterator.transliterate(text, to: scriptCode), "ICU")
    }
}
