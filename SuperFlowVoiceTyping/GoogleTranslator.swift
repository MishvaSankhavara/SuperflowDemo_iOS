//
//  GoogleTranslator.swift
//  SuperFlowVoiceTyping
//
//  Translation via the Google Cloud Translation API (v2). Apple's on-device
//  Translation framework does NOT support Gujarati (and most Indian languages),
//  so the demo uses Google, which does.
//
//  ┌──────────────────────────────────────────────────────────────────────┐
//  │  PASTE YOUR API KEY BELOW. Create one at:                             │
//  │  https://console.cloud.google.com → enable "Cloud Translation API"    │
//  │  → APIs & Services → Credentials → Create credentials → API key.      │
//  │  Put the SAME key in the container app's copy of this file too:       │
//  │  SuperFlowKeyboard/GoogleTranslator.swift                          │
//  └──────────────────────────────────────────────────────────────────────┘
//
//  NOTE: the keyboard can only reach the network when the user has turned on
//  "Allow Full Access" for the keyboard in Settings.
//

import Foundation

enum GoogleTranslator {

    /// <<< PASTE YOUR GOOGLE CLOUD TRANSLATION API KEY HERE >>>
    static let apiKey = "YOUR_GOOGLE_CLOUD_API_KEY"

    struct TranslatorError: LocalizedError {
        let message: String
        var errorDescription: String? { message }
    }

    /// Translates `text` into `target` (BCP-47 base code, e.g. "gu").
    /// `source` is optional — pass nil to let Google auto-detect.
    static func translate(_ text: String, from source: String?, to target: String) async throws -> String {
        guard !apiKey.isEmpty, apiKey != "YOUR_GOOGLE_CLOUD_API_KEY" else {
            throw TranslatorError(message: "Add your Google Cloud API key in GoogleTranslator.swift.")
        }

        var components = URLComponents(string: "https://translation.googleapis.com/language/translate/v2")!
        components.queryItems = [URLQueryItem(name: "key", value: apiKey)]

        var request = URLRequest(url: components.url!)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.timeoutInterval = 15

        var payload: [String: Any] = ["q": text, "target": target, "format": "text"]
        if let source, !source.isEmpty { payload["source"] = source }
        request.httpBody = try JSONSerialization.data(withJSONObject: payload)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw TranslatorError(message: "No response from server.")
        }
        guard (200..<300).contains(http.statusCode) else {
            let message = (try? JSONDecoder().decode(GoogleErrorResponse.self, from: data))?.error.message
                ?? "HTTP \(http.statusCode)"
            throw TranslatorError(message: message)
        }

        let decoded = try JSONDecoder().decode(GoogleTranslateResponse.self, from: data)
        guard let output = decoded.data.translations.first?.translatedText else {
            throw TranslatorError(message: "Empty translation.")
        }
        return output.htmlEntityDecoded
    }
}

// MARK: - Response models

private struct GoogleTranslateResponse: Decodable {
    struct DataBlock: Decodable { let translations: [Item] }
    struct Item: Decodable { let translatedText: String }
    let data: DataBlock
}

private struct GoogleErrorResponse: Decodable {
    struct ErrorBlock: Decodable { let message: String }
    let error: ErrorBlock
}

private extension String {
    /// Google may return a few HTML entities even with format=text.
    var htmlEntityDecoded: String {
        replacingOccurrences(of: "&#39;", with: "'")
            .replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&amp;", with: "&")
            .replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">")
    }
}
