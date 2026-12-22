//
//  AppleAITransliterator.swift
//  SuperFlowKeyboard
//
//  On-device transliteration using Apple Intelligence's Foundation Models
//  (iOS 26+). Free, offline, no API key, and pronunciation-aware (closer to
//  Gemini than the mechanical ICU transform). Requires a device with Apple
//  Intelligence enabled; otherwise `isAvailable` is false and we fall back.
//

import Foundation

#if canImport(FoundationModels)
import FoundationModels
#endif

enum AppleAITransliterator {

    /// True only when the on-device model is ready to use on this device.
    static var isAvailable: Bool {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            switch SystemLanguageModel.default.availability {
            case .available: return true
            default: return false
            }
        }
        #endif
        return false
    }

    struct Unavailable: Error {}

    static func transliterate(_ text: String, from sourceCode: String, to targetCode: String) async throws -> String {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            let targetName = LanguageCatalog.language(for: targetCode).displayName

            let session = LanguageModelSession(instructions: """
            You rewrite text into a target Indian script, spelling words by how they SOUND. \
            You output ONLY characters of that target script, plus the original spaces and \
            punctuation. You NEVER use the Latin alphabet, IPA, or phonetic symbols, and you \
            NEVER translate the meaning. Reply with the rewritten text only — no quotes, labels, \
            or explanation.
            """)

            let prompt = """
            Rewrite the following text (it may be in any language) using the \(targetName) script, \
            spelling each word the way it sounds. This is transliteration, NOT translation — keep the \
            same words and meaning, just written in \(targetName) letters.

            Output ONLY \(targetName) script characters plus the original spaces and punctuation. \
            Do NOT use Latin letters or IPA phonetic symbols.
            For example, English "Hey, how are you?" written in the Gujarati script is "હે, હાઉ આર યુ?".

            Text: \(text)
            """

            let response = try await session.respond(to: prompt)
            let result = response.content.trimmingCharacters(in: CharacterSet(charactersIn: " \n\r\t\"'"))

            // Guard: accept only if EVERY letter is in the target script. This
            // rejects IPA, leftover Latin words, or half-converted output, so the
            // dispatcher falls back to the clean ICU "Any-<Script>" transform.
            guard ScriptUtil.isClean(result, scriptFor: targetCode) else {
                throw Unavailable()
            }
            return result
        }
        #endif
        throw Unavailable()
    }
}
