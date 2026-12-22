//
//  Transliterator.swift
//  SuperFlowKeyboard
//
//  Phonetic transliteration of roman/English text into an Indic script using
//  Google Input Tools. This is FREE and needs NO API key. It converts by sound,
//  e.g. "hey how are you" -> "હે હાઉ આર યુ" (not by meaning).
//
//  The keyboard calls this directly (requires "Allow Full Access" for network).
//

import Foundation

enum Transliterator {

    /// Transliterates `text` from `sourceCode` into `scriptCode`. Uses Gemini
    /// when an API key is set (best quality, and handles any source language),
    /// otherwise the free Google Input Tools (roman input only). Falls back to
    /// Input Tools if Gemini errors.
    static func transliterate(_ text: String, from sourceCode: String, to scriptCode: String) async -> String {
        if GeminiTransliterator.isConfigured {
            if let result = try? await GeminiTransliterator.transliterate(text, from: sourceCode, to: scriptCode),
               !result.isEmpty {
                return result
            }
        }
        return await inputTools(text, to: scriptCode)
    }

    /// Free, keyless transliteration via Google Input Tools (word by word).
    private static func inputTools(_ text: String, to scriptCode: String) async -> String {
        var output = ""
        var word = ""

        func flush() async {
            if !word.isEmpty {
                output += (try? await convertWord(word, to: scriptCode)) ?? word
                word = ""
            }
        }

        for ch in text {
            if ch.isASCII && ch.isLetter {
                word.append(ch)
            } else {
                await flush()
                output.append(ch)
            }
        }
        await flush()
        return output
    }

    private static func convertWord(_ word: String, to scriptCode: String) async throws -> String {
        var components = URLComponents(string: "https://inputtools.google.com/request")!
        components.queryItems = [
            .init(name: "text", value: word),
            .init(name: "itc", value: "\(scriptCode)-t-i0-und"),
            .init(name: "num", value: "1"),
            .init(name: "cp", value: "0"),
            .init(name: "cs", value: "1"),
            .init(name: "ie", value: "utf-8"),
            .init(name: "oe", value: "utf-8"),
        ]
        var request = URLRequest(url: components.url!)
        request.timeoutInterval = 10

        let (data, _) = try await URLSession.shared.data(for: request)
        // Response shape: ["SUCCESS",[["hey",["હે"],[],{...}]]]
        guard
            let root = try JSONSerialization.jsonObject(with: data) as? [Any],
            root.first as? String == "SUCCESS",
            let payload = root.count > 1 ? root[1] as? [Any] : nil,
            let firstToken = payload.first as? [Any],
            firstToken.count > 1,
            let candidates = firstToken[1] as? [String],
            let best = candidates.first
        else {
            return word   // fall back to the original if parsing fails
        }
        return best
    }
}
