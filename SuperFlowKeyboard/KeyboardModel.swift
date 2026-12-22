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
    @Published var inputLang: SFLanguage
    @Published var outputLang: SFLanguage
    @Published var status: String = "Dictate with 🎤, then switch here — it auto-converts."
    @Published var busy = false

    init() {
        // Keyboard defaults to speaking English; output to Gujarati.
        let inID = UserDefaults.standard.string(forKey: AppConfig.kInputLang) ?? "en"
        inputLang = LanguageCatalog.language(for: inID)
        outputLang = LanguageCatalog.language(for: AppConfig.outputLanguageID)
    }

    func setInput(_ lang: SFLanguage) {
        inputLang = lang
        AppConfig.inputLanguageID = lang.id
    }

    func setOutput(_ lang: SFLanguage) {
        outputLang = lang
        AppConfig.outputLanguageID = lang.id
    }
}
