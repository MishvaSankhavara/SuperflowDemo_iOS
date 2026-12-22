//
//  KeyboardModel.swift
//  SuperFlowKeyboard
//
//  Shared state between the controller (text, voice, conversions) and the
//  SwiftUI views (QWERTY keys, listening screen, error screen).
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
        var icon: String { self == .apple ? "apple.logo" : "sparkles" }
    }

    /// What the keyboard area is showing.
    enum Mode: Equatable {
        case keyboard            // QWERTY + mic
        case connecting          // opening the SuperFlow app to switch the mic on
        case listening           // recording (waveform + stop)
        case processing          // transcribing / converting
        case error(String)       // "Something went wrong" + Record Again
    }

    enum Layer { case letters, numbers, symbols, emoji }
    enum Shift { case off, on, locked }

    @Published var inputLang: SFLanguage
    @Published var outputLang: SFLanguage
    @Published var engine: Engine
    @Published var mode: Mode = .keyboard
    @Published var level: Double = 0          // mic loudness 0…1 for the waveform
    @Published var caption: String?           // brief "ગુજરાતી · Apple" after inserting
    @Published var layer: Layer = .letters
    @Published var shift: Shift = .off

    private static let kEngine = "superflow.engine"

    init() {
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
