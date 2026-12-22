//
//  GeminiTransliterator.swift
//  SuperFlowKeyboard
//
//  Phonetic transliteration via the Gemini API (free tier). Gemini understands
//  that the input is English words and spells their pronunciation in the target
//  script, e.g. "Hey, how are you?" -> "હે, હાઉ આર યુ?".
//
//  ┌──────────────────────────────────────────────────────────────────────┐
//  │  PASTE YOUR GEMINI API KEY BELOW.                                      │
//  │  Create one (free, no credit card) at: https://aistudio.google.com     │
//  │  → "Create API key". It looks like AIza...                             │
//  └──────────────────────────────────────────────────────────────────────┘
//
//  The keyboard needs "Allow Full Access" for this network call. If the key is
//  missing or a call fails, the app falls back to the free Google Input Tools.
//

import Foundation

enum GeminiTransliterator {

    /// <<< PASTE YOUR GEMINI API KEY HERE >>>
    static let apiKey = "YOUR_GEMINI_API_KEY"

    /// Change this if the model name ever errors (see https://ai.google.dev/models).
    static let model = "gemini-2.5-flash"

    static var isConfigured: Bool {
        !apiKey.isEmpty && apiKey != "YOUR_GEMINI_API_KEY"
    }

    struct GeminiError: LocalizedError {
        let message: String
        var errorDescription: String? { message }
    }

    static func transliterate(_ text: String, from sourceCode: String, to scriptCode: String) async throws -> String {
        let sourceName = LanguageCatalog.language(for: sourceCode).displayName
        let scriptName = LanguageCatalog.language(for: scriptCode).displayName

        let prompt = """
        Transliterate the following \(sourceName) text into \(scriptName) script, phonetically by sound \
        (spell how the words are pronounced, using \(scriptName) letters). \
        Do NOT translate the meaning. Keep the original punctuation and spacing. \
        Output ONLY the transliterated text, with no quotes, labels, or extra words.

        Text: \(text)
        """

        let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/\(model):generateContent")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(apiKey, forHTTPHeaderField: "x-goog-api-key")
        request.timeoutInterval = 15

        let body: [String: Any] = [
            "contents": [["parts": [["text": prompt]]]],
            "generationConfig": ["temperature": 0, "maxOutputTokens": 512],
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw GeminiError(message: "No response from Gemini.")
        }
        guard (200..<300).contains(http.statusCode) else {
            let message = (try? JSONDecoder().decode(GeminiErrorResponse.self, from: data))?.error.message
                ?? "HTTP \(http.statusCode)"
            throw GeminiError(message: message)
        }

        let decoded = try JSONDecoder().decode(GeminiResponse.self, from: data)
        guard let out = decoded.candidates?.first?.content?.parts?.first?.text else {
            throw GeminiError(message: "Empty response from Gemini.")
        }
        return out.trimmingCharacters(in: CharacterSet(charactersIn: " \n\r\t\"'"))
    }
}

// MARK: - Response models

private struct GeminiResponse: Decodable {
    struct Candidate: Decodable { let content: Content? }
    struct Content: Decodable { let parts: [Part]? }
    struct Part: Decodable { let text: String? }
    let candidates: [Candidate]?
}

private struct GeminiErrorResponse: Decodable {
    struct ErrorBlock: Decodable { let message: String }
    let error: ErrorBlock
}
