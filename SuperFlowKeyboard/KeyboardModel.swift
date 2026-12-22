//
//  KeyboardModel.swift
//  SuperFlowKeyboard
//
//  Shared state between the controller (which does the conversions) and the
//  SwiftUI view (pickers + status).
//

import Foundation
import Combine

@MainActor
final class KeyboardModel: ObservableObject {

    /// Which engine does the smart transliteration (ICU is always the fallback).
    enum Engine: String {
        case apple          // Apple on-device Foundation Models (free, offline)
        case gemini         // Google Gemini (cloud, needs an API key)

        var title: String { self == .apple ? "Apple" : "Gemini" }
        var icon: String { self == .apple ? "cpu" : "sparkles" }
    }

    @Published var inputLang: SFLanguage
    @Published var outputLang: SFLanguage
    @Published var engine: Engine
    @Published var status: String = "Dictate with 🎤, then switch here — it auto-converts."
    @Published var busy = false

    private static let kEngine = "superflow.engine"

    init() {
        // Keyboard defaults to speaking English; output to Gujarati.
        let inID = UserDefaults.standard.string(forKey: AppConfig.kInputLang) ?? "en"
        inputLang = LanguageCatalog.language(for: inID)
        outputLang = LanguageCatalog.language(for: AppConfig.outputLanguageID)
        let raw = UserDefaults.standard.string(forKey: Self.kEngine) ?? Engine.apple.rawValue
        engine = Engine(rawValue: raw) ?? .apple
    }

    func setInput(_ lang: SFLanguage) {
        inputLang = lang
        AppConfig.inputLanguageID = lang.id
    }

    func setOutput(_ lang: SFLanguage) {
        outputLang = lang
        AppConfig.outputLanguageID = lang.id
    }

    func setEngine(_ e: Engine) {
        engine = e
        UserDefaults.standard.set(e.rawValue, forKey: Self.kEngine)
    }
}
